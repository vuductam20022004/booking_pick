"""Giao dien chung cho moi nha cung cap LLM."""
from __future__ import annotations

import json
import re
from dataclasses import dataclass
from typing import Any, Protocol, Sequence


@dataclass(frozen=True)
class Message:
    role: str  # system | user | assistant
    content: str


class LLMError(RuntimeError):
    """Goi LLM that bai (mang, het han muc, khoa sai, qua gio...).

    Co kieu loi rieng de tang tren biet khi nao nen chuyen sang nha cung cap
    du phong, khong lan voi loi logic cua chinh minh.
    """


class LLMProvider(Protocol):
    name: str

    def complete(
        self,
        messages: Sequence[Message],
        *,
        task: str = "",
        temperature: float = 0.2,
        max_tokens: int = 1024,
    ) -> str:
        """`task` la ten nut goi (router, faq, advisory...).

        No di vao thong bao loi va nhat ky, va cho phep ban gia tra loi
        khac nhau theo tung nut ma khong phai doan mo y dinh tu prompt.
        """
        ...


# --------------------------------------------------------------- tien ich

_JSON_BLOCK = re.compile(r"```(?:json)?\s*(.*?)\s*```", re.DOTALL)


def parse_json_object(raw: str) -> dict[str, Any]:
    """Doc JSON tu cau tra loi cua LLM, chiu duoc rao truoc sau.

    Model hay boc JSON trong ```json ... ``` hoac them mot cau dan nhap du da
    dan dung dinh dang. Bat o day mot lan, thay vi de moi nut tu chong do.
    """
    text = raw.strip()

    block = _JSON_BLOCK.search(text)
    if block:
        text = block.group(1).strip()

    try:
        value = json.loads(text)
    except json.JSONDecodeError:
        # Vot lay doan {...} dai nhat con lai.
        start, end = text.find("{"), text.rfind("}")
        if start == -1 or end <= start:
            raise LLMError(f"Khong doc duoc JSON tu cau tra loi: {raw[:200]!r}") from None
        try:
            value = json.loads(text[start : end + 1])
        except json.JSONDecodeError as exc:
            raise LLMError(f"Khong doc duoc JSON tu cau tra loi: {raw[:200]!r}") from exc

    if not isinstance(value, dict):
        raise LLMError(f"Can mot doi tuong JSON, nhan duoc {type(value).__name__}")
    return value
