# 04 — DevCraft Shared Infrastructure & System Integration Guide

**Document ID:** `DEVCRAFT-STD-04`  
**Scope:** End-to-end inventory and integration architecture of every shared system supporting Team DoD DevCraft  
**Security Notice:** Zero real connection strings, passwords, private keys, GitHub tokens, or private IP allowlists appear in this document. All examples use safe placeholders only.

---

## Central Shared Infrastructure Inventory

| Shared Component | Purpose | Services Using It | Designated Owner(s) | Environment(s) | Access Requirements | Failure Impact | Security Considerations |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **MongoDB Atlas Cluster** | Managed cloud NoSQL persistence (6 isolated logical databases) | All 6 backend microservices (`devcraft-theory-dojo-backend` active; Guided active on personal DB; others planned) | Org Owners (`kaushalyawijesiri0-lang`, `Lokupathirage-Tihara`) | Dev, Test (dedicated DB), Prod | TLS `mongodb+srv://`, scoped custom-role DB user per service, IP allowlist | Complete API write/read outage (`/api/ready` -> `503`) | Eliminate legacy shared DB user; enforce custom single-DB `readWrite` roles; never allow unrestricted `0.0.0.0/0` in prod. |
| **Shared Auth Service (`devcraft-auth-backend`)** | User identity, password auth, asymmetric JWT (`RS256`/`ES256`) signing, JWKS endpoint | `devcraft` frontend (login) + all 5 domain microservices (local JWKS verification) | `@Lokupathirage-Tihara`, `@kaushalyawijesiri0-lang` | Planned (Dev, Prod) | Private signing key strictly inside Auth; public `/.well-known/jwks.json` over internal/HTTPS network | Login stops immediately; domain APIs keep verifying active tokens until JWKS cache & token TTL expire | Private key never leaves Auth container; short access-token TTL (15m); disable dev session routes in prod. |
| **GitHub Organization (`Team-DoD-Devcraft`)** | Source control, team RBAC, PR reviews, rulesets, Private Vulnerability Reporting | All 8 project repos + `.github` org profile | Primary: `kaushalyawijesiri0-lang`; Second: `Lokupathirage-Tihara` | All (GitHub Free, Public repos) | Authenticated GitHub accounts, 2FA (3/5 verified; 2 pending before org enforcement), team/collaborator RBAC | Blocks code merges & collaboration | Base permission = `None`; strict per-service Write ownership; public repos require strict secret hygiene & PVR. |
| **GitHub Actions CI/CD** | Automated linting, formatting, tests, Compose validation, secret scanning, npm audit | `devcraft-theory-dojo-backend`, `devcraft-infrastructure`, `devcraft` (`develop`); others pending | Repo `CODEOWNERS` + `platform-team` | CI (`ubuntu-latest`) | Scoped `GITHUB_TOKEN`; future dedicated test-DB secret only | PR merge blocked by required status checks | Never bypass failing checks; scan tracked content (not just `.env` filenames); separate dev vs. prod audit policy. |
| **Docker & `devcraft-infrastructure`** | Multi-container orchestration, shared bridge network (`devcraft_net`), env templates | `theory-dojo-api` (active in `compose.yaml`); all 7 target app containers | `@Lokupathirage-Tihara`, `@kaushalyawijesiri0-lang` | Local Dev, Staging/Demo | Docker Engine + Compose v2; local `.env` (untracked) or GHCR image pull | Local stack or demo VM fails to boot/route traffic | Non-root containers, `.dockerignore` blocks `.env*`, internal backend ports unexposed behind Nginx gateway. |
| **Jira (Team DoD Project)** | Sprint planning, issue tracking, task ownership, PR traceability | All 5 developers across frontend, backend & infra | Team Lead + all 5 members | Project Management | Team Jira workspace accounts | Loss of sprint visibility and PR-to-requirement traceability | Do not attach credentials, `.env` dumps, or private keys to Jira tickets. |

---

## A. MongoDB Atlas — Shared Cluster, Isolated Ownership

`[Agreed architecture]` DevCraft uses **one managed MongoDB Atlas cluster** logically partitioned into **six isolated databases**—one per backend microservice.

