# DevCraft Official Engineering Handbook

**Organization:** `Team-DoD-Devcraft` (Team DoD — University Software Engineering Project)  
**Platform:** DevCraft — Modular Software Engineering Learning Platform  
**Repository:** `Team-DoD-Devcraft/devcraft-infrastructure`  
**Version:** 1.0 (Initial Engineering Baseline & Live Repository Audit)

---

## 1. Purpose & Audience

This handbook establishes a single, evidence-based engineering standard for all eight DevCraft project repositories (one React + TypeScript frontend, six Node.js/Express backend microservices, and one central infrastructure repository) plus the `.github` organization profile repository.

It is written for university software engineering developers working collaboratively in a multi-repository microservices setup. Every architectural standard in this handbook is grounded in **actual inspected source code and live GitHub organization state** rather than assumptions, and every recommendation explains the engineering rationale and trade-offs behind it.

### Status Classification Legend

Throughout every document in this handbook, technical statements are explicitly tagged using five labels so the team never confuses live behavior with future plans:

| Status Tag | Meaning |
| :--- | :--- |
| `[Current implementation]` | Verified directly in inspected local/remote repository files or live GitHub API state. |
| `[Agreed architecture]` | Confirmed architectural decision approved by Team DoD leadership (`Team-DoD-Devcraft`). |
| `[Recommended improvement]` | Technical upgrade proposed to resolve an audit gap, security risk, or operational hazard. |
| `[Not yet implemented]` | Planned service, configuration, or integration whose repository or implementation does not exist yet. |
| `[Requires team decision]` | Open architectural choice where the team must settle on one convention before implementation. |

---

## 2. High-Level Platform Architecture

![DevCraft High-Level Platform Architecture](diagrams/01-high-level-architecture.svg)

*Maintainable Mermaid source: [01-high-level-architecture.mmd](diagrams/01-high-level-architecture.mmd)*

---

## 3. Initial Repository Audit Summary

Before writing standards, we audited all accessible repositories in `Team-DoD-Devcraft` and verified mirror backups of teammate-owned source repositories.

### 3.1 Confirmed Current Implementation `[Current implementation]`

| Repository | Location / Branch Audited | Confirmed Stack & Key Capabilities |
| :--- | :--- | :--- |
| `Team-DoD-Devcraft/devcraft-theory-dojo-backend` | Local + GitHub `main` (`1e50cfc`) | **Reference backend microservice.** Node 20, Express `4.19.2`, Mongoose `8.4.0`, Zod `4.6.7`, Helmet `8.3.0`, `express-rate-limit` `8.7.1`, Jest `30.5.2`, Supertest `7.3.1`, ESLint `10.17.0` (`eslint.config.mjs`), Prettier `3.10.2`. Clean `src/app.js` + `src/index.js` separation, `validateEnv()`, `connectDB()`, RS256/ES256 + JWKS JWT verification (`src/utils/jwt.js`), explicit DTOs (`src/utils/dtos.js`), server-side grading & optimistic concurrency (`Progress`), `/api/health` + `/api/ready`, graceful `SIGINT`/`SIGTERM` shutdown, multi-stage non-root `Dockerfile`, `docs/openapi.yaml`, CI (`ci.yml`), security workflow (`security.yml`), Dependabot, and active `main` ruleset (`29431452`). |
| `Team-DoD-Devcraft/devcraft` | Local + GitHub `develop` (`28d4a60`), `main` (`b5f5c01`), `feature/theory-dojo` (`6c87cf2`) | Shared React + TypeScript + Vite SPA. On `develop`, contains 7 UI modules (`arena-simulator`, `auth-arena`, `blogs-community`, `guided`, `landing-dashboard`, `mentorship`, `theory-dojo`), multi-stage `Dockerfile` (`node:20-alpine` -> `nginx:alpine`), `nginx.conf` (SPA routing on port `80`), `.dockerignore`, and `frontend-ci.yml` (`tsc --noEmit`, `lint`, `build`). Migrated to `Team-DoD-Devcraft` with `frontend-team` Write access and active `main` ruleset (`25540886`). |
| `Team-DoD-Devcraft/devcraft-infrastructure` | Local + GitHub `main` (`bfb5f3b`) | Central `compose.yaml` (currently defining `theory-dojo-api` with `/api/ready` healthcheck), `.env.example`, `scripts/start.sh`, `scripts/stop.sh`, `docs/{architecture,deployment,troubleshooting}.md`, `SECURITY.md`, `CONTRIBUTING.md`, `.github/CODEOWNERS`, `validate-compose.yml` (secret pattern scan + `docker compose config`), and active `main` ruleset (`29431096`). |
| `Team-DoD-Devcraft/.github` | GitHub `main` (`ba50541`) | Public organization profile `profile/README.md`, shared `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md`, PR and issue templates, active `main` ruleset (`29431097`). |
| `inusha-thathsara/devcraft-guided-backend` | Verified mirror backup (`d52b45b`, personal account) | TypeScript `5.5.4` + `tsx`, Express `4.21.2`, Mongoose `8.9.5`, `jsonwebtoken` `9.0.2`, `@babel/*` `7.26.x`, ESLint `8.57.1`. Implements 6 Mongoose models (`GuidedProject`, `ProjectStep`, `UserProjectProgress`, `UserStepAttempt`, `AntiBoredomMeme`, `MemeTriggerLog`), 3 services (`astValidationService`, `jestSandboxRunner`, `memeService`), and seed scripts on port `5002`. |
| `Dinisuru-PWL/Hybrid-Mentorship-backend` | Verified mirror backup (`579f657`, personal account) | Early ESM TypeScript `5.6.3` (`"type": "module"`) + Express `4.21.1` mock-data scaffold (`src/data/mockData.ts`, `src/routes/mentorshipRoutes.ts`). Exposes `/api/health`, `/api/mentors`, `/api/sessions`, `/api/book-mentor`. |

