# SportGo — AI-Powered Pickleball Court Booking & Owner Platform

**Live Demo (HTTPS):** https://sportgo-api.ddnsfree.com

**SportGo** is a full-stack cross-platform Pickleball court booking, community matchmaking, and venue management system powered by **Java Spring Boot**, **Python FastAPI + LangGraph AI Agent + Qdrant**, **Flutter (Web & Mobile)**, and **SQL Server**.

---

## Architecture

```
Browser / Flutter Web (https://sportgo-api.ddnsfree.com)
   └─► Caddy (Auto-HTTPS / Let's Encrypt)
          └─► Nginx Reverse Proxy (Same-Origin + SSE Zero-Buffering)
                 ├─► /api/*          ──► Java Spring Boot (:8080) ──► SQL Server 2022
                 └─► /chat, /voice/* ──► Python AI Service (:8001) ──► Qdrant + OpenRouter LLM
```

---

## Key Features

- **Real-Time Slot Grid & 10-Minute Soft Lock:** Server-Sent Events (`SSE`) broadcast live `SELECTING` presence and atomic `LOCKED` (10-minute hold, `409 Conflict` protection) across concurrent users, plus `PENDING_PAYMENT` 15-minute MoMo TTL expiration.
- **Hybrid RAG & LangGraph AI Agent (Text + Voice):**
  - 4-branch LangGraph orchestrator (`faq`, `advisory`, `booking`, `tools`) with streaming SSE (`/chat/stream`) and OpenRouter STT/TTS voice chat (`/voice/chat`).
  - **Parent-Child Aspect Chunking** (`overview`, `amenities`, `pricing`) + **Hybrid Search** (Dense `multilingual-e5-large` + BM25 + RRF + Metadata Boost) in Qdrant, plus LRU `SessionMemoryStore`.
  - Safe tool execution (`find_courts`, `court_prices`, `court_availability`, `court_weather`, `court_distance`, `find_community_games`, `my_bookings`, `booking_payment`) — AI reads & proposes, Java commits bookings transactionally with idempotency keys.
- **Dedicated Owner Portal (`ROLE_OWNER`):** Separate JWT role & Flutter shell for club owners: KPI dashboard, check-in/note/cancel with real-time slot release, pricing slots, add-on services, and review replies.
- **Multi-Stage Docker Deployment:** Production-ready multi-stage Dockerfiles and Compose stack across 2 AWS EC2 instances (FE+Caddy/Nginx & BE+MSSQL+Qdrant+AI).

---

## Project Structure

- `demo/` — Java 21 / Spring Boot 3.2.2 backend (`Dockerfile`, REST APIs, SSE hub, JPA, Flyway-style SQL migrations).
- `ai-service/` — Python 3.12 / FastAPI / LangGraph / Qdrant RAG & Voice service (`Dockerfile`, `pytest` suite).
- `app_dat_san_master/` — Flutter Web & Mobile client (`Dockerfile`, `Dockerfile.web`, `nginx.conf.template`).
- `deploy/` — Multi-stage Docker Compose stacks (`docker-compose.be.yml`, `docker-compose.fe.ssl.yml`), Caddyfile, and PowerShell deploy scripts.
- `docs/` & `evals/` — Architecture notes, API contracts, and offline verification runners.
