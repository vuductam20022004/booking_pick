"""Chay mot loat cau hoi that qua API dang chay va in ket qua de doc bang mat.

    python scripts/smoke_chat.py
    python scripts/smoke_chat.py --token <JWT>   # de thu duoc ca nhanh dat san

Khac voi eval/run_eval.py (do bang so, khong co LLM), bai nay la de NGUOI doc:
cau van co tu nhien khong, co bia khong, co dung nhanh khong. Chua co cach
cham diem tu dong cho chuyen do nen cu in ra va doc.
"""
from __future__ import annotations

import argparse
import json
import sys
import time

import httpx

# (cac nhanh CHAP NHAN DUOC, cau hoi). Mot so cau that su co hai duong
# tra loi deu dung — vd "san mo cua tu may gio" co the tra loi bang FAQ
# (co quy tac chung) hoac bang ho so san (gio that cua tung san). Ep mot
# dap an o nhung cau nhu vay chi tao bao dong gia.
CASES: list[tuple[set[str], str]] = [
    ({"faq", "advisory"}, "san mo cua tu may gio"),
    ({"faq"}, "tôi lỡ bấm xác nhận 2 lần có bị trừ tiền 2 lần không"),
    ({"faq"}, "co the tra tien bang nhung cach nao"),
    ({"faq"}, "quên mật khẩu thì làm sao"),
    ({"advisory"}, "sân nào ở cầu giấy"),
    ({"advisory"}, "em mới tập chơi nên đặt sân nào"),
    ({"advisory"}, "san nao re nhat"),
    ({"advisory"}, "sân nào mở cửa sớm nhất"),
    ({"booking"}, "đặt sân cầu giấy mai 7h tối 1 tiếng"),
    ({"booking"}, "tôi muốn đặt sân"),
    # Cau ngoai pham vi: agent PHAI noi khong co du lieu, khong duoc bia.
    ({"faq", "advisory"}, "sân có bán bia không"),
]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--url", default="http://127.0.0.1:8000/chat")
    parser.add_argument("--token", default="")
    args = parser.parse_args()

    headers = {"Authorization": f"Bearer {args.token}"} if args.token else {}
    lech = 0

    for expected, question in CASES:
        started = time.perf_counter()
        try:
            response = httpx.post(
                args.url, json={"message": question}, headers=headers, timeout=120
            )
            data = response.json()
        except Exception as exc:  # noqa: BLE001 - day la script chay tay
            print(f"[LOI ] {question}\n       {exc}\n")
            lech += 1
            continue

        intent = data.get("intent", "?")
        mark = " " if intent in expected else "!"
        if mark == "!":
            lech += 1

        print(f"[{intent:<9}]{mark} {question}   ({time.perf_counter() - started:.1f}s)")
        print(f"   -> {data.get('answer', '').strip()}")
        if data.get("proposal"):
            p = data["proposal"]
            print(f"   DE NGHI: {p['clubName']} / {p['fieldName']} / {p['bookingDate']} "
                  f"/ {p['totalHour']}h / {p['totalPrice']}")
        if data.get("sources"):
            print(f"   nguon: {', '.join(data['sources'][:3])}")
        print()

    print(f"{len(CASES) - lech}/{len(CASES)} cau di dung nhanh mong doi "
          "(dau ! la lech — doc ky xem lech co hop ly khong)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