### 3.2 Incomplete or Unavailable Implementations `[Not yet implemented]`

- **`devcraft-auth-backend`** — Planned (`Port 5000`, DB `devcraft_auth`). Repository not yet created under `Team-DoD-Devcraft` or found locally. Designated CODEOWNERS: `@Lokupathirage-Tihara`, `@kaushalyawijesiri0-lang`.
- **`devcraft-debug-arena-backend`** — Planned (`Port 5003`, DB `devcraft_debug_arena`). Repository not yet created or found locally. Designated CODEOWNERS: `@Anushka1official`.
- **`devcraft-blogs-backend`** — Planned (`Port 5004`, DB `devcraft_blogs`). Repository not yet created or found locally. Designated CODEOWNERS: `@Lokupathirage-Tihara`.
- **Frontend `main` vs. `develop` parity** — `devcraft` `main` (`b5f5c01`) still contains only the early repository scaffold; the working application, `Dockerfile`, `nginx.conf`, and `frontend-ci.yml` reside on `develop` (`28d4a60`).
- **Missing Docker/CI/Test infrastructure** — Neither `devcraft-guided-backend` nor `Hybrid-Mentorship-backend` currently has a `Dockerfile`, `.dockerignore`, Jest test suite, Prettier config, or GitHub Actions CI workflow.

### 3.3 Inconsistent Patterns Discovered `[Current implementation]`

1. **JavaScript vs. TypeScript & Module System Split:** Theory Dojo uses CommonJS JavaScript; Guided Workspace uses TypeScript compiled to CommonJS; Mentorship uses ESM TypeScript (`"type": "module"`).
2. **Authentication Drift:** Theory Dojo verifies asymmetric `RS256`/`ES256` JWTs via JWKS and disables dev session issuance in production. Guided Workspace uses symmetric `HS256` with a hardcoded dev fallback secret (`devcraft-guided-dev-secret-change-in-prod`) and an always-enabled passwordless `POST /api/auth/session` (7-day expiry). Mentorship has no authentication middleware.
3. **Port `5000` Collision:** `Hybrid-Mentorship-backend` defaults to `PORT=5000` (and frontend `mentorshipApi.ts` hardcodes `http://localhost:5000/api`), directly colliding with the agreed Auth service port (`5000`). The agreed Mentorship port is `5005`.
4. **Database Naming Drift:** Guided Workspace `.env.example` points to `devcraft_guided` instead of the agreed `devcraft_guided_workspace`.
5. **Health & Response Envelope Inconsistency:** Theory Dojo implements `/api/health` (liveness) and `/api/ready` (DB readiness) with consistent JSON envelopes and explicit DTOs; Guided Workspace exposes `/health` without `/api/ready`; Mentorship exposes `/api/health` without a DB connection.

### 3.4 Missing Engineering Standards `[Recommended improvement]`

- **Least-Privilege MongoDB Atlas Users:** Transition from any legacy shared Atlas credential to six scoped custom-role database users (`auth_service_user`, `theory_dojo_user`, `guided_workspace_user`, `debug_arena_user`, `blogs_service_user`, `mentorship_user`).
- **Reverse-Proxy Gateway for Browser API Traffic:** Frontend `nginx.conf` currently serves static SPA files only and lacks `/api/<service>/*` reverse-proxy routes, security headers, and non-root execution (`nginxinc/nginx-unprivileged`).
- **Automated Dependency & Security Remediation:** `devcraft-theory-dojo-backend` `npm audit --omit=dev` reports two transitive `mongodb` advisories under `mongoose@^8.4.0` (Dependabot PR `#6` open for `mongoose` upgrade); frontend `devcraft/.dockerignore` does not yet exclude `.env*` files.
- **Organization-Wide 2FA Enforcement:** Held until the two remaining member accounts (`Anushka1official` and `Lokupathirage-Tihara`) complete individual 2FA activation on GitHub.
- **Dedicated Integration Test Database & Frontend Unit Tests:** Full Atlas integration tests remain pending a dedicated test database; frontend `package.json` currently has no automated unit test script.

