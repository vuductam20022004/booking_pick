"""Kiem tra ket noi toi LLM truoc khi chay ca agent.

    python scripts/check_llm.py
    python scripts/check_llm.py --provider gemini

Tach rieng vi khi agent tra loi sai, cau hoi dau tien luon la "goi duoc model
chua". Bai nay tra loi dung cau do trong mot giay, khong keo theo Qdrant hay
backend Java — nen loai tru duoc nguyen nhan rat nhanh.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from app.config import load_settings  # noqa: E402
from app.llm import LLMError, Message  # noqa: E402
from app.llm.factory import _build_one  # noqa: E402

PROMPT = "Trả lời đúng một từ: pickleball chơi bằng vợt hay bằng chân?"


def main() -> int:
    parser = argparse.ArgumentParser(description="Thu goi LLM")
    parser.add_argument("--provider", help="qwen | gemini | fake (mac dinh: LLM_PROVIDER)")
    args = parser.parse_args()

    settings = load_settings()
    name = args.provider or settings.llm_provider
    provider = _build_one(name, settings)

    info = {
        "qwen": (settings.qwen_api_key, settings.qwen_model, settings.qwen_base_url),
        "gemini": (settings.gemini_api_key, settings.gemini_model, settings.gemini_base_url),
        "openrouter": (
            settings.openrouter_api_key,
            settings.openrouter_model,
            settings.openrouter_base_url,
        ),
    }
    key, model, base = info.get(name, ("-", "-", "-"))

    print(f"Nha cung cap : {name}")
    print(f"Model        : {model}")
    print(f"Endpoint     : {base}")
    print(f"API key      : {'co (' + str(len(key)) + ' ky tu)' if key else 'CHUA CO'}")
    if name == "openrouter":
        print(f"Suy luan     : {'bat' if settings.openrouter_reasoning else 'tat'}")
    print()

    started = time.perf_counter()
    try:
        answer = provider.complete([Message("user", PROMPT)], task="check", max_tokens=32)
    except LLMError as exc:
        print(f"HONG: {exc}")
        if "cau tra loi rong" in str(exc):
            print(
                "\nGoi y: model suy luan tieu het max_tokens vao phan nghi. "
                "Dat OPENROUTER_REASONING=off trong .env, hoac tang max_tokens."
            )
        if name == "qwen" and "401" in str(exc):
            print(
                "\nGoi y: khoa DashScope phan theo vung. Khoa tao o ban quoc te "
                "phai dung endpoint dashscope-intl.aliyuncs.com, khoa tao o ban "
                "Trung Quoc phai dung dashscope.aliyuncs.com. Doi QWEN_BASE_URL "
                "trong .env cho khop."
            )
        return 1

    print(f"OK ({time.perf_counter() - started:.1f}s)")
    print(f"Tra loi: {answer.strip()[:200]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
