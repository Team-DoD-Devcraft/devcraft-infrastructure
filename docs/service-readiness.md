# Microservice Infrastructure & Docker Compose Readiness Report

This document tracks platform readiness before adding services to `compose.yaml`. **Only services meeting container, healthcheck, auth, and test prerequisites are wired into `compose.yaml`.**

## Dependency Architecture

```mermaid
flowchart LR
  FE["devcraft (Frontend, Nginx/Vite)"] --> AUTH["devcraft-auth-backend (Port 5000 - MISSING)"]
  FE --> TD["theory-dojo-api (Port 5001 - READY)"]
  FE --> GW["guided-workspace-api (Port 5002 - NOT READY)"]
  FE --> DA["debug-arena-api (Port 5003 - CANDIDATE)"]
  FE --> BL["blogs/community-api (Port 5004 - PARTIAL)"]
  FE --> MS["mentorship-api (Port 5005 - SCAFFOLD)"]

  TD -. "JWKS Public Key Verify" .-> AUTH
  DA -. "JWKS (jose)" .-> AUTH
  BL -. "Static RS256 -> Needs JWKS" .-> AUTH
  GW -. "HMAC JWT_SECRET -> Needs JWKS" .-> AUTH

  TD --> DB_TD[("MongoDB Isolated DB")]
  GW --> DB_GW[("MongoDB Isolated DB")]
  DA --> DB_DA[("MongoDB Isolated DB + Evaluator")]
  BL --> DB_BL[("MongoDB Isolated DB")]
```

## Service-by-Service Readiness Matrix (Verified)

| Service Repo | Port | Dockerfile (Non-root) | Node Runtime | Health / Ready | Graceful Shutdown | DB Isolation | Auth Contract | Automated Tests | Compose Status |
|---|---|---|---|---|---|---|---|---|---|
| `devcraft-auth-backend` | `5000` | Unknown (repo missing) | Unknown | Unknown | Unknown | Unknown | Central Issuer | Unknown | **Blocked (repo missing)** |
| `devcraft-theory-dojo-backend` | `5001` | Yes (`Dockerfile`, `USER node`) | `20-alpine` (CI testing `20.x` & `24.x`) | `/api/health`, `/api/ready` | Yes (`SIGINT`/`SIGTERM`) | Dedicated `MONGO_URI` | RS256/ES256 + JWKS | 4 suites / 33 tests (Jest) | **Active in `compose.yaml`** |
| `devcraft-guided-backend` | `5002` | Governance PR adding non-root `Dockerfile` | TS (`24` in new CI) | `/health` (missing `/ready`) | Missing | Dedicated `MONGO_URI` | Symmetric `JWT_SECRET` (non-compliant) | Baseline smoke tests in PR | **Not Ready (Auth & shutdown)** |
| `devcraft-debug-arena-backend` | `5003` | Yes (`Dockerfile`, `USER node` + `Dockerfile.evaluator`) | `24-alpine` (`.nvmrc: 24`) | `/api/health` + compose config | Present (`src/lifecycle.ts`) | Dedicated `MONGO_URI` | `jose` HTTPS JWKS (`AUTH_JWKS_URL`) | 13 `node --test` suites (`mongodb-memory-server-core`) | **Next Candidate (needs Docker socket policy & CI PR merge)** |
| `devcraft_community_backend` | `5004` *(env `PORT`)* | Governance PR adding non-root `Dockerfile` | `24` (CI `quality.yml`) | `/health` routes | Verify `index.ts` | Dedicated `MONGO_URI` | Static `AUTH_JWT_PUBLIC_KEY` only (no JWKS) | Vitest + Supertest (mocked) | **Not Ready (JWKS + Docker validation)** |
| `devcraft-mentorship-backend` | `5005` *(defaults 5000!)* | Governance PR adding non-root `Dockerfile` | `24` | `/api/health` only | Missing | None (in-memory mock data) | None | Smoke tests in PR | **Not Ready (Mock scaffold & port clash `5000`)** |
| `devcraft` (Frontend) | `80` (`5173` dev) | Yes (`Dockerfile` + `nginx.conf` on `develop`, absent from `main`) | `20` in `frontend-ci.yml` (`develop`) | Static Nginx | N/A | N/A | Consumes Auth bearer token | Vitest (13 tests on `develop`) | **Hold until `main`/`develop` sync** |

## Local Development Instructions (Current Scope)

1. Copy `.env.example` to `.env` in `devcraft-infrastructure` and set `THEORY_DOJO_MONGO_URI` (never commit `.env`).
2. Ensure the sibling repository `../devcraft-theory-dojo-backend` exists next to `devcraft-infrastructure` (or override `THEORY_DOJO_BUILD_CONTEXT`).
3. Validate Compose configuration before running:
   ```bash
   docker compose -f compose.yaml config
   ```
4. Start currently ready services:
   ```bash
   docker compose up --build
   ```
5. Verify readiness:
   ```bash
   curl http://localhost:5001/api/ready
   ```