### 3.5 Recommended Target Architecture `[Agreed architecture]`

- **Single Golden Template** across all six backend services (mandatory core folders + opt-in domain folders — no empty boilerplate).
- **Asymmetric Auth Contract** (`devcraft-auth-backend` signs `RS256`/`ES256` JWTs with a private key; all domain services verify locally via cached JWKS).
- **Single-Writer Atlas Isolation** (one managed Atlas cluster, six logical databases, six custom-role least-privilege database users, zero cross-service database reads).
- **Seven-Container Compose Orchestration** (one Nginx SPA + API gateway container exposing port `80`/`443` + six internal non-root backend containers communicating on `devcraft_net`, connecting externally over TLS to MongoDB Atlas).
- **Least-Privilege GitHub Governance** (base permission `None`, `frontend-team` Write on `devcraft`, `backend-team` Read on backends with designated maintainer Write, `platform-team` Read on `devcraft-infrastructure`, active `main` rulesets with required CI checks and CODEOWNERS review).

---

## 4. Handbook Documents & PDF Index

| # | Document | Editable Markdown Source | Generated PDF |
| :---: | :--- | :--- | :--- |
| **01** | **Backend Golden Template Documentation** | [01-backend-golden-template.md](01-backend-golden-template.md) | [01-DevCraft-Backend-Golden-Template.pdf](pdf/01-DevCraft-Backend-Golden-Template.pdf) |
| **02** | **Backend Clean Code, Security & Quality Checklist** | [02-clean-code-quality-security-checklist.md](02-clean-code-quality-security-checklist.md) | [02-DevCraft-Clean-Code-Quality-Security-Checklist.pdf](pdf/02-DevCraft-Clean-Code-Quality-Security-Checklist.pdf) |
| **03** | **Docker & Docker Compose Implementation Guide** | [03-docker-compose-implementation-guide.md](03-docker-compose-implementation-guide.md) | [03-DevCraft-Docker-Compose-Implementation-Guide.pdf](pdf/03-DevCraft-Docker-Compose-Implementation-Guide.pdf) |
| **04** | **Shared Infrastructure & System Integration Guide** | [04-shared-infrastructure-integration-guide.md](04-shared-infrastructure-integration-guide.md) | [04-DevCraft-Shared-Infrastructure-System-Integration.pdf](pdf/04-DevCraft-Shared-Infrastructure-System-Integration.pdf) |
| **05** | **Combined DevCraft Engineering Handbook** | Generated from all four guides + overview | [DevCraft-Engineering-Handbook.pdf](pdf/DevCraft-Engineering-Handbook.pdf) |

---

## 5. Architecture Diagrams Directory

All seven architecture diagrams are maintained in editable Mermaid (`.mmd`) format alongside crisp standalone `.svg` renders in [`diagrams/`](diagrams/):

1. **High-Level Platform Architecture** — [`01-high-level-architecture.mmd`](diagrams/01-high-level-architecture.mmd) · [`01-high-level-architecture.svg`](diagrams/01-high-level-architecture.svg)
2. **Backend Request Lifecycle** — [`02-backend-request-lifecycle.mmd`](diagrams/02-backend-request-lifecycle.mmd) · [`02-backend-request-lifecycle.svg`](diagrams/02-backend-request-lifecycle.svg)
3. **Golden Template Folder Responsibilities** — [`03-golden-template-folder-responsibilities.mmd`](diagrams/03-golden-template-folder-responsibilities.mmd) · [`03-golden-template-folder-responsibilities.svg`](diagrams/03-golden-template-folder-responsibilities.svg)
4. **Docker Compose Container Architecture** — [`04-docker-compose-container-architecture.mmd`](diagrams/04-docker-compose-container-architecture.mmd) · [`04-docker-compose-container-architecture.svg`](diagrams/04-docker-compose-container-architecture.svg)
5. **MongoDB Atlas & Service Data Boundaries** — [`05-mongodb-atlas-data-boundaries.mmd`](diagrams/05-mongodb-atlas-data-boundaries.mmd) · [`05-mongodb-atlas-data-boundaries.svg`](diagrams/05-mongodb-atlas-data-boundaries.svg)
6. **Authentication & Token Verification** — [`06-auth-token-verification.mmd`](diagrams/06-auth-token-verification.mmd) · [`06-auth-token-verification.svg`](diagrams/06-auth-token-verification.svg)
7. **GitHub PR & CI Workflow** — [`07-github-pr-ci-workflow.mmd`](diagrams/07-github-pr-ci-workflow.mmd) · [`07-github-pr-ci-workflow.svg`](diagrams/07-github-pr-ci-workflow.svg)