> **Critical Principle:** Sharing one Atlas cluster to fit a university budget does **NOT** mean sharing one database credential or letting services query each other's collections. Cross-service database reads create hidden schema coupling where one developer's model refactor silently breaks another developer's microservice.

![MongoDB Atlas Shared Cluster and Service Data Boundaries](diagrams/05-mongodb-atlas-data-boundaries.svg)

### A1. Logical Database & Collection Ownership Map

| Microservice | Target Logical Database | Audited Current Collections / State | Least-Privilege Custom Atlas User `[Recommended improvement]` |
| :--- | :--- | :--- | :--- |
| `devcraft-auth-backend` | `devcraft_auth` | `[Not yet implemented]` Planned: `users`, `roles`, `refresh_tokens` | `auth_service_user` (`readWrite` on `devcraft_auth` ONLY) |
| `devcraft-theory-dojo-backend` | `devcraft_theory_dojo` | `[Current implementation]` `courses`, `lessons`, `puzzles`, `progresses`, `puzzleattempts` | `theory_dojo_user` (`readWrite` on `devcraft_theory_dojo` ONLY) |
| `devcraft-guided-workspace-backend` | `devcraft_guided_workspace` | `[Current implementation]` `guidedprojects`, `projectsteps`, `userprojectprogresses`, `userstepattempts`, `antiboredommemes`, `memetriggerlogs` *(currently configured as `devcraft_guided` in `.env.example` — align before migration)* | `guided_workspace_user` (`readWrite` on `devcraft_guided_workspace` ONLY) |
| `devcraft-debug-arena-backend` | `devcraft_debug_arena` | `[Not yet implemented]` Planned: `challenges`, `submissions`, `hints` | `debug_arena_user` (`readWrite` on `devcraft_debug_arena` ONLY) |
| `devcraft-blogs-backend` | `devcraft_blogs` | `[Not yet implemented]` Planned: `posts`, `comments`, `tags` | `blogs_service_user` (`readWrite` on `devcraft_blogs` ONLY) |
| `devcraft-mentorship-backend` | `devcraft_mentorship` | `[Current implementation]` Mock arrays only (`mockData.ts`); target: `mentors`, `sessions` | `mentorship_user` (`readWrite` on `devcraft_mentorship` ONLY) |

### A2. Scoped Custom Roles vs. Legacy Shared User `[Recommended improvement]`
In MongoDB Atlas, built-in roles such as `readWriteAnyDatabase` or `atlasAdmin` grant access across **every database** in the cluster. Never assign built-in cluster-wide roles to application containers. Instead:
1. Create six **Database Users** in Atlas (`Security -> Database Access`), granting each user a **specific privilege**: `readWrite` restricted strictly to its single database (e.g., `devcraft_theory_dojo`).
2. Rotate and retire any legacy shared developer credential once all services adopt scoped credentials.
3. Use placeholder connection templates only in `.env.example`:
   `THEORY_DOJO_MONGO_URI=mongodb+srv://<theory_dojo_user>:<password>@<cluster-host>/devcraft_theory_dojo?retryWrites=true&w=majority`

### A3. Connection Management, IP Access Controls & Backups
- **Connection Pooling:** Every service opens **one** persistent Mongoose connection at startup (`src/config/db.js`, `serverSelectionTimeoutMS: 5000`), monitors `mongoose.connection.readyState === 1` via `/api/ready`, and calls `disconnectDB()` on `SIGTERM`.
- **IP Access Controls:** Allowlist specific developer/host IPs (or static NAT/VPC egress IPs for deployed servers). **Never** leave `0.0.0.0/0` permanently open in production simply to make CI tests pass.
- **Backup & Recovery:** Enable Atlas automated snapshots on production tiers (M10+); on M0/M2 university project tiers where automated cloud snapshots are limited, run scheduled `mongodump --uri="..." --archive=backup.gz --gzip` exports to private encrypted storage before schema migrations.
- **Dev / Test / Prod Separation:** Never run automated Jest integration tests against production databases. Use separate logical databases (e.g., `devcraft_theory_dojo_dev`, `devcraft_theory_dojo_test`, `devcraft_theory_dojo`) or a separate Atlas test project/cluster so `dropDatabase()` in test teardown can never wipe live user data.

---

## B. Shared Authentication Service (`devcraft-auth-backend`)

