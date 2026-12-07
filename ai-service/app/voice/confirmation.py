"""Recognize a complete booking confirmation phrase for the pending UI proposal."""
from __future__ import annotations

import re
from typing import Literal

from ..textnorm import fold

Decision = Literal["accepted", "declined", "unclear"]
YES_PHRASE = "xác nhận đặt sân"
NO_PHRASE = "không đặt sân"
INSTRUCTION = (
    f'Nói “{YES_PHRASE}” để xác nhận hoặc “{NO_PHRASE}” để bỏ qua đề xuất.'
)


def decide(transcript: str) -> Decision:
    if "?" in transcript or "？" in transcript:
        return "unclear"
    phrase = " ".join(re.findall(r"\w+", fold(transcript)))
    if phrase in {"xac nhan dat san", "toi xac nhan dat san", "dong y dat san"}:
        return "accepted"
    if phrase in {"khong dat san", "khong xac nhan dat san", "tu choi de xuat"}:
        return "declined"
    return "unclear"
