"""Tests for Hybrid Search, Parent-Child Chunking, Fuzzy Catalog Lookup & Session Memory."""
from __future__ import annotations

from app.api.chat_models import ChatRequest
from app.clients.booking_api import BookingApiClient
from app.hybrid import extract_amenity_tags, extract_district, extract_query_signals, hybrid_rerank
from app.ingest.sources import _price_sentences
from app.memory import SessionMemoryStore, format_memory_block
from app.tools.catalog import find_courts, resolve_club
from app.tools.schema import FindCourts


class _StubCatalogApi(BookingApiClient):
    def __init__(self, clubs):
        super().__init__("http://stub.local")
        self._clubs_data = clubs

    def list_clubs(self, *, lat=None, lng=None, radius_km=None):
        return list(self._clubs_data)


def test_extract_district_and_amenities_with_and_without_diacritics():
    assert extract_district("Số 12 Trần Thái Tông, Cầu Giấy, Hà Nội") == ("Cầu Giấy", "cau giay")
    assert extract_district("khu vuc nam tu liem ha noi") == ("Nam Từ Liêm", "nam tu liem")

    tags = extract_amenity_tags("Có mái che, bãi gửi xe ô tô, nhà vệ sinh sạch sẽ, thuê vợt")
    assert set(tags) >= {"mai_che", "bai_do_xe", "nha_ve_sinh", "thue_vot"}

    sig = extract_query_signals("tim san cau giay co mai che gia duoi 180k")
    assert sig.district_folded == "cau giay"
    assert "mai_che" in sig.amenity_tags
    assert sig.max_price_hour == 180000
    assert sig.max_price_30m == 90000
    assert sig.aspect_hint == "pricing"


def test_hybrid_rerank_parent_child_dedup_and_metadata_boost():
    # Gia su dense vector dua san:2 len truoc, nhung nguoi dung hoi cu the
    # "san cau giay co mai che nha ve sinh" -> san:1 phai vuot len nho BM25 + metadata boost
    # va chi tra ve 1 ban ghi hop nhat per parent_doc_id ("san:1").
    candidates = [
        {
            "doc_id": "san:2:overview",
            "parent_doc_id": "san:2",
            "chunk_type": "overview",
            "kind": "san_profile",
            "san_id": 2,
            "name": "Sân Mỹ Đình",
            "address": "Nam Từ Liêm, Hà Nội",
            "district": "Nam Từ Liêm",
            "district_folded": "nam tu liem",
            "amenities": "Đèn chiếu sáng",
            "amenity_tags": ["den_chieu_sang"],
            "summary_text": "Sân Mỹ Đình ở Nam Từ Liêm.",
            "text": "Sân Mỹ Đình ở Nam Từ Liêm.",
        },
        {
            "doc_id": "san:1:overview",
            "parent_doc_id": "san:1",
            "chunk_type": "overview",
            "kind": "san_profile",
            "san_id": 1,
            "name": "Sân Cầu Giấy",
            "address": "Trần Thái Tông, Cầu Giấy, Hà Nội",
            "district": "Cầu Giấy",
            "district_folded": "cau giay",
            "amenities": "Mái che, nhà vệ sinh, gửi xe",
            "amenity_tags": ["mai_che", "nha_ve_sinh", "bai_do_xe"],
            "summary_text": "Sân Cầu Giấy đầy đủ mái che, nhà vệ sinh, gửi xe.",
            "text": "Sân Cầu Giấy ở Cầu Giấy.",
        },
        {
            "doc_id": "san:1:amenities",
            "parent_doc_id": "san:1",
            "chunk_type": "amenities",
            "kind": "san_profile",
            "san_id": 1,
            "name": "Sân Cầu Giấy",
            "address": "Trần Thái Tông, Cầu Giấy, Hà Nội",
            "district": "Cầu Giấy",
            "district_folded": "cau giay",
            "amenities": "Mái che, nhà vệ sinh, gửi xe",
            "amenity_tags": ["mai_che", "nha_ve_sinh", "bai_do_xe"],
            "summary_text": "Sân Cầu Giấy đầy đủ mái che, nhà vệ sinh, gửi xe.",
            "text": "Tiện ích nổi bật: Mái che, nhà vệ sinh, gửi xe.",
        },
    ]

    hits = hybrid_rerank("san cau giay co mai che nha ve sinh", candidates, limit=5, has_dense=True)
    assert len(hits) == 2
    assert hits[0]["doc_id"] == "san:1"
    assert hits[0]["text"] == "Sân Cầu Giấy đầy đủ mái che, nhà vệ sinh, gửi xe."
    assert set(hits[0]["matched_aspects"]) == {"overview", "amenities"}


def test_price_sentences_clarify_30m_and_hourly_units():
    sentences, table = _price_sentences([("A1", "05:00-17:00", 55000)])
    assert "55.000đ/ô 30 phút (110.000đ/giờ)" in sentences[0]
    assert "55.000đ đến 55.000đ/ô 30 phút" in sentences[1]
    assert "110.000đ - 110.000đ/giờ" in sentences[1]
    assert table["05:00-17:00"]["55000"] == ["A1"]


def test_fuzzy_catalog_find_and_resolve():
    api = _StubCatalogApi([
        {"id": 1, "nameSan": "Sân Pickleball Cầu Giấy", "diaChi": "Số 10 Cầu Giấy, Hà Nội",
         "gioMoCua": "05:00 - 22:00", "tienIch": "Mái che, gửi xe", "diemTrungBinh": 4.8, "soLuotDanhGia": 12},
        {"id": 2, "nameSan": "Sân Mỹ Đình", "diaChi": "Lê Đức Thọ, Nam Từ Liêm, Hà Nội",
         "gioMoCua": "06:00 - 23:00", "tienIch": "Đèn LED, WC"},
    ])
    out = find_courts(api, FindCourts(tool="find_courts", query="tìm sân có mái che ở cầu giấy"), None)
    assert "Sân Pickleball Cầu Giấy" in out
    assert "4.8★ (12)" in out

    resolved = resolve_club(api, "sân cầu giấy hà nội")
    assert resolved["id"] == 1


def test_session_memory_store_retains_entities_across_turns():
    store = SessionMemoryStore()
    store.update(
        "sess-1",
        message="Tìm sân ở Cầu Giấy có mái che lúc 19:00",
        answer="Mình gợi ý Sân Pickleball Cầu Giấy nhé.",
        context=[{"san_id": 1, "name": "Sân Pickleball Cầu Giấy"}],
        proposal=None,
    )
    mem = store.get_or_build("sess-1", [])
    summary = format_memory_block(mem)
    assert "Sân Pickleball Cầu Giấy" in summary
    assert "Cầu Giấy" in summary
    assert "mái che" in summary
    assert "19:00" in summary

    req = ChatRequest(message="Vậy còn giá thì sao?", session_id="sess-1")
    assert req.session_id == "sess-1"