`[Agreed architecture]` `[Not yet implemented as standalone repo; verification contract implemented in Theory Dojo]`

![Asymmetric Authentication and Token Verification](diagrams/06-auth-token-verification.svg)

1. **Responsibilities:** User registration, credential hashing (`bcrypt`/`argon2`), login/logout, role & permission assignment, refresh-token lifecycle, asymmetric JWT signing (`RS256` or `ES256`), and public key distribution via `GET /.well-known/jwks.json`.
2. **Local Token Verification by Domain Services:** Every feature service caches public keys from `JWKS_URI` (or reads pinned `JWT_PUBLIC_KEY`) and validates every incoming `Authorization: Bearer <token>` locally:
   - Restrict allowed algorithms strictly to `['RS256', 'ES256']` (blocks `HS256` key-confusion and `alg: none`).
   - Verify `iss === JWT_ISSUER` (`devcraft-auth`), `aud === JWT_AUDIENCE` (`devcraft-services`), `exp`, `nbf`, and `kid`.
   - Never call Auth synchronously on every API request.
3. **Authentication vs. Authorization:**
   - **Authentication (`verifyToken`):** Proves identity (`req.user = { id, role, permissions }`).
   - **Authorization (`requirePermission` + Ownership):** Enforces whether that identity can perform an action (`course:create`, `lesson:create`) or access a specific learner's record (`record.userId === req.user.id`).
