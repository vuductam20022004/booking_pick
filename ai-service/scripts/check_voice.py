"""Check OpenRouter TTS -> STT with a short synthetic Vietnamese utterance."""
from __future__ import annotations

import argparse
from dataclasses import replace
from getpass import GetPassWarning, getpass
from pathlib import Path
import sys
import warnings

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import settings
from app.textnorm import fold
from app.voice.openrouter import OpenRouterVoice, VoiceError


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prompt-key", action="store_true", help="Read an OpenRouter key without echo.")
    args = parser.parse_args()
    engine = OpenRouterVoice.from_settings(settings)
    if args.prompt_key:
        with warnings.catch_warnings():
            warnings.simplefilter("error", GetPassWarning)
            try:
                key = getpass("OpenRouter key: ").strip()
            except (EOFError, GetPassWarning):
                print("A terminal with hidden input is required.", file=sys.stderr)
                return 2
        engine = replace(engine, base_url="https://openrouter.ai/api/v1", api_key=key)
    try:
        audio = engine.synthesize("Xin chào. Tôi muốn tìm sân pickleball.")
        print(f"TTS OK: {len(audio)} bytes")
        transcript = engine.transcribe(audio, "wav")
    except VoiceError as exc:
        if exc.upstream_status is not None:
            print(f"OpenRouter returned HTTP {exc.upstream_status}.", file=sys.stderr)
        elif exc.__cause__ is not None:
            print(f"Voice check detail: {type(exc.__cause__).__name__}.", file=sys.stderr)
        print(f"Voice check failed: {exc.code} (HTTP {exc.status})", file=sys.stderr)
        return 1
    print(f"STT: {transcript}")
    if "xin chao" not in fold(transcript):
        print("Transcript missed the expected Vietnamese greeting.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
