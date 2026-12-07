"""Authenticated, turn-based voice endpoints reusing the text chat orchestrator."""
from __future__ import annotations

from base64 import b64decode, b64encode
from binascii import Error as Base64Error
from collections.abc import Callable
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Header, HTTPException, Request, Response
from pydantic import BaseModel, ConfigDict, Field, ValidationError
from starlette.concurrency import run_in_threadpool

from ..clients.booking_api import BookingApiClient, BookingApiError
from ..tools.schema import ChatLocation
from ..voice.confirmation import INSTRUCTION, Decision, decide
from ..voice.openrouter import MAX_INPUT_AUDIO_BYTES, MAX_SPEECH_CHARS, OpenRouterVoice, VoiceError
from .chat_models import ChatRequest, ChatResponse, Turn

MAX_AUDIO_BASE64 = 4 * ((MAX_INPUT_AUDIO_BYTES + 2) // 3)
MAX_VOICE_BODY = MAX_AUDIO_BASE64 + 256 * 1024
NO_STORE = {"Cache-Control": "private, no-store"}


class AudioRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    audio_base64: str = Field(min_length=4)
    audio_format: Literal["wav", "mp3", "m4a", "webm"]

    def audio_bytes(self) -> bytes:
        if len(self.audio_base64) > MAX_AUDIO_BASE64:
            raise HTTPException(413, "audio_too_large", headers=NO_STORE)
        try:
            data = b64decode(self.audio_base64, validate=True)
        except (Base64Error, ValueError) as exc:
            raise HTTPException(422, "invalid_audio_encoding", headers=NO_STORE) from exc
        if len(data) > MAX_INPUT_AUDIO_BYTES:
            raise HTTPException(413, "audio_too_large", headers=NO_STORE)
        if not _matches_format(data, self.audio_format):
            raise HTTPException(422, "invalid_audio_format", headers=NO_STORE)
        return data


class VoiceChatRequest(AudioRequest):
    history: list[Turn] = Field(default_factory=list, max_length=30)
    location: ChatLocation | None = None
    pending_confirmation_id: UUID | None = None
    speak: bool = True
    session_id: str | None = Field(default=None, max_length=128)


class SpeechRequest(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    text: str = Field(min_length=1, max_length=MAX_SPEECH_CHARS)


class TranscriptResponse(BaseModel):
    transcript: str


class AudioResponse(BaseModel):
    format: Literal["wav"] = "wav"
    data: str


class VoiceConfirmation(BaseModel):
    id: UUID
    decision: Decision


class VoiceChatResponse(TranscriptResponse):
    reply: ChatResponse
    audio_status: Literal["ok", "unavailable", "skipped"] = "skipped"
    audio: AudioResponse | None = None
    confirmation: VoiceConfirmation | None = None


def _matches_format(data: bytes, fmt: str) -> bool:
    if fmt == "wav":
        return len(data) > 12 and data[:4] == b"RIFF" and data[8:12] == b"WAVE"
    if fmt == "mp3":
        return len(data) > 3 and (data.startswith(b"ID3") or (data[0] == 0xff and data[1] & 0xe0 == 0xe0))
    if fmt == "m4a":
        return len(data) >= 12 and data[4:8] == b"ftyp"
    return data.startswith(b"\x1a\x45\xdf\xa3") and len(data) > 4


async def _read_body[Payload: BaseModel](request: Request, schema: type[Payload], limit: int) -> Payload:
    if request.headers.get("content-type", "").split(";", 1)[0].strip().lower() != "application/json":
        raise HTTPException(415, "voice_requires_json", headers=NO_STORE)
    data = bytearray()
    async for chunk in request.stream():
        if len(data) + len(chunk) > limit:
            raise HTTPException(413, "voice_request_too_large", headers=NO_STORE)
        data.extend(chunk)
    try:
        return schema.model_validate_json(data)
    except ValidationError as exc:
        raise HTTPException(422, "invalid_voice_request", headers=NO_STORE) from exc


def _authorize(api: BookingApiClient, header: str | None) -> str:
    parts = (header or "").split()
    if len(parts) != 2 or parts[0].lower() != "bearer":
        raise HTTPException(401, "voice_login_required",
                            headers={**NO_STORE, "WWW-Authenticate": "Bearer"})
    token = f"Bearer {parts[1]}"
    try:
        api.verify_user_session(token)
    except BookingApiError as exc:
        if exc.status_code in {401, 403}:
            raise HTTPException(401, "voice_login_required",
                                headers={**NO_STORE, "WWW-Authenticate": "Bearer"}) from exc
        raise HTTPException(502, "voice_auth_backend_unavailable", headers=NO_STORE) from exc
    return token


def _transcribe(engine: OpenRouterVoice, recording: AudioRequest) -> str:
    try:
        return engine.transcribe(recording.audio_bytes(), recording.audio_format)
    except VoiceError as exc:
        raise HTTPException(exc.status, exc.code, headers=NO_STORE) from exc


def _voice_turn(
    recording: VoiceChatRequest,
    engine: OpenRouterVoice,
    run_chat: Callable[[ChatRequest, str | None], ChatResponse],
    token: str,
) -> VoiceChatResponse:
    transcript = _transcribe(engine, recording)
    confirmation = None
    if recording.pending_confirmation_id:
        decision = decide(transcript)
        confirmation = VoiceConfirmation(id=recording.pending_confirmation_id, decision=decision)
        answer = {
            "accepted": "Mình đã nghe bạn xác nhận. Ứng dụng sẽ gửi yêu cầu đặt sân.",
            "declined": "Mình đã nghe bạn từ chối đề xuất này.",
            "unclear": f"Mình chưa nghe rõ lựa chọn của bạn. {INSTRUCTION}",
        }[decision]
        reply = ChatResponse(answer=answer, intent="booking")
    else:
        reply = run_chat(
            ChatRequest(
                message=transcript,
                history=recording.history,
                location=recording.location,
                session_id=recording.session_id,
            ),
            token,
        )
    result = VoiceChatResponse(transcript=transcript, reply=reply, confirmation=confirmation)
    if not recording.speak or not reply.answer.strip():
        return result

    text = reply.answer.strip()
    if reply.tool and reply.tool.name == "my_bookings" and reply.tool.status == "ok":
        text = "Mình đã tra lịch đặt của bạn. Chi tiết hiển thị trong cuộc trò chuyện."
    if reply.tool and reply.tool.name == "booking_payment" and reply.tool.status == "ok":
        text = "Thông tin thanh toán hiển thị trong cuộc trò chuyện."
    if reply.proposal is not None:
        text = text[: MAX_SPEECH_CHARS - len(INSTRUCTION) - 1].rstrip() + " " + INSTRUCTION
    try:
        audio = engine.synthesize(text[:MAX_SPEECH_CHARS])
    except VoiceError:
        result.audio_status = "unavailable"
    else:
        result.audio_status = "ok"
        result.audio = AudioResponse(data=b64encode(audio).decode("ascii"))
    return result


def voice_router(
    get_engine: Callable[[], OpenRouterVoice],
    get_api: Callable[[], BookingApiClient],
    run_chat: Callable[[ChatRequest, str | None], ChatResponse],
) -> APIRouter:
    router = APIRouter(prefix="/voice", tags=["voice"])

    @router.post("/transcribe", response_model=TranscriptResponse)
    async def transcribe(
        request: Request, response: Response, authorization: str | None = Header(default=None),
    ) -> TranscriptResponse:
        await run_in_threadpool(_authorize, get_api(), authorization)
        recording = await _read_body(request, AudioRequest, MAX_VOICE_BODY)
        text = await run_in_threadpool(_transcribe, get_engine(), recording)
        response.headers.update(NO_STORE)
        return TranscriptResponse(transcript=text)

    @router.post("/speech", response_class=Response, responses={200: {"content": {"audio/wav": {}}}})
    async def speech(request: Request, authorization: str | None = Header(default=None)) -> Response:
        await run_in_threadpool(_authorize, get_api(), authorization)
        body = await _read_body(request, SpeechRequest, 32 * 1024)
        try:
            audio = await run_in_threadpool(get_engine().synthesize, body.text)
        except VoiceError as exc:
            raise HTTPException(exc.status, exc.code, headers=NO_STORE) from exc
        return Response(audio, media_type="audio/wav", headers=NO_STORE)

    @router.post("/chat", response_model=VoiceChatResponse)
    async def chat(
        request: Request, response: Response, authorization: str | None = Header(default=None),
    ) -> VoiceChatResponse:
        token = await run_in_threadpool(_authorize, get_api(), authorization)
        recording = await _read_body(request, VoiceChatRequest, MAX_VOICE_BODY)
        result = await run_in_threadpool(_voice_turn, recording, get_engine(), run_chat, token)
        response.headers.update(NO_STORE)
        return result

    return router