4. **Service-to-Service Communication:** When one backend must call another (e.g., recording cross-module activity), authenticate calls via short-lived scoped JWTs (or forward the caller's verified bearer token with explicit audience/scope checks) over `devcraft_net`—never bypass auth on internal routes just because they sit behind Docker Compose.

---

## C. Inter-Service REST APIs & Contracts

`[Agreed architecture]`

| Contract Element | DevCraft Standard | Audited Gap to Resolve `[Recommended improvement]` |
| :--- | :--- | :--- |
| **Base URLs (Gateway Target)** | `/api/auth/*`, `/api/theory-dojo/*`, `/api/guided/*`, `/api/debug/*`, `/api/blogs/*`, `/api/mentorship/*` | Frontend `mentorshipApi.ts` currently hardcodes `http://localhost:5000/api` (port conflict with Auth). Move to configurable `VITE_*` / relative `/api/mentorship`. |
| **Success Envelope** | `{ "success": true, "data": { ... }, "meta": { ... } }` | Standardize Guided (`raw JSON`) and Mentorship (`{ mentors }`) responses to match Theory Dojo's envelope. |
| **Error Envelope** | `{ "success": false, "error": { "code": "...", "message": "...", "requestId": "..." } }` | Replace ad-hoc `{ error: "..." }` strings in Guided Workspace and Mentorship. |
| **Health & Readiness** | `GET /api/health` (`200`), `GET /api/ready` (`200` or `503`) | Rename Guided Workspace `/health` to `/api/health` and add `/api/ready` to Guided & Mentorship. |
| **Timeouts & Retries** | Set explicit client HTTP timeouts (3–5s) on inter-service calls; retry **only** idempotent `GET` requests with bounded exponential backoff (max 2 retries); never auto-retry non-idempotent `POST` XP awards without an idempotency key. | Enforce as inter-service calls are introduced (Guided `.env.example` has an unused `XP_SERVICE_URL=` placeholder — implement with timeout + idempotency before enabling). |
| **Versioning** | `/api/<resource>` for v1; introduce `/api/v2/<resource>` only for breaking contract changes; document every route in `docs/openapi.yaml`. | Only `devcraft-theory-dojo-backend` currently maintains `docs/openapi.yaml`. |

---

## D. GitHub Organization Governance (`Team-DoD-Devcraft`)

`[Current implementation — Verified against live GitHub API]`

- **Plan & Visibility:** GitHub Free · Public repositories (enables GitHub Rulesets on `main` without exposing secrets; **requires strict secret hygiene and Private Vulnerability Reporting**).
- **Organization Settings:** Base repository permission = **`None`**; Member repository creation = **`Disabled`** (Owners only); Dependabot alerts & Dependency Graph = **`Enabled`**; Org-wide 2FA enforcement = **Held** until `Anushka1official` and `Lokupathirage-Tihara` finish enabling individual 2FA (3 of 5 members currently verified).
  - *Free-plan limitation noted during audit:* Member deletion, visibility-change, and outside-collaborator invite toggles remain restricted to GitHub Enterprise Cloud in the REST API—mitigated by keeping base permission at `None` and limiting repository `Admin` strictly to the two Owners.
- **Organization Owners (2):** `kaushalyawijesiri0-lang` (Primary), `Lokupathirage-Tihara` (Second Owner).
- **Cross-Functional Teams (All 5 members belong to all 3 teams for collaboration, NOT blanket Write access):** `frontend-team`, `backend-team`, `platform-team`.

### Live & Target Least-Privilege Repository Permission Matrix

| Repository | Live Org Status | Team Access | Designated Maintainer (Write / CODEOWNERS) | Active `main` Ruleset |
| :--- | :--- | :--- | :--- | :--- |
| `.github` | Live (`ba50541`) | Org public read | Owners (`Admin`) | Active (`29431097`) |
| `devcraft` (Frontend) | Live (`develop: 28d4a60`, `main: b5f5c01`) | `frontend-team`: **Write** (all 5) | `@Team-DoD-Devcraft/frontend-team` (PR `#14` open) | Active (`25540886`) |
| `devcraft-infrastructure` | Live (`bfb5f3b`) | `platform-team`: **Read** | `@Lokupathirage-Tihara`, `@kaushalyawijesiri0-lang` | Active (`29431096` + `validate-compose`) |
| `devcraft-theory-dojo-backend` | Live (`1e50cfc`) | `backend-team`: **Read** | `@kaushalyawijesiri0-lang` | Active (`29431452` + 3 CI checks) |
| `devcraft-guided-workspace-backend` | Personal repo (`inusha-thathsara`) | Target: `backend-team`: **Read** | `@inusha-thathsara` (Write) | Pending migration |
| `devcraft-mentorship-backend` | Personal repo (`Dinisuru-PWL`) | Target: `backend-team`: **Read** | `@Dinisuru-PWL` (Write) | Pending migration |
| `devcraft-debug-arena-backend` | Planned | Target: `backend-team`: **Read** | `@Anushka1official` (Write) | Pending creation |
| `devcraft-blogs-backend` | Planned | Target: `backend-team`: **Read** | `@Lokupathirage-Tihara` (Admin) | Pending creation |
| `devcraft-auth-backend` | Planned | Target: `backend-team`: **Read** | `@Lokupathirage-Tihara`, `@kaushalyawijesiri0-lang` | Pending creation |

> **Remember:** `CODEOWNERS` selects required reviewers; **repository permissions** control who can push. Never grant `backend-team` or `platform-team` blanket Write access.

![GitHub PR, Ruleset and CI/CD Governance Workflow](diagrams/07-github-pr-ci-workflow.svg)

---

## E. GitHub Actions CI/CD & Security Automation

| Repository | Live Workflow File(s) `[Current implementation]` | Automated Checks Executed | Gaps / Next Improvements `[Recommended improvement]` |
| :--- | :--- | :--- | :--- |
| `devcraft-theory-dojo-backend` | `ci.yml`, `security.yml`, `dependabot.yml` | `verify (20.x)` (lint, format:check, Jest 33 tests), `secret-hygiene`, `dependency-audit` (`npm audit --omit=dev`) | Resolve Dependabot PR `#6` (`mongoose` advisory); add dedicated test-DB integration run & `docker build` check. |
| `devcraft-infrastructure` | `validate-compose.yml` | Verify zero tracked `.env`, regex secret scan (MongoDB URIs, private keys, GitHub tokens), `docker compose -f compose.yaml config` | Expand validation as remaining 6 services are registered in `compose.yaml`. |
| `devcraft` (Frontend) | `frontend-ci.yml` (on `develop` only) | `tsc --noEmit`, `npm run lint`, `npm run build` | Merge `develop` to `main`, add `secret-hygiene` workflow, add Vitest/Jest unit tests, require `frontend-ci` in `main` ruleset. |
| Guided, Mentorship, Auth, Debug, Blogs | None yet | — | Copy reference `ci.yml`, `security.yml`, and `dependabot.yml` from Theory Dojo upon onboarding/migration. |

**CI Secrets Policy:** Never store production Atlas passwords or production JWT private keys in PR-triggered workflows (public PRs from forks or untrusted branches must never access prod secrets). Restrict any future integration-test secret strictly to a dedicated `devcraft_*_test` database user with zero access to production data.

---

## F. Docker Infrastructure Integration

As detailed in **Guide 03 (`DEVCRAFT-STD-03`)**, `devcraft-infrastructure` serves as the single integration point across all repositories:
- **Shared Network:** `devcraft_net` bridges the Nginx frontend gateway and all six backend containers for private DNS discovery (`http://auth-api:5000`).
- **Environment Configuration:** `.env.example` documents every cross-service variable with safe placeholders; developers copy it to untracked `.env` locally.
- **Build Contexts vs. GHCR:** Local dev uses sibling paths (`../devcraft-theory-dojo-backend`); staging/demo deployments pull SHA-tagged images from `ghcr.io/team-dod-devcraft/<service>:<sha>` without cloning source repositories on the host.

---

## G. Jira Project Management & Delivery Workflow

`[Agreed architecture]` Jira tracks sprint scope and connects engineering work to GitHub PRs:

1. **Ticket Hierarchy & Ownership:** Epics map to DevCraft modules (Theory Dojo, Guided Workspace, Debug Arena, Blogs, Mentorship, Auth, Infrastructure). Every Story/Task has **one accountable assignee** matching repository ownership.
2. **Traceability Convention:**
   - Branch name includes the Jira key: `feature/DEV-42-jwks-auth-guard` or `fix/DEV-58-mentorship-port-5005`.
   - PR title and body reference the Jira key (supported by `.github/PULL_REQUEST_TEMPLATE.md`).
3. **Sprint Tracking & Board States:** `To Do` -> `In Progress` (branch active) -> `In Review` (PR open, CI green, awaiting CODEOWNER review) -> `Done` (merged to `main` and meets the **Backend Definition of Done** in Guide 02).

---

## H. Audit of Additional Shared Services (Truthful Discovery)

`[Current implementation]` We inspected `package.json`, `.env.example`, `src/`, and `compose.yaml` across all accessible repositories (`devcraft`, `devcraft-theory-dojo-backend`, `devcraft-infrastructure`, `devcraft-guided-backend`, and `Hybrid-Mentorship-backend`) to verify whether any additional external shared services exist today:

| Service Category | Audit Result in Inspected Code | Notes / Future Governance |
| :--- | :--- | :--- |
| **Email / Transactional Mail** (SendGrid, SES, Nodemailer) | **Not implemented** (zero dependencies or env vars found). | Likely needed later by `devcraft-auth-backend` for password resets/verification; require team ADR before adding credentials. |
| **Object Storage / Media CDN** (S3, Cloudinary, GCS) | **Not implemented** (zero SDKs or API keys found). | *Note:* `devcraft-theory-dojo-backend/src/models/Lesson.js` stores a static media URL string with an enum `provider: ['cloudinary', 's3', 'youtube', 'vimeo', 'cdn']`, with no active upload SDK integration. |
| **Payment Providers** (Stripe, PayPal) | **Not implemented.** | Out of current scope. |
| **Distributed Cache / Queue** (Redis, RabbitMQ, BullMQ) | **Not implemented.** | Rate limiting (`express-rate-limit`) currently uses in-memory stores (sufficient for single-container deployment; add Redis store only if scaling horizontally). |
| **External APM / Centralized Logging** (Sentry, Datadog, Grafana) | **Not implemented.** | Currently relies on container stdout (`requestLogger.js`) + Docker `json-file` logs and `/api/health` + `/api/ready`. |

---

## Official Reference Links

- [MongoDB Atlas Custom Database Roles & Least Privilege](https://www.mongodb.com/docs/atlas/security-add-mongodb-roles/)
- [MongoDB Atlas Network Access & IP Allowlists](https://www.mongodb.com/docs/atlas/security/ip-access-list/)
- [RFC 7517 — JSON Web Key (JWK) & JWKS](https://datatracker.ietf.org/doc/html/rfc7517)
- [GitHub Organization Roles, Teams & Repository Rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets)
- [GitHub Actions Security Hardening Guide](https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions)
- [Atlassian Jira & GitHub Integration Best Practices](https://support.atlassian.com/jira-cloud-administration/docs/integrate-with-github/)
