from __future__ import annotations

import base64
from dataclasses import replace
from io import BytesIO
import json
import wave

import httpx
import pytest
from fastapi.testclient import TestClient

from app.api import main
from app.api.voice import MAX_VOICE_BODY
from app.config import load_settings
from app.tools.schema import BookingPaymentPreview, ToolResult
from app.voice.openrouter import OpenRouterVoice

JWT = {"Authorization": "Bearer fixture-jwt"}
AUDIO = {"audio_format": "wav", "audio_base64": base64.b64encode(b"RIFFabcdWAVEfmt ").decode()}
PCM = b"\x00\x01\x00\x02"
PENDING_ID = "d6924ab8-a25d-401f-b572-6c58a7654767"


def test_voice_reads_the_chat_openrouter_key(monkeypatch):
    monkeypatch.setenv("OPENROUTER_API_KEY", "fixture-shared")
    monkeypatch.setenv("OPENROUTER_VOICE_API_KEY", "fixture-legacy-voice")
    monkeypatch.setenv("QWEN_API_KEY", "sk-or-fixture-legacy-qwen")

    runtime = load_settings()

    assert OpenRouterVoice.from_settings(runtime).api_key == runtime.openrouter_api_key == "fixture-shared"


class GraphFixture:
    def __init__(self, result=None):
        self.inputs = []
        self.result = result or {"intent": "faq", "answer": "Sân mở cửa lúc sáu giờ."}

    def invoke(self, state):
        self.inputs.append(state)
        return self.result


@pytest.fixture
def voice_client(monkeypatch):
    fixture = {
        "profile_status": 200,
        "stt": {"text": "Sân mở cửa mấy giờ?"},
        "tts_status": 200,
        "tts_done": True,
        "spoken_override": None,
        "java_calls": [],
        "voice_calls": [],
        "graph": GraphFixture(),
    }
    monkeypatch.setattr(main, "settings", replace(main.settings, openrouter_api_key="fixture-openrouter"))
    monkeypatch.setattr(main, "_agent", fixture["graph"])

    def java(method, url, **kwargs):
        fixture["java_calls"].append((method, httpx.URL(url).path, kwargs["headers"]))
        assert (method, httpx.URL(url).path) == ("GET", "/api/users/profile")
        return httpx.Response(fixture["profile_status"], json={"id": 42})

    def router(request):
        payload = json.loads(request.content)
        fixture["voice_calls"].append((request.url.path, request.headers["authorization"], payload))
        if request.url.path.endswith("/transcriptions"):
            return httpx.Response(200, json=fixture["stt"])
        assert request.url.path.endswith("/chat/completions")
        encoded = base64.b64encode(PCM).decode()
        parts = [encoded[:3], encoded[3:]]
        events = [{"choices": [{"delta": {"audio": {"data": part}}}]} for part in parts]
        spoken = fixture["spoken_override"]
        if spoken is None:
            spoken = json.loads(payload["messages"][-1]["content"].splitlines()[-1])
        events[-1]["choices"][0]["delta"]["audio"]["transcript"] = spoken
        stream = "\n\n".join(f"data: {json.dumps(event)}" for event in events) + "\n\n"
        if fixture["tts_done"]:
            stream += "data: [DONE]\n\n"
        return httpx.Response(fixture["tts_status"], text=stream, headers={"Content-Type": "text/event-stream"})

    with httpx.Client(transport=httpx.MockTransport(router)) as upstream:
        monkeypatch.setattr(httpx, "stream", upstream.stream)
        monkeypatch.setattr(httpx, "request", java)
        with TestClient(main.app) as client:
            yield client, fixture


def assert_wav(data):
    with wave.open(BytesIO(data), "rb") as audio:
        assert (audio.getnchannels(), audio.getsampwidth(), audio.getframerate()) == (1, 2, 24000)
        assert audio.readframes(audio.getnframes()) == PCM


