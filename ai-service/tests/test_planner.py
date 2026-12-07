"""Kiem thu phan tinh o gio — phan khong duoc phep sai.

Day la logic quyet dinh nguoi dung bi dat vao khung gio nao. No chay bang
Python thuan chinh la de kiem duoc nhu the nay.
"""
from __future__ import annotations

from datetime import datetime, time

import pytest

from app.booking.planner import (
    PlanError,
    Slot,
    build_slots,
    check_not_past,
    check_within_open_hours,
    free_fields,
    parse_open_hours,
)


# ------------------------------------------------------------- build_slots

def test_cat_dung_so_o():
    slots = build_slots("19:00", 90)
    assert [(s.time_start, s.time_end) for s in slots] == [
        ("19:00:00", "19:30:00"),
        ("19:30:00", "20:00:00"),
        ("20:00:00", "20:30:00"),
    ]


def test_gio_le_bi_tu_choi():
    with pytest.raises(PlanError, match="đầu giờ hoặc đúng phút 30"):
        build_slots("19:15", 60)


@pytest.mark.parametrize("duration", [0, -30, 45, 100])
def test_thoi_luong_khong_phai_boi_so_30(duration):
    with pytest.raises(PlanError):
        build_slots("19:00", duration)


def test_qua_dai_bi_chan():
    with pytest.raises(PlanError, match="tối đa"):
        build_slots("08:00", 300)


def test_vuot_qua_nua_dem_bi_chan():
    with pytest.raises(PlanError, match="nửa đêm"):
        build_slots("23:00", 120)


# -------------------------------------------------------- parse_open_hours

@pytest.mark.parametrize(
    "raw,expected",
    [
        ("05:00 - 22:00", (time(5, 0), time(22, 0))),
        ("06:00-23:00", (time(6, 0), time(23, 0))),
        ("5h30 - 22h30", (time(5, 30), time(22, 30))),
        # Du lieu that co ca nhung o nhu the nay.
        ("5", None),
        (None, None),
        ("", None),
    ],
)
def test_doc_gio_mo_cua(raw, expected):
    assert parse_open_hours(raw) == expected


def test_doc_khong_duoc_gio_mo_cua_thi_khong_chan_nguoi_dung():
    # Khong doc duoc gio mo cua la loi du lieu, khong phai loi cua khach.
    check_within_open_hours(build_slots("19:00", 60), parse_open_hours("5"))


def test_ngoai_gio_mo_cua_bi_chan():
    with pytest.raises(PlanError, match="mở cửa"):
        check_within_open_hours(build_slots("23:00", 30), (time(5, 0), time(22, 0)))


def test_dung_sat_gio_dong_cua_van_duoc():
    check_within_open_hours(build_slots("21:30", 30), (time(5, 0), time(22, 0)))


# ---------------------------------------------------------- check_not_past

NOW = datetime(2026, 10, 27, 14, 0)


def test_ngay_da_qua_bi_chan():
    with pytest.raises(PlanError, match="đã qua"):
        check_not_past("2026-10-26", build_slots("19:00", 60), NOW)


def test_gio_da_qua_trong_hom_nay_bi_chan():
    with pytest.raises(PlanError, match="đã qua"):
        check_not_past("2026-10-27", build_slots("13:00", 60), NOW)


def test_gio_con_lai_trong_hom_nay_van_duoc():
    check_not_past("2026-10-27", build_slots("19:00", 60), NOW)


def test_ngay_mai_van_duoc():
    check_not_past("2026-10-28", build_slots("06:00", 60), NOW)


# ------------------------------------------------------------- free_fields

BOOKED = [
    {"field_id": "A1", "time_start": "19:00:00", "time_end": "19:30:00",
     "booking_date": "2026-10-28"},
    {"field_id": "A2", "time_start": "20:00:00", "time_end": "20:30:00",
     "booking_date": "2026-10-28"},
    # Cung san cung gio nhung NGAY KHAC — khong duoc tinh la ban.
    {"field_id": "A3", "time_start": "19:00:00", "time_end": "19:30:00",
     "booking_date": "2026-10-29"},
]
FIELDS = ["A1", "A2", "A3", "A4"]


def test_loai_san_bi_trung_gio():
    slots = build_slots("19:00", 60)  # 19:00-20:00
    # A1 ban 19:00-19:30 nen bi loai. A2 ban 20:00-20:30, bat dau DUNG LUC
    # yeu cau ket thuc, nen van con trong — day la cho de cai nham thanh
    # trung gio neu so sanh bang <= thay vi <.
    assert free_fields(FIELDS, BOOKED, "2026-10-28", slots) == ["A2", "A3", "A4"]


def test_cham_vao_don_da_co_thi_bi_loai():
    slots = build_slots("19:30", 60)  # 19:30-20:30, de len 20:00-20:30 cua A2
    assert free_fields(FIELDS, BOOKED, "2026-10-28", slots) == ["A1", "A3", "A4"]


def test_ngay_khac_khong_anh_huong():
    slots = build_slots("19:00", 30)
    assert "A3" in free_fields(FIELDS, BOOKED, "2026-10-28", slots)


def test_giap_ranh_khong_tinh_la_trung():
    # Da ban 19:00-19:30; dat 19:30-20:00 thi khong giao nhau.
    slots = [Slot("19:30:00", "20:00:00")]
    assert "A1" in free_fields(FIELDS, BOOKED, "2026-10-28", slots)


def test_khong_con_san_nao_thi_tra_rong():
    slots = build_slots("19:00", 30)
    assert free_fields(["A1"], BOOKED, "2026-10-28", slots) == []
