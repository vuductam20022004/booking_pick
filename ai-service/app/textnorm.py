"""Chuan hoa dau tieng Viet.

Ly do ton tai: bai do cho thay MOI cau truy hoi truot deu la cau go KHONG
DAU ("san mo cua tu may gio"), trong khi cau co dau thi trung gan het. Doi
sang model lon hon khong cuu duoc — khong gian vector cua "mo cua" va "mở
cửa" von da cach xa nhau. Phai xu ly o tang van ban.
"""
from __future__ import annotations

import unicodedata

# NFD tach duoc gan het dau tieng Viet, nhung "đ" la mot CHU CAI rieng chu
# khong phai "d" + dau, nen phai thay tay.
_D_MAP = str.maketrans({"đ": "d", "Đ": "D"})


def strip_diacritics(text: str) -> str:
    """"Mở cửa lúc mấy giờ" -> "Mo cua luc may gio"."""
    decomposed = unicodedata.normalize("NFD", text.translate(_D_MAP))
    return "".join(ch for ch in decomposed if not unicodedata.combining(ch))


def fold(text: str) -> str:
    """Bo dau va ha chu thuong — dang dung de so khop khong phan biet dau."""
    return strip_diacritics(text).lower()