def test_voice_payment_returns_same_card_and_speaks_only_a_prompt(voice_client, monkeypatch):
    client, fixture = voice_client
    fixture["stt"] = {"text": "Thanh toán đơn 71"}
    payment = BookingPaymentPreview(
        booking_id=71, booking_date="2099-10-28", amount=180000, status="UNPAID", momo_available=True,
    )
    graph = GraphFixture({
        "intent": "tools", "answer": "Thanh toán đơn của bạn: #71 - 180000 đồng",
        "tool": ToolResult(name="booking_payment", status="ok", payment=payment),
    })
    monkeypatch.setattr(main, "_agent", graph)
    response = client.post("/voice/chat", json=AUDIO, headers=JWT)
    assert response.status_code == 200
    assert response.json()["reply"]["tool"]["payment"] == payment.model_dump()
    assert response.json()["audio_status"] == "ok"
    spoken = fixture["voice_calls"][-1][2]["messages"][-1]["content"]
    assert "Thông tin thanh toán hiển thị trong cuộc trò chuyện." in spoken
    assert "180000" not in spoken


def test_voice_chat_reuses_text_graph_and_returns_playable_response(voice_client):
    client, fixture = voice_client
    history = [{"role": "user", "content": "Tôi quan tâm sân Cầu Giấy."}] + [
        {"role": "assistant" if index % 2 == 0 else "user", "content": f"Tin nhắn {index}"}
        for index in range(7)
    ]
    response = client.post("/voice/chat", json={**AUDIO, "history": history}, headers=JWT)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["transcript"] == "Sân mở cửa mấy giờ?"
    assert body["reply"] == {"answer": "Sân mở cửa lúc sáu giờ.", "intent": "faq",
                             "proposal": None, "sources": []}
    assert body["audio_status"] == "ok" and body["audio"]["format"] == "wav"
    assert_wav(base64.b64decode(body["audio"]["data"]))
    assert response.headers["Cache-Control"] == "private, no-store"
    state, = fixture["graph"].inputs
    assert state["message"] == body["transcript"] and state["history"] == history
    assert state["auth_token"] == JWT["Authorization"]
    assert fixture["java_calls"][0][2]["Authorization"] == JWT["Authorization"]
    stt, tts = fixture["voice_calls"]
    assert stt[0].endswith("/audio/transcriptions")
    assert stt[1] == tts[1] == "Bearer fixture-openrouter"
    assert stt[2] == {"model": "openai/gpt-4o-mini-transcribe", "language": "vi",
                      "input_audio": {"data": AUDIO["audio_base64"], "format": "wav"}}
    assert tts[2]["model"] == "openai/gpt-audio-mini"
    assert tts[2]["audio"] == {"voice": "alloy", "format": "pcm16"}
    assert tts[2]["stream"] and tts[2]["modalities"] == ["text", "audio"]


def test_stt_only_and_tts_only_do_not_invoke_graph(voice_client):
    client, fixture = voice_client
    stt = client.post("/voice/transcribe", json=AUDIO, headers=JWT)
    tts = client.post("/voice/speech", json={"text": "Xin chào"}, headers=JWT)
    assert stt.json() == {"transcript": "Sân mở cửa mấy giờ?"}
    assert tts.status_code == 200 and tts.headers["Content-Type"] == "audio/wav"
    assert_wav(tts.content)
    assert not fixture["graph"].inputs


@pytest.mark.parametrize("transcript, decision", [
    ("Tôi xác nhận đặt sân.", "accepted"),
    ("Không xác nhận đặt sân.", "declined"),
    ("Xác nhận đặt sân?", "unclear"),
    ("Xác nhận đặt sân, nhưng đợi đã.", "unclear"),
    ("Có.", "unclear"),
])
def test_voice_confirmation_is_bound_to_pending_id_and_does_not_call_graph(voice_client, transcript, decision):
    client, fixture = voice_client
    fixture["stt"] = {"text": transcript}
    response = client.post("/voice/chat", json={**AUDIO, "pending_confirmation_id": PENDING_ID}, headers=JWT)
    assert response.status_code == 200, response.text
    assert response.json()["confirmation"] == {"id": PENDING_ID, "decision": decision}
    assert response.json()["reply"]["proposal"] is None
    assert not fixture["graph"].inputs
    assert [path for _, path, _ in fixture["java_calls"]] == ["/api/users/profile"]


