"""API cua AI agent.

`POST /chat` va `POST /voice/chat` dung cung luong hoi thoai. App Flutter
gui lich su va header Authorization cua nguoi dung. Java xac thuc token
khi dung voice, hoi gia hoac xem lich dat san ca nhan.

Khi agent du thong tin de dat, no tra ve `proposal`. App ve thanh the xac
nhan; nguoi dung bam xac nhan thi app goi `POST /api/bookings` cua backend
Java nhu moi khi, kem khoa chong trung. Nho vay chi co mot duong tao don
trong he thong, va khong cau chat nao tu minh dat duoc san.
"""
from __future__ import annotations

import asyncio
import json
import logging
import re
from contextlib import asynccontextmanager
from datetime import datetime
from typing import Any, AsyncIterator

from fastapi import FastAPI, Header, Response
from fastapi.responses import StreamingResponse

from ..clients.booking_api import BookingApiClient
from ..config import settings
from ..graph import build_agent
from ..memory import SessionMemoryStore, format_memory_block
from ..voice.openrouter import OpenRouterVoice
from .chat_models import ChatRequest, ChatResponse
from .voice import voice_router

logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")
# Query strings can contain weather credentials or position coordinates.
logging.getLogger("httpx").setLevel(logging.WARNING)
log = logging.getLogger(__name__)

# Dung mot lan luc khoi dong: tai model nhung mat vai giay va vai GB RAM.
_agent = None
_memory_store = SessionMemoryStore()


def get_agent():
    global _agent
    if _agent is None:
        _agent = build_agent()
    return _agent


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Nap truoc khi nhan yeu cau: neu de lazy thi nguoi dung dau tien
    # phai cho vai giay tai model nhung.
    get_agent()
    log.info("Agent san sang (LLM=%s)", settings.llm_provider)
    yield


app = FastAPI(title="Alo Booking AI", version="0.1.0", lifespan=lifespan)


@app.get("/healthz")
def healthz() -> dict[str, Any]:
    return {
        "status": "ok",
        "llm": settings.llm_provider,
        "fallback": settings.llm_fallback or None,
        "embedding_model": settings.embedding_model,
        "text_normalize": settings.text_normalize,
        "voice_configured": bool(settings.openrouter_api_key),
    }


@app.post("/chat", response_model=ChatResponse)
def chat(
    request: ChatRequest,
    response: Response,
    authorization: str | None = Header(default=None),
) -> ChatResponse:
    reply = run_chat(request, authorization)
    if request.location or (reply.tool and reply.tool.name in (
        "my_bookings", "find_community_games", "court_distance", "court_weather", "booking_payment",
    )):
        response.headers["Cache-Control"] = "private, no-store"
    return reply


def _format_sse(event: str, payload: dict[str, Any]) -> str:
    return f"event: {event}\ndata: {json.dumps(payload, ensure_ascii=False)}\n\n"


def _chunk_answer(text: str, words_per_chunk: int = 3) -> list[str]:
    if not text:
        return []
    tokens = re.findall(r"\S+\s*", text)
    if not tokens:
        return [text]
    return [
        "".join(tokens[i : i + words_per_chunk])
        for i in range(0, len(tokens), words_per_chunk)
    ]


@app.post("/chat/stream")
async def chat_stream(
    request: ChatRequest,
    authorization: str | None = Header(default=None),
) -> StreamingResponse:
    async def event_generator() -> AsyncIterator[str]:
        yield f": {' ' * 2048}\n\n"
        yield _format_sse("status", {"text": "Đang phân tích yêu cầu..."})
        try:
            reply = await asyncio.to_thread(run_chat, request, authorization)
            for chunk in _chunk_answer(reply.answer):
                yield _format_sse("token", {"text": chunk})
                await asyncio.sleep(0.012)
            yield _format_sse("done", reply.model_dump())
        except Exception as exc:  # pragma: no cover - defensive fallback
            log.exception("Loi khi stream /chat/stream: %s", exc)
            yield _format_sse(
                "error",
                {"message": "Mình chưa xử lý được yêu cầu này. Bạn thử lại nhé."},
            )

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "private, no-store",
            "X-Accel-Buffering": "no",
        },
    )


def run_chat(request: ChatRequest, authorization: str | None) -> ChatResponse:
    history_dicts = [turn.model_dump() for turn in request.history]
    mem = _memory_store.get_or_build(request.session_id, history_dicts)
    state = {
        "message": request.message,
        "history": history_dicts,
        "today": datetime.now().strftime("%Y-%m-%d"),
        "auth_token": authorization,
        "location": request.location,
        "session_id": request.session_id,
        "memory_summary": format_memory_block(mem),
    }
    result = get_agent().invoke(state)

    intent = result.get("intent", "faq")
    tool = result.get("tool")
    answer = result.get("answer", "")
    _memory_store.update(
        request.session_id,
        message=request.message,
        answer=answer,
        context=result.get("context"),
        proposal=result.get("proposal"),
    )
    return ChatResponse(
        answer=answer,
        intent="advisory" if intent == "tools" else intent,
        proposal=result.get("proposal"),
        # Tra ve doc_id de doi soat khi cau tra loi sai: biet ngay agent da
        # doc tai lieu nao, thay vi phai doan.
        sources=[h.get("doc_id", "") for h in result.get("context", []) if h.get("doc_id")],
        tool=tool,
    )


app.include_router(voice_router(
    lambda: OpenRouterVoice.from_settings(settings),
    lambda: BookingApiClient(settings.booking_api_base_url),
    run_chat,
))
