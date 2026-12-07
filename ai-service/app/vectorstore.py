"""Lop mong tren Qdrant: tao collection, payload index, nap tai lieu, tim kiem hybrid."""
from __future__ import annotations

import uuid
from dataclasses import dataclass
from typing import Any, Sequence

from qdrant_client import QdrantClient, models

from .embeddings import Embedder, collection_name
from .hybrid import hybrid_rerank


@dataclass
class Document:
    """Mot don vi duoc nhung va tim kiem.

    `doc_id` la khoa on dinh do nguon du lieu quyet dinh (vd "san:1:overview",
    "faq:huy-don"). `parent_doc_id` trong payload dung de gom aspect chunk ve
    cung mot co so ("san:1") sau khi rerank.
    """

    doc_id: str
    text: str
    payload: dict[str, Any]


class VectorStore:
    def __init__(self, url: str, embedder: Embedder, prefix: str) -> None:
        self._client = QdrantClient(url=url)
        self._embedder = embedder
        self._prefix = prefix

    def collection_for(self, kind: str) -> str:
        return collection_name(
            self._prefix,
            kind,
            self._embedder.model_name,
            self._embedder.dim,
            self._embedder.normalize,
        )

    def recreate(self, kind: str) -> str:
        name = self.collection_for(kind)
        if self._client.collection_exists(name):
            self._client.delete_collection(name)
        self._client.create_collection(
            collection_name=name,
            vectors_config=models.VectorParams(
                size=self._embedder.dim, distance=models.Distance.COSINE
            ),
        )
        self._create_payload_indexes(name, kind)
        return name

    def _create_payload_indexes(self, collection_name_str: str, kind: str) -> None:
        schemas: list[tuple[str, models.PayloadSchemaType]] = [
            ("parent_doc_id", models.PayloadSchemaType.KEYWORD),
            ("chunk_type", models.PayloadSchemaType.KEYWORD),
        ]
        if kind == "san_profile":
            schemas.extend([
                ("san_id", models.PayloadSchemaType.INTEGER),
                ("district_folded", models.PayloadSchemaType.KEYWORD),
                ("amenity_tags", models.PayloadSchemaType.KEYWORD),
                ("min_price_30m", models.PayloadSchemaType.INTEGER),
                ("max_price_30m", models.PayloadSchemaType.INTEGER),
                ("rating_avg", models.PayloadSchemaType.FLOAT),
            ])
        else:
            schemas.extend([
                ("topic", models.PayloadSchemaType.KEYWORD),
                ("tags", models.PayloadSchemaType.KEYWORD),
            ])
        for field_name, field_schema in schemas:
            try:
                self._client.create_payload_index(
                    collection_name=collection_name_str,
                    field_name=field_name,
                    field_schema=field_schema,
                )
            except Exception:
                # Khong chan qua trinh ingest neu phien ban Qdrant bo qua index phu.
                pass

    def upsert(self, kind: str, docs: Sequence[Document]) -> int:
        if not docs:
            return 0
        name = self.collection_for(kind)
        vectors = self._embedder.embed_passages([d.text for d in docs])
        points = [
            models.PointStruct(
                # UUID sinh tu doc_id => ingest lai la ghi de, khong nhan ban.
                id=uuid.uuid5(uuid.NAMESPACE_URL, d.doc_id).hex,
                vector=vector.tolist(),
                payload={"doc_id": d.doc_id, "text": d.text, **d.payload},
            )
            for d, vector in zip(docs, vectors)
        ]
        self._client.upsert(collection_name=name, points=points, wait=True)
        return len(points)

    def search(self, kind: str, query: str, limit: int = 5) -> list[dict[str, Any]]:
        vector = self._embedder.embed_queries([query])[0].tolist()
        fetch_k = max(limit * 4, 15)
        hits = self._client.query_points(
            collection_name=self.collection_for(kind),
            query=vector,
            limit=fetch_k,
            with_payload=True,
        ).points
        raw = [{"score": h.score, **(h.payload or {})} for h in hits]
        return hybrid_rerank(query, raw, limit=limit, has_dense=True)

    def count(self, kind: str) -> int:
        return self._client.count(self.collection_for(kind), exact=True).count
