"""Do chat luong truy hoi: recall@k va MRR. Khong goi LLM nao.

    python eval/run_eval.py
    python eval/run_eval.py --model intfloat/multilingual-e5-large --ingest
    python eval/run_eval.py --show-misses

Bai do nay la cai chot: no cho biet kho vector co MANG DUNG ngu lieu ve hay
khong. Neu recall@5 thap thi khong model sinh nao cuu duoc — agent se tra loi
tu tin tren ngu lieu sai. Vi vay no chay duoc truoc khi co dong code LLM nao.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

K_VALUES = (1, 3, 5)


def evaluate(store, kind: str, cases: list[dict], max_k: int) -> dict:
    rows = []
    for case in cases:
        hits = store.search(kind, case["q"], limit=max_k)
        got = [h["doc_id"] for h in hits]
        expect = set(case["expect"])
        rank = next((i + 1 for i, doc_id in enumerate(got) if doc_id in expect), None)
        rows.append({"q": case["q"], "expect": sorted(expect), "got": got, "rank": rank})

    total = len(rows) or 1
    metrics = {f"recall@{k}": sum(1 for r in rows if r["rank"] and r["rank"] <= k) / total
               for k in K_VALUES}
    metrics["mrr"] = sum(1 / r["rank"] for r in rows if r["rank"]) / total
    metrics["n"] = len(rows)
    return {"metrics": metrics, "rows": rows}


def main() -> None:
    parser = argparse.ArgumentParser(description="Do recall cua truy hoi")
    parser.add_argument("--model", help="ghi de EMBEDDING_MODEL cho lan chay nay")
    parser.add_argument(
        "--normalize",
        choices=("none", "augment", "fold"),
        help="ghi de TEXT_NORMALIZE cho lan chay nay",
    )
    parser.add_argument("--ingest", action="store_true", help="nap lai du lieu truoc khi do")
    parser.add_argument("--show-misses", action="store_true", help="in cac cau truot")
    parser.add_argument("--save", action="store_true", help="luu ket qua vao eval/results/")
    args = parser.parse_args()

    if args.model:
        os.environ["EMBEDDING_MODEL"] = args.model
    if args.normalize:
        os.environ["TEXT_NORMALIZE"] = args.normalize

    # Import sau khi da dat bien moi truong, vi config doc env luc import.
    from app.config import load_settings
    from app.embeddings import Embedder
    from app.vectorstore import VectorStore

    settings = load_settings()
    print(f"Model: {settings.embedding_model}  |  chuan hoa: {settings.text_normalize}")

    embedder = Embedder(settings.embedding_model, settings.text_normalize)
    store = VectorStore(settings.qdrant_url, embedder, settings.collection_prefix)

    if args.ingest:
        from app.ingest.run_ingest import KINDS
        from app.ingest.sources import load_faq, load_san_profiles

        for kind in KINDS:
            docs = (
                load_faq(settings.text_normalize)
                if kind == "faq"
                else load_san_profiles(settings, settings.text_normalize)
            )
            store.recreate(kind)
            store.upsert(kind, docs)
        print("Da nap lai du lieu.")

    suite = yaml.safe_load((ROOT / "eval" / "questions.yaml").read_text(encoding="utf-8"))
    max_k = max(K_VALUES)

    started = time.perf_counter()
    report: dict = {
        "model": settings.embedding_model,
        "normalize": settings.text_normalize,
        "dim": embedder.dim,
        "by_kind": {},
    }
    for kind, cases in suite.items():
        report["by_kind"][kind] = evaluate(store, kind, cases, max_k)
    report["seconds"] = round(time.perf_counter() - started, 1)

    all_rows = [r for k in report["by_kind"].values() for r in k["rows"]]
    total = len(all_rows) or 1
    report["overall"] = {
        **{f"recall@{k}": sum(1 for r in all_rows if r["rank"] and r["rank"] <= k) / total
           for k in K_VALUES},
        "mrr": sum(1 / r["rank"] for r in all_rows if r["rank"]) / total,
        "n": len(all_rows),
    }

    def line(label: str, m: dict) -> str:
        scores = "  ".join(f"recall@{k}={m[f'recall@{k}']:.2f}" for k in K_VALUES)
        return f"{label:<14} n={m['n']:<3} {scores}  MRR={m['mrr']:.3f}"

    print()
    for kind, result in report["by_kind"].items():
        print(line(kind, result["metrics"]))
    print(line("TONG", report["overall"]))
    print(f"\n({report['seconds']}s, so chieu {embedder.dim})")

    if args.show_misses:
        print("\n--- Cau truot (khong co tai lieu dung trong top-5) ---")
        for kind, result in report["by_kind"].items():
            for row in result["rows"]:
                if row["rank"] is None:
                    print(f"[{kind}] {row['q']}")
                    print(f"    can : {row['expect']}")
                    print(f"    nhan: {row['got']}")

    if args.save:
        out_dir = ROOT / "eval" / "results"
        out_dir.mkdir(exist_ok=True)
        slug = settings.embedding_model.split("/")[-1]
        path = out_dir / f"{slug}__{settings.text_normalize}.json"
        path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"\nDa luu: {path}")


if __name__ == "__main__":
    main()