def test_proposal_reads_confirmation_instructions_and_never_signals_accepted_implicitly(voice_client):
    client, fixture = voice_client
    fixture["stt"] = {"text": "Xác nhận đặt sân."}
    fixture["graph"].result = {"intent": "booking", "answer": "Mình tìm thấy một khung giờ.",
                               "proposal": {"clubId": 1}}
    result = client.post("/voice/chat", json=AUDIO, headers=JWT).json()
    assert result["reply"]["proposal"] == {"clubId": 1}
    assert result["confirmation"] is None
    spoken = fixture["voice_calls"][-1][2]["messages"][-1]["content"]
    assert "xác nhận đặt sân" in spoken and "không đặt sân" in spoken


def test_unavailable_tts_keeps_the_chat_answer(voice_client):
    client, fixture = voice_client
    fixture["tts_status"] = 503
    response = client.post("/voice/chat", json=AUDIO, headers=JWT)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["reply"]["answer"] and body["transcript"]
    assert body["audio_status"] == "unavailable" and body["audio"] is None


def test_incomplete_audio_stream_is_not_delivered(voice_client):
    client, fixture = voice_client
    fixture["tts_done"] = False
    response = client.post("/voice/speech", json={"text": "Xin chào"}, headers=JWT)
    assert response.status_code == 502 and response.json()["detail"] == "speech_failed"


def test_different_spoken_content_is_not_delivered(voice_client):
    client, fixture = voice_client
    fixture["spoken_override"] = "Đơn đã được tạo."
    fixture["stt"] = {"text": "Tôi xác nhận đặt sân."}
    body = client.post("/voice/chat", json={**AUDIO, "pending_confirmation_id": PENDING_ID},
                       headers=JWT).json()
    assert body["confirmation"]["decision"] == "accepted"
    assert body["audio"] is None and body["audio_status"] == "unavailable"


def test_private_history_is_not_sent_to_tts(voice_client):
    from app.tools.schema import ToolResult

    client, fixture = voice_client
    fixture["graph"].result = {"intent": "tools", "answer": "Chi tiết riêng: 19h sân A1.",
                               "tool": ToolResult(name="my_bookings", status="ok")}
    result = client.post("/voice/chat", json=AUDIO, headers=JWT).json()
    spoken = fixture["voice_calls"][-1][2]["messages"][-1]["content"]
    assert "19h sân A1" in result["reply"]["answer"]
    assert "19h" not in spoken and "A1" not in spoken


@pytest.mark.parametrize("headers, profile_status", [({}, 200), (JWT, 401), (JWT, 503)])
def test_voice_requires_java_session_before_provider_calls(voice_client, headers, profile_status):
    client, fixture = voice_client
    fixture["profile_status"] = profile_status
    response = client.post("/voice/chat", json=AUDIO, headers=headers)
    assert response.status_code == (502 if profile_status == 503 else 401)
    assert not fixture["voice_calls"] and not fixture["graph"].inputs


def test_voice_upload_limits_and_does_not_echo_the_request(voice_client):
    client, fixture = voice_client
    invalid = client.post("/voice/transcribe", json={**AUDIO, "audio_base64": "invalid*"}, headers=JWT)
    oversized = client.post("/voice/transcribe", content=b" " * (MAX_VOICE_BODY + 1),
                            headers={**JWT, "Content-Type": "application/json"})
    assert invalid.status_code == 422 and "invalid*" not in invalid.text
    assert oversized.status_code == 413
    assert not fixture["voice_calls"]


def test_no_speech_does_not_start_a_chat_turn(voice_client):
    client, fixture = voice_client
    fixture["stt"] = {"text": "   "}
    response = client.post("/voice/chat", json=AUDIO, headers=JWT)
    assert response.status_code == 422 and response.json()["detail"] == "no_speech"
    assert len(fixture["voice_calls"]) == 1 and not fixture["graph"].inputs
