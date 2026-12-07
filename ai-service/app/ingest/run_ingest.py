"""Nap FAQ va ho so san vao Qdrant.

    python -m app.ingest.run_ingest              # nap ca hai
    python -m app.ingest.run_ingest --only faq   # chi mot bo

Luon tao lai collection truoc khi nap: tai lieu bi xoa khoi nguon cung phai
bien khoi kho vector, ma upsert thuan tuy thi khong lam duoc dieu do.
"""
from __future__ import annotations

import argparse
import time

from ..config import settings
from ..embeddings import Embedder
from ..vectorstore import VectorStore
from .sources import load_faq, load_san_profiles

KINDS = ("faq", "san_profile")


def main() -> None:
    parser = argparse.ArgumentParser(description="Nap du lieu vao Qdrant")
    parser.add_argument("--only", choices=KINDS, help="chi nap mot bo suu tap")
    args = parser.parse_args()

    kinds = (args.only,) if args.only else KINDS

    print(f"Model nhung : {settings.embedding_model}")
    print(f"Chuan hoa   : {settings.text_normalize}")
    started = time.perf_counter()
    embedder = Embedder(settings.embedding_model, settings.text_normalize)
    print(f"So chieu    : {embedder.dim}  (tai model het {time.perf_counter() - started:.1f}s)")

    store = VectorStore(settings.qdrant_url, embedder, settings.collection_prefix)

    for kind in kinds:
        docs = (
            load_faq(settings.text_normalize)
            if kind == "faq"
            else load_san_profiles(settings, settings.text_normalize)
        )
        name = store.recreate(kind)
        started = time.perf_counter()
        count = store.upsert(kind, docs)
        print(f"{kind:<12} -> {name}: {count} tai lieu ({time.perf_counter() - started:.1f}s)")


if __name__ == "__main__":
    main()
