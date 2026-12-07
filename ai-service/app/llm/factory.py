"""Build the configured LLM and its optional fallback."""
from __future__ import annotations

import logging
from dataclasses import dataclass
from typing import Sequence

from ..config import Settings, settings as default_settings
from .base import LLMError, LLMProvider, Message
from .fake import FakeProvider
from .openai_compat import OpenAICompatProvider

log = logging.getLogger(__name__)


def _build_one(name: str, settings: Settings) -> LLMProvider:
    if name == "qwen":
        return OpenAICompatProvider(
            name="qwen",
            base_url=settings.qwen_base_url,
            api_key=settings.qwen_api_key,
            model=settings.qwen_model,
            timeout_seconds=settings.llm_timeout_seconds,
        )
    if name == "gemini":
        return OpenAICompatProvider(
            name="gemini",
            base_url=settings.gemini_base_url,
            api_key=settings.gemini_api_key,
            model=settings.gemini_model,
            timeout_seconds=settings.llm_timeout_seconds,
        )
    if name == "openrouter":
        # Chat and speech clients share this gateway and API key.
        reasoning = {"enabled": True} if settings.openrouter_reasoning else {"enabled": False}
        return OpenAICompatProvider(
            name="openrouter",
            base_url=settings.openrouter_base_url,
            api_key=settings.openrouter_api_key,
            model=settings.openrouter_model,
            timeout_seconds=settings.llm_timeout_seconds,
            extra_body={"reasoning": reasoning},
        )
    if name == "fake":
        return FakeProvider()
    raise ValueError(
        f"LLM_PROVIDER khong hop le: {name!r} (qwen | openrouter | gemini | fake)"
    )


@dataclass
class FallbackProvider:
    """Goi `primary`; neu no nem LLMError thi goi `secondary`.

    Chi bat LLMError — loi logic cua chinh minh phai noi len, khong duoc am
    tham doi nha cung cap roi che mat nguyen nhan that.
    """

    primary: LLMProvider
    secondary: LLMProvider

    @property
    def name(self) -> str:
        return f"{self.primary.name}->{self.secondary.name}"

    def complete(
        self,
        messages: Sequence[Message],
        *,
        task: str = "",
        temperature: float = 0.2,
        max_tokens: int = 1024,
    ) -> str:
        try:
            return self.primary.complete(
                messages, task=task, temperature=temperature, max_tokens=max_tokens
            )
        except LLMError as exc:
            log.warning("%s hong (%s), chuyen sang %s", self.primary.name, exc, self.secondary.name)
            return self.secondary.complete(
                messages, task=task, temperature=temperature, max_tokens=max_tokens
            )


def build_llm(settings: Settings | None = None) -> LLMProvider:
    settings = settings or default_settings
    primary = _build_one(settings.llm_provider, settings)

    fallback_name = (settings.llm_fallback or "").strip()
    if not fallback_name or fallback_name == settings.llm_provider:
        return primary

    secondary = _build_one(fallback_name, settings)

    # Khong dung Gemini lam du phong neu chua co khoa: khi do moi lan Qwen
    # hong se that bai hai lan roi bao loi cua Gemini, che mat loi that.
    if isinstance(secondary, OpenAICompatProvider) and not secondary.api_key:
        log.info("Bo qua du phong %s: chua co API key", fallback_name)
        return primary

    return FallbackProvider(primary, secondary)
