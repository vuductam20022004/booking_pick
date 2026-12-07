"""Wire models shared by text and voice chat."""
from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field, SerializerFunctionWrapHandler, model_serializer

from ..tools.schema import ChatLocation, ToolResult


class Turn(BaseModel):
    role: Literal["user", "assistant"]
    content: str


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=2000)
    history: list[Turn] = Field(default_factory=list, max_length=30)
    location: ChatLocation | None = None
    session_id: str | None = Field(default=None, max_length=128)


class ChatResponse(BaseModel):
    answer: str
    intent: str
    proposal: dict[str, Any] | None = None
    sources: list[str] = Field(default_factory=list)
    tool: ToolResult | None = None

    @model_serializer(mode="wrap")
    def omit_unused_tool(self, serialize: SerializerFunctionWrapHandler):
        data = serialize(self)
        if self.tool is None:
            data.pop("tool", None)
        return data
