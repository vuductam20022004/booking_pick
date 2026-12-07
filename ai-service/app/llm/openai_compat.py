"""Mot lop client dung chung cho Qwen, OpenRouter va Gemini.

DashScope (Qwen), OpenRouter va Google deu co endpoint "tuong thich OpenAI",
cung mot dang `/chat/completions`. Nho vay doi nha cung cap chi la doi
base_url, ten model va khoa — khong phai viet lai nut nao trong do thi. Day
la ly do chon duong nay thay vi dung SDK rieng cua tung ben.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Sequence

import httpx

from .base import LLMError, Message


@dataclass
class OpenAICompatProvider:
    name: str
    base_url: str
    api_key: str
    model: str
    timeout_seconds: float = 30.0
    # Tham so rieng cua tung nha cung cap, vd OpenRouter nhan
    # {"reasoning": {"enabled": False}}. Xem ghi chu o factory.
    extra_body: dict[str, Any] = field(default_factory=dict)

    def complete(
        self,
        messages: Sequence[Message],
        *,
        task: str = "",
        temperature: float = 0.2,
        max_tokens: int = 1024,
    ) -> str:
        if not self.api_key:
            raise LLMError(f"{self.name}: thieu API key")

        payload: dict[str, Any] = {
            "model": self.model,
            "messages": [{"role": m.role, "content": m.content} for m in messages],
            "temperature": temperature,
            "max_tokens": max_tokens,
            **self.extra_body,
        }

        try:
            response = httpx.post(
                f"{self.base_url.rstrip('/')}/chat/completions",
                json=payload,
                headers={"Authorization": f"Bearer {self.api_key}"},
                timeout=self.timeout_seconds,
            )
        except httpx.HTTPError as exc:
            raise LLMError(f"{self.name}/{task or '?'}: loi mang - {exc}") from exc

        if response.status_code != 200:
            # Cat bot than loi: no co the rat dai va thuong lap lai payload.
            raise LLMError(
                f"{self.name}/{task or '?'}: HTTP {response.status_code} - {response.text[:300]}"
            )

        try:
            data = response.json()
            choice = data["choices"][0]
            content = choice["message"].get("content")
        except (ValueError, KeyError, IndexError, TypeError) as exc:
            raise LLMError(f"{self.name}: cau tra loi khong dung dang - {exc}") from exc

        if not content:
            # Khong duoc tra "" nhu the la thanh cong. Model suy luan co the
            # tieu het max_tokens vao phan nghi roi de content = null; neu
            # nuot di thi nguoi dung nhan mot cau tra loi rong ma nhat ky
            # bao moi thu binh thuong. Nem loi de lop du phong con biet duong.
            reason = choice.get("finish_reason")
            thinking = (
                data.get("usage", {}).get("completion_tokens_details", {}).get("reasoning_tokens")
            )
            detail = f"finish_reason={reason}"
            if thinking:
                detail += f", reasoning_tokens={thinking} (het luot truoc khi kip tra loi)"
            raise LLMError(f"{self.name}/{task or '?'}: cau tra loi rong - {detail}")

        return content
