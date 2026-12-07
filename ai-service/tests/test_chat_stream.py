"""Kiem tra endpoint SSE POST /chat/stream cua AI service."""
from __future__ import annotations

import json
from fastapi.testclient import TestClient

from app.api import main as api_main
from app.api.chat_models import ChatResponse


def _parse_sse(raw: str) -> list[tuple[str, dict]]:
    events: list[tuple[str, dict]] = []
    event_name = "message"
    data_lines: list[str] = []
    for line in raw.splitlines():
        if not line:
            if data_lines:
                events.append((event_name, json.loads("\n".join(data_lines))))
                data_lines.clear()
            event_name = "message"
            continue
        if line.startswith("event:"):
            event_name = line[6:].strip()
        elif line.startswith("data:"):
            data_lines.append(line[5:].strip())
    if data_lines:
        events.append((event_name, json.loads("\n".join(data_lines))))
    return events


def test_chat_stream_emits_status_tokens_and_done(monkeypatch):
    expected = ChatResponse(
        answer="Sân ACE Pickleball còn trống lúc 18:00 đến 19:00 hôm nay.",
        intent="advisory",
        proposal=None,
        sources=["court-1"],
        tool=None,
    )
    monkeypatch.setattr(api_main, "run_chat", lambda req, auth: expected)

    with TestClient(api_main.app) as client:
        response = client.post(
            "/chat/stream",
            json={"message": "Sân ACE còn trống không?", "history": []},
        )

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/event-stream")
    assert response.headers["cache-control"] == "private, no-store"

    events = _parse_sse(response.text)
    names = [name for name, _ in events]
    assert names[0] == "status"
    assert "token" in names
    assert names[-1] == "done"

    reconstructed = "".join(
        payload["text"] for name, payload in events if name == "token"
    )
    assert reconstructed == expected.answer
    assert events[-1][1]["answer"] == expected.answer
    assert events[-1][1]["intent"] == "advisory"
    assert events[-1][1]["sources"] == ["court-1"]
