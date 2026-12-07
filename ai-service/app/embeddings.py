"""Boc fastembed lai thanh mot lop Embedder doi model de dang.

Ly do co lop nay thay vi goi thang TextEmbedding:
  1. Ho e5 BAT BUOC them tien to "query: " / "passage: ". fastembed KHONG tu
     them (query_embed cua lop co so chi goi lai embed), nen bo quen la diem
     so tut ma khong bao loi gi — day la cho de sai nhat khi doi model.
  2. Che do chuan hoa dau phai ap dung GIONG HET nhau cho tai lieu va cau
     hoi. Tach ra hai noi la som muon lech.
  3. Ten collection phai gan voi model va che do chuan hoa: ca hai deu doi
     khong gian vector. Sinh ten o day de khong bao gio ingest kieu A roi
     tim kiem kieu B.
"""
from __future__ import annotations

import os
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Sequence

import numpy as np
from fastembed import TextEmbedding

from .textnorm import fold

# Model nao can tien to gi. Khop theo tien to ten model, khong phai ten day du,
# de cac bien the (e5-small/base/large, -instruct) deu dung.
_PREFIXES: dict[str, tuple[str, str]] = {
    "intfloat/multilingual-e5": ("query: ", "passage: "),
    "intfloat/e5": ("query: ", "passage: "),
}

# Cac che do chuan hoa, xem eval/REPORT.md de biet che do nao thang:
#   none    - de nguyen van ban.
#   augment - tai lieu mang them mot ban khong dau cua phan cau hoi; cau hoi
#             giu nguyen. Cau co dau va khong dau deu co cho de bam vao.
#   fold    - bo dau ca tai lieu lan cau hoi. Cau khong dau khop that, nhung
#             danh mat thong tin dau o phia tai lieu.
NORMALIZE_MODES = ("none", "augment", "fold")
_DEFAULT_CACHE_DIR = Path(__file__).resolve().parents[1] / ".fastembed_cache"


def _prefix_for(model_name: str) -> tuple[str, str]:
    for key, value in _PREFIXES.items():
        if model_name.startswith(key):
            return value
    return ("", "")


def collection_name(prefix: str, kind: str, model_name: str, dim: int, normalize: str) -> str:
    """vd: datsan_faq__multilingual_e5_large_1024_augment."""
    slug = re.sub(r"[^a-z0-9]+", "_", model_name.split("/")[-1].lower()).strip("_")
    return f"{prefix}_{kind}__{slug}_{dim}_{normalize}"


@dataclass
class Embedder:
    model_name: str
    normalize: str = "none"
    _model: TextEmbedding = field(init=False, repr=False)

    def __post_init__(self) -> None:
        if self.normalize not in NORMALIZE_MODES:
            raise ValueError(f"normalize phai thuoc {NORMALIZE_MODES}, nhan duoc {self.normalize!r}")
        cache_dir = os.environ.get("FASTEMBED_CACHE_PATH") or str(_DEFAULT_CACHE_DIR)
        self._model = TextEmbedding(model_name=self.model_name, cache_dir=cache_dir)
        self._query_prefix, self._passage_prefix = _prefix_for(self.model_name)
        self._dim = len(next(iter(self._model.embed(["do dai vector"]))))

    @property
    def dim(self) -> int:
        return self._dim

    def embed_passages(self, texts: Sequence[str]) -> list[np.ndarray]:
        return self._embed(texts, self._passage_prefix)

    def embed_queries(self, texts: Sequence[str]) -> list[np.ndarray]:
        return self._embed(texts, self._query_prefix)

    def _embed(self, texts: Sequence[str], prefix: str) -> list[np.ndarray]:
        prepared = [f"{prefix}{self._apply_normalize(t)}" for t in texts]
        return list(self._model.embed(prepared))

    def _apply_normalize(self, text: str) -> str:
        # "augment" khong dong gi o day: no duoc dung o khau dung tai lieu
        # (app/ingest/sources.py), con cau hoi thi giu nguyen.
        return fold(text) if self.normalize == "fold" else text
