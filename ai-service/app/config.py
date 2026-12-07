"""Cau hinh doc tu bien moi truong (.env)."""
from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent

load_dotenv(ROOT / ".env")


@dataclass(frozen=True)
class Settings:
    qdrant_url: str
    collection_prefix: str
    embedding_model: str
    text_normalize: str

    mssql_host: str
    mssql_port: int
    mssql_db: str
    mssql_user: str
    mssql_password: str
    mssql_driver: str

    # ---- LLM ----
    llm_provider: str          # openrouter | qwen | gemini | fake
    llm_fallback: str          # de trong la khong co du phong
    qwen_model: str
    qwen_base_url: str
    qwen_api_key: str
    gemini_model: str
    gemini_base_url: str
    gemini_api_key: str
    openrouter_model: str
    openrouter_base_url: str
    openrouter_api_key: str = field(repr=False)
    openrouter_reasoning: bool
    llm_timeout_seconds: float

    # ---- Backend Java ----
    booking_api_base_url: str

    # ---- OpenRouter audio ----
    voice_stt_model: str = "openai/gpt-4o-mini-transcribe"
    voice_tts_model: str = "openai/gpt-audio-mini"
    voice_name: str = "alloy"
    voice_timeout_seconds: float = 25
    weatherapi_key: str = field(default="", repr=False)

    @property
    def mssql_conn_str(self) -> str:
        return (
            f"DRIVER={{{self.mssql_driver}}};"
            f"SERVER={self.mssql_host},{self.mssql_port};"
            f"DATABASE={self.mssql_db};"
            f"UID={self.mssql_user};PWD={self.mssql_password};"
            "TrustServerCertificate=yes;"
        )


def load_settings() -> Settings:
    openrouter_key = os.getenv("OPENROUTER_API_KEY", "").strip()
    return Settings(
        weatherapi_key=os.getenv("WEATHERAPI_KEY", "").strip(),
        qdrant_url=os.getenv("QDRANT_URL", "http://localhost:6333"),
        collection_prefix=os.getenv("QDRANT_COLLECTION_PREFIX", "datsan"),
        embedding_model=os.getenv(
            "EMBEDDING_MODEL", "intfloat/multilingual-e5-large"
        ),
        text_normalize=os.getenv("TEXT_NORMALIZE", "fold"),
        mssql_host=os.getenv("MSSQL_HOST", "localhost"),
        mssql_port=int(os.getenv("MSSQL_PORT", "1433")),
        mssql_db=os.getenv("MSSQL_DB", "appDatSan"),
        mssql_user=os.getenv("MSSQL_USER", "sa"),
        mssql_password=os.getenv("MSSQL_PASSWORD", ""),
        mssql_driver=os.getenv("MSSQL_DRIVER", "ODBC Driver 17 for SQL Server"),
        llm_provider=os.getenv("LLM_PROVIDER", "openrouter"),
        llm_fallback=os.getenv("LLM_FALLBACK", ""),
        qwen_model=os.getenv("QWEN_MODEL", "qwen-plus"),
        qwen_base_url=os.getenv(
            "QWEN_BASE_URL",
            "https://dashscope-intl.aliyuncs.com/compatible-mode/v1",
        ),
        qwen_api_key=os.getenv("DASHSCOPE_API_KEY", ""),
        gemini_model=os.getenv("GEMINI_MODEL", "gemini-2.0-flash"),
        gemini_base_url=os.getenv(
            "GEMINI_BASE_URL",
            "https://generativelanguage.googleapis.com/v1beta/openai",
        ),
        gemini_api_key=os.getenv("GEMINI_API_KEY", ""),
        openrouter_model=os.getenv("OPENROUTER_CHAT_MODEL", "openai/gpt-4.1-mini"),
        openrouter_base_url=os.getenv(
            "OPENROUTER_BASE_URL", "https://openrouter.ai/api/v1"
        ),
        openrouter_api_key=openrouter_key,
        openrouter_reasoning=os.getenv("OPENROUTER_REASONING", "off").lower()
        in ("on", "1", "true"),
        llm_timeout_seconds=float(os.getenv("LLM_TIMEOUT_SECONDS", "30")),
        booking_api_base_url=os.getenv("BOOKING_API_BASE_URL", "http://localhost:8080"),
        voice_stt_model=os.getenv("VOICE_STT_MODEL", "openai/gpt-4o-mini-transcribe"),
        voice_tts_model=os.getenv("VOICE_TTS_MODEL", "openai/gpt-audio-mini"),
        voice_name=os.getenv("VOICE_NAME", "alloy"),
        voice_timeout_seconds=float(os.getenv("VOICE_TIMEOUT_SECONDS", "25")),
    )


settings = load_settings()
