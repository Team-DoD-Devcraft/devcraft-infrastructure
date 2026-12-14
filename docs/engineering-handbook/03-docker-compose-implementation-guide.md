# 03 — DevCraft Docker & Docker Compose Implementation Guide

**Document ID:** `DEVCRAFT-STD-03`  
**Scope:** Containerization, multi-service orchestration, networking, CI builds, and operations for all 7 DevCraft application containers  
**Audited Baseline:** `devcraft-infrastructure/compose.yaml`, `devcraft-theory-dojo-backend/Dockerfile`, `devcraft` (`develop:Dockerfile`, `develop:nginx.conf`, `develop:.dockerignore`) `[Current implementation]`

> **Documentation-Only Audit Notice:** Per project governance, existing `Dockerfile` files and `compose.yaml` were **not modified** during this audit. All gaps discovered below are documented explicitly as `[Recommended improvement]` so Team DoD can review and implement them in targeted PRs.

---

## Target Architecture Overview (7 Application Containers + External Atlas)

`[Agreed architecture]` The complete DevCraft stack consists of **seven application containers** orchestrated by **one central `compose.yaml`** in `Team-DoD-Devcraft/devcraft-infrastructure`, connecting over TLS to **MongoDB Atlas** (external managed cloud database):

- **1 Frontend / Gateway container:** `devcraft` (React + TypeScript static build served by Nginx)
- **1 Shared Authentication container:** `devcraft-auth-backend`
- **5 Feature Microservice containers:** `devcraft-theory-dojo-backend`, `devcraft-guided-workspace-backend`, `devcraft-debug-arena-backend`, `devcraft-blogs-backend`, `devcraft-mentorship-backend`

**No wrapper Dockerfile:** Never create a separate "orchestrator Dockerfile" to connect containers. Each application repository builds its own container image via its own `Dockerfile`, and `devcraft-infrastructure/compose.yaml` manages multi-container startup, networking, environment injection, and health dependencies.

![Docker Compose Container Architecture](diagrams/04-docker-compose-container-architecture.svg)

---

## Service-to-Port & Container Inventory (Audited vs. Target)

| # | Service / Compose Name | Repository | Audited Current Port | Target Internal Port | Container Status | Current Gap / Audit Note |
| :-: | :--- | :--- | :---: | :---: | :--- | :--- |
| 1 | `frontend` | `devcraft` | `5173` (Vite dev) / `80` (Nginx) | `8080` (non-root) -> Host `80` | `[Current implementation]` on `develop` | `Dockerfile` & `nginx.conf` not yet merged to `main`; runs as root; no `/api/*` reverse proxy; `.dockerignore` missing `.env*`. |
| 2 | `auth-api` | `devcraft-auth-backend` | — | `5000` (internal) | `[Not yet implemented]` | Repo not yet created. |
| 3 | `theory-dojo-api` | `devcraft-theory-dojo-backend` | `5001` (`5001:5001` in `compose.yaml`) | `5001` (internal) | `[Current implementation]` **Active in `compose.yaml`** | Reference non-root multi-stage `Dockerfile` with `/api/health` and Compose `/api/ready` check. |
| 4 | `guided-workspace-api` | `devcraft-guided-workspace-backend` (cur. `devcraft-guided-backend`) | `5002` | `5002` (internal) | `[Current implementation]` (no Docker yet) | Needs `Dockerfile`, `.dockerignore`, `/api/ready`, and org migration. |
| 5 | `debug-arena-api` | `devcraft-debug-arena-backend` | — | `5003` (internal) | `[Not yet implemented]` | Repo not yet created. |
| 6 | `blogs-api` | `devcraft-blogs-backend` | — | `5004` (internal) | `[Not yet implemented]` | Repo not yet created. |
| 7 | `mentorship-api` | `devcraft-mentorship-backend` (cur. `Hybrid-Mentorship-backend`) | **`5000` (COLLISION!)** | `5005` (internal) | `[Current implementation]` (no Docker yet) | **Critical Port Conflict:** Defaults to `5000` (collides with `auth-api`). Must change to `5005` and update `mentorshipApi.ts`. |

---

## A–C. Core Docker Concepts & File Responsibilities

### A. Why DevCraft Uses Docker
Running seven Node/React services across five student laptops (Windows, macOS, Linux) with different Node.js versions, global npm caches, and Nginx installs causes constant environment drift. Docker packages the exact runtime (`node:20-alpine` or Nginx), lockfile-pinned dependencies, and start command into a reproducible unit so every developer and CI runner executes identical binaries.

### B. Docker Image vs. Container
- **Docker Image:** Immutable, layered read-only blueprint built from a `Dockerfile` (e.g., `devcraft-theory-dojo-backend:local` or `ghcr.io/team-dod-devcraft/theory-dojo:sha-1e50cfc`). Contains OS layer, Node runtime, `node_modules`, and compiled/source code—**never** `.env` secrets.
- **Docker Container:** A live, isolated runtime instance of an image with its own process namespace, virtual network IP on `devcraft_net`, runtime environment variables injected by Compose, and writable ephemeral filesystem.

### C. `Dockerfile` vs. `compose.yaml`
- **`Dockerfile` (lives inside each service repo):** Defines *how to build a single service image* (base image, `npm ci`, non-root user, `HEALTHCHECK`, `CMD`).
- **`compose.yaml` (lives exclusively in `devcraft-infrastructure`):** Defines *how all seven containers run together* (build contexts or registry images, shared bridge network, `depends_on: condition: service_healthy`, runtime env injection, port exposure, restart policies, and log rotation).

---

## D. Responsibilities of Each Dockerfile (Responsibility Table)

| Repository | Build Stage(s) | Runtime Base Image | Runtime User | Served Artifact | Healthcheck Endpoint | Audit Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `devcraft` | Stage 1: `node:20-alpine` (`npm ci && npm run build`) | Cur: `nginx:alpine` -> Rec: `nginxinc/nginx-unprivileged:1.27-alpine` | Cur: `root` -> Rec: `nginx` (UID 101) | Static `dist/` + Nginx reverse proxy | Rec: `wget -qO- http://127.0.0.1:8080/healthz` | `[Recommended improvement]` |
| `devcraft-theory-dojo-backend` | Stage 1: `node:20-alpine` (`npm ci --omit=dev`) | `node:20-alpine` | `USER node` (non-root) | `src/` + prod `node_modules` | `GET /api/health` (image) / `/api/ready` (Compose) | `[Current implementation]` **Reference** |
| `devcraft-guided-workspace-backend` | Stage 1: `node:20-alpine` (`npm ci && npm run build` + `npm prune --omit=dev`) | `node:20-alpine` | `USER node` | Compiled `dist/` + prod `node_modules` | `GET /api/health` / `/api/ready` | `[Recommended improvement]` (Missing) |
| `devcraft-mentorship-backend` | Stage 1: `node:20-alpine` (`npm ci && npm run build`) | `node:20-alpine` | `USER node` | Compiled `dist/` + prod `node_modules` | `GET /api/health` / `/api/ready` | `[Recommended improvement]` (Missing) |
| `devcraft-auth-backend`, `debug-arena`, `blogs` | Multi-stage `node:20-alpine` | `node:20-alpine` | `USER node` | `src/` or compiled `dist/` | `GET /api/health` / `/api/ready` | `[Not yet implemented]` |

---

## E–I. Image Build Quality, Security & Optimization

### E. Multi-Stage Builds
Separating dependency/compilation stages (`AS deps` or `AS builder`) from the minimal final runtime stage (`AS runtime`) strips TypeScript compilers, ESLint, Jest, Vite, and build caches from the final image. In `devcraft-theory-dojo-backend/Dockerfile` `[Current implementation]`, Stage 1 runs `npm ci --omit=dev` and Stage 2 copies only `/app/node_modules`, `package*.json`, and `src/`.

### F. Reproducible Lockfile Installs
Always copy `package.json` and `package-lock.json` **before** copying `src/`, and run `npm ci --omit=dev` (never `npm install`). `npm ci` fails immediately if the lockfile is out of sync, guaranteeing identical transitive dependency trees across laptops and CI.

### G. Image-Size Optimization
- Pin Alpine LTS bases (`node:20-alpine`, `nginxinc/nginx-unprivileged:1.27-alpine`) rather than full Debian `node:20` (~140 MB vs. ~1.1 GB).
- Exclude `devDependencies`, `tests/`, `docs/`, and `.git/` from the final stage.
- `[Recommended improvement]` For production deployments, pin major+minor tags or digests (e.g., `node:20.19-alpine`) so upstream patch surprises cannot break builds unexpectedly.

### H. Non-Root Container Execution
Running as `root` inside a container dramatically increases host/container-escape impact if an Express or Nginx vulnerability is exploited.
- **Backend standard `[Current implementation in Theory Dojo]`:** `RUN chown -R node:node /app` followed by `USER node`.
- **Frontend gap `[Recommended improvement]`:** `devcraft`'s `develop:Dockerfile` currently uses `nginx:alpine` as `root` listening on privileged port `80`. Switch to `nginxinc/nginx-unprivileged:1.27-alpine` listening on port `8080` (mapped to host `80:8080`).

### I. `.dockerignore` Hygiene
Without `.dockerignore`, Docker sends `node_modules/`, `.git/`, and local `.env` files into the build daemon context—slowing builds and risking accidental `COPY . .` secret leaks into image layers.
- **Reference `[Current implementation]`:** `devcraft-theory-dojo-backend/.dockerignore` correctly excludes `.env`, `.env.*`, `!.env.example`, `.git`, `node_modules`, `tests`, `coverage`, `.github`, and `docs`.
- **Audit Gap `[Recommended improvement]`:** `devcraft`'s `develop:.dockerignore` only lists `node_modules`, `dist`, `.git`, `.gitignore`, `npm-debug.log` — it **must add** `.env`, `.env.*`, `!.env.example`, `.github`, `coverage`, and `*.md`.

---

## J–K. Health Checks & Restart Policies

### J. Health Checks (Liveness vs. Readiness)
- **Container `HEALTHCHECK` (Dockerfile):** Probes liveness (`GET /api/health`) when run standalone without Compose overrides.
- **Compose `healthcheck` (`compose.yaml`):** Probes **readiness** (`GET /api/ready`, which checks `mongoose.connection.readyState === 1`), verified in `devcraft-infrastructure/compose.yaml` `[Current implementation]`:
```yaml
healthcheck:
  test:
    ['CMD', 'node', '-e', "fetch('http://127.0.0.1:5001/api/ready').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]
  interval: 15s
  timeout: 5s
  retries: 5
  start_period: 15s
```
Using Node 20's built-in `fetch()` avoids installing `curl` or `wget` inside minimal Alpine images. Dependent containers wait via `depends_on: { auth-api: { condition: service_healthy } }`.

### K. Restart Policies
Use `restart: unless-stopped` `[Current implementation in compose.yaml]`. If a microservice crashes unexpectedly or the Docker host reboots, Docker restarts it automatically, while respecting manual `docker compose stop` commands during maintenance.

---

## L–O. Networking, Service Discovery & Browser-vs-Docker DNS (CRITICAL)

### L. Container Networking & M. Service Discovery
Define an explicit user-defined bridge network (`networks: { devcraft_net: { driver: bridge } }`) `[Recommended improvement for compose.yaml as services are added]`. Docker's embedded DNS server resolves every service name inside `devcraft_net` automatically—so `theory-dojo-api` reaches `auth-api` at `http://auth-api:5000/.well-known/jwks.json` without hardcoded IP addresses.

### N. Frontend-to-Backend Communication — Solving the Browser DNS Trap (Architecture Decision #6)
**Critical Engineering Fact:** React runs inside the **user's web browser**, NOT inside the Docker container. Even though the `frontend` Nginx container sits inside `devcraft_net`, JavaScript running in Chrome on the user's laptop **cannot resolve internal Docker DNS names** like `http://theory-dojo-api:5001/api`!

Furthermore, Vite inlines `VITE_*` variables into the static JS bundle at **build time**, not container startup time.

| Mode | How Browser Reaches Backend APIs | Pros & Trade-offs |
| :--- | :--- | :--- |
| **Local Vite Dev (Current)** | Browser calls `http://localhost:5001/api`, `:5002/api`, etc. via host-mapped ports (`ports: ['5001:5001']`). | Fast hot-reload, simple debugging. Requires CORS allowlist and exposes 6 backend ports on localhost. |
| **Containerized / Staging / Prod (Recommended)** `[Recommended improvement]` | Browser calls **same-origin relative paths** (`/api/auth/*`, `/api/theory-dojo/*`, `/api/guided/*`, `/api/debug/*`, `/api/blogs/*`, `/api/mentorship/*`) hitting the **single `frontend` Nginx container** on `:80`/`:443`. Nginx proxies each path internally over `devcraft_net` to `http://theory-dojo-api:5001/api/`, etc. | **Zero CORS friction**, **zero exposed backend ports**, single TLS entry point, and works identically across localhost, staging, and production without rebuilding Vite bundles per hostname. |

Example recommended Nginx reverse-proxy snippet (for future PR in `devcraft/nginx.conf`, **not applied yet**):
```nginx
location /api/theory-dojo/ {
    proxy_pass http://theory-dojo-api:5001/api/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

### O. Internal Backend-to-Backend Communication & Port Exposure (Architecture Decision #7)
- **Never publish internal microservice ports on production hosts.** Use `expose: ["5001"]` (internal network visibility only) instead of `ports: ["5001:5001"]` in production Compose overrides, reserving host port publishing strictly for `compose.dev.yaml` local debugging (and bound to `127.0.0.1:5001:5001`, not `0.0.0.0`).
- Internal backend calls (such as `theory-dojo-api` fetching JWKS from `auth-api`) always travel over `devcraft_net` using internal Compose DNS (`http://auth-api:5000/.well-known/jwks.json`).

---

## P–S. Environment, Secrets, MongoDB Atlas, Volumes & Logging

### P. Environment Configuration & Q. Secrets Management (Architecture Decisions #1, #2, #3)
1. **MongoDB Atlas Stays External (Decision #1):** DevCraft uses managed MongoDB Atlas (`mongodb+srv://...` over TLS 1.2+). **Do NOT add a production MongoDB container** to `compose.yaml`—running self-hosted MongoDB in Compose shifts backups, replica sets, disk persistence, and patching onto the team. An ephemeral `mongo:7` container is justified **only** inside a separate `compose.test.yaml` or `--profile local-db` for offline automated integration testing.
2. **Runtime Injection Only (Decision #2):** Every container receives its own environment variables at runtime via untracked `.env` (`--env-file .env`) or host secret manager. Never bake `MONGO_URI` or `JWT_PRIVATE_KEY` into `Dockerfile` `ENV`/`ARG` or commit `.env`.
3. **Database Isolation Model (Decision #3):** Each service container receives **only** its own scoped Atlas URI (for example, `theory-dojo-api` receives `THEORY_DOJO_MONGO_URI` pointing to `devcraft_theory_dojo` as `theory_dojo_user`; it never sees `AUTH_MONGO_URI` or `MENTORSHIP_MONGO_URI`).

### R. Persistent Volumes
All six DevCraft backend APIs and the Nginx frontend are **stateless**—application state lives in MongoDB Atlas. Therefore, production application containers require **zero persistent Docker data volumes**, making container replacement and rollback instantaneous. Named volumes are needed only if an optional local test `mongo` profile is used (`mongo_test_data`).

### S. Docker Logging
Configure explicit log rotation in `compose.yaml` `[Recommended improvement]` so long-running containers never fill the host disk:
```yaml
logging:
  driver: json-file
  options:
    max-size: "10m"
    max-file: "3"
```

---

## T–X. Multi-Repo Build Contexts, Registry Deployment, Dev vs. Prod & CI

### T. Development vs. Production Configuration Strategies (Architecture Decisions #4 & #5)

| Aspect | Local Development (`compose.yaml` + `compose.dev.yaml`) | Staging / Production (`compose.yaml` + `compose.prod.yaml`) |
| :--- | :--- | :--- |
| **Image Source (Decisions #4 & #5)** | Local sibling build contexts (`../devcraft-theory-dojo-backend`) controlled via `*_BUILD_CONTEXT` env vars `[Current implementation]`. | Pre-built immutable images pulled from **GitHub Container Registry (GHCR)**: `ghcr.io/team-dod-devcraft/<service>:<git-sha>` `[Recommended improvement]`. Host needs **zero source repo clones**. |
| **Ports** | Bound to loopback (`127.0.0.1:5001:5001`) for direct Postman/browser testing. | Only `frontend` Nginx exposes `80`/`443`; all 6 backend ports are internal (`expose` only). |
| **Environment** | `NODE_ENV=development` (or `production` for prod-like testing), dev Atlas DBs (`devcraft_*_dev`). | `NODE_ENV=production`, prod Atlas DBs (`devcraft_*`), `JWKS_URI` mandatory, dev auth session routes disabled. |

### U. Build Optimization & Caching & V. Image Versioning
- Enable Docker BuildKit (`DOCKER_BUILDKIT=1`, default in Docker Compose v2) and order Dockerfile layers from least-frequently changed (`package*.json` + `npm ci`) to most-frequently changed (`COPY src ./src`).
- **Image Tagging Strategy `[Recommended improvement]`:** Never deploy `:latest` in production. Tag every merged `main` build with both the immutable Git commit SHA (`ghcr.io/team-dod-devcraft/theory-dojo:sha-1e50cfc`) and semantic release tags (`v1.0.0`) so rollbacks are deterministic.

### W. GitHub Actions Docker CI
- **Current `[Current implementation]`:** `devcraft-infrastructure/.github/workflows/validate-compose.yml` checks zero tracked `.env` files, scans all tracked files for MongoDB/private-key/GitHub-token patterns, and runs `docker compose -f compose.yaml config > /dev/null`.
- **Recommended `[Recommended improvement]`:** Add a `docker-build` job in each service's `ci.yml` (`docker build --pull .` on PRs; push signed SHA-tagged images to `ghcr.io/team-dod-devcraft/<repo>` on merge to `main` using `docker/build-push-action` with GitHub Actions cache `type=gha`).

### X. Deployment, Rollback & Production Limits of Docker Compose (Architecture Decision #8)
- **Deploying an Update:** Update the target image tag in `.env` (e.g., `THEORY_DOJO_IMAGE=ghcr.io/team-dod-devcraft/theory-dojo:sha-abc1234`), pull (`docker compose pull theory-dojo-api`), and recreate (`docker compose up -d --no-deps theory-dojo-api`).
- **Fast Rollback:** Point `THEORY_DOJO_IMAGE` back to the previous verified SHA tag and re-run `docker compose up -d --no-deps theory-dojo-api`. Verify `GET /api/ready` returns `200`.
- **Important Production Limitation (Decision #8):** **Docker Compose is NOT a high-availability (HA) orchestration platform.** It runs on a **single host VM**—if that VM loses power, disk, or network, all seven containers go offline simultaneously; it lacks multi-node scheduling, automated canary rollouts, and horizontal autoscaling. For Team DoD's university project, local development, and single-VM demos, Compose is ideal. When true high availability and zero-downtime autoscaling are required, migrate the exact same container images to managed PaaS (Render, Railway, Google Cloud Run, Azure Container Apps) or Kubernetes without changing a single `Dockerfile`.

---

## Verified Commands Reference (Matching `devcraft-infrastructure`)

All commands below match the actual filenames in `Team-DoD-Devcraft/devcraft-infrastructure` (`compose.yaml`, `.env.example`, `scripts/start.sh`, `scripts/stop.sh`):

```bash
# 1. First-time setup (never commit .env!)
cp .env.example .env

# 2. Validate Compose YAML syntax & variable interpolation without starting containers
docker compose -f compose.yaml --env-file .env config

# 3. Validate in CI without a local .env file (exact command used by validate-compose.yml)
THEORY_DOJO_MONGO_URI=mongodb://localhost:27017/devcraft_theory_dojo \
  docker compose -f compose.yaml config > /dev/null

# 4. Build images and start the stack in detached mode (or run: sh scripts/start.sh)
docker compose -f compose.yaml --env-file .env up --build -d

# 5. Check container status & healthcheck state (healthy / starting / unhealthy)
docker compose -f compose.yaml ps

# 6. Rebuild & restart a single service after code changes
docker compose -f compose.yaml --env-file .env up --build -d --no-deps theory-dojo-api

# 7. Inspect live logs (last 100 lines, follow)
docker compose -f compose.yaml logs -f --tail=100 theory-dojo-api

# 8. Inspect healthcheck failure details
docker inspect --format='{{json .State.Health}}' devcraft-theory-dojo-api

# 9. Stop & remove containers cleanly (or run: sh scripts/stop.sh)
docker compose -f compose.yaml down
```

---

## Y. Common Docker Mistakes & Troubleshooting Table

| Symptom / Mistake | Root Cause | Solution |
| :--- | :--- | :--- |
| Browser fails with `ERR_NAME_NOT_RESOLVED` on `http://theory-dojo-api:5001` | Browser cannot resolve Docker's internal bridge DNS. | Route browser calls through Nginx `/api/<service>/*` reverse proxy (prod) or `http://localhost:<port>` (dev). |
| `Bind for 0.0.0.0:5000 failed: port is already allocated` | `Hybrid-Mentorship-backend` defaults to `5000`, colliding with `auth-api`. | Move Mentorship to port `5005` and avoid publishing unnecessary host ports. |
| Container stuck in `unhealthy` (`GET /api/ready` returns `503`) | Invalid `MONGO_URI`, missing Atlas IP allowlist, or wrong DB user privileges. | Check `docker compose logs theory-dojo-api`; verify Atlas Network Access and scoped DB user credentials in `.env`. |
| `docker compose up` fails with `Set THEORY_DOJO_MONGO_URI` | `.env` not created or `--env-file .env` omitted. | Copy `.env.example` to `.env`, populate safe credentials, and run `sh scripts/start.sh`. |
| Build fails with `unable to prepare context: path "../devcraft-..." not found` | Sibling repo not cloned beside `devcraft-infrastructure`. | Clone sibling repo beside `devcraft-infrastructure` OR set `*_BUILD_CONTEXT` / pull from GHCR image. |
| Secrets accidentally copied into image layer | Missing `.env*` entries in `.dockerignore` (currently affects `devcraft`). | Add `.env`, `.env.*`, `!.env.example` to `.dockerignore` and rotate any leaked credential immediately. |
| Container exits immediately with code `1` | `validateEnv()` rejected missing production variable (`CLIENT_URL`, `JWKS_URI`, `MONGO_URI`). | Read `[Startup Fatal]` message in `docker compose logs <service>` and supply required variable in `.env`. |

---

## Official Reference Links

- [Docker Multi-Stage Builds Documentation](https://docs.docker.com/build/building/multi-stage/)
- [Docker Compose Specification & Networking](https://docs.docker.com/compose/how-tos/networking/)
- [Docker Compose Startup Order & Healthchecks](https://docs.docker.com/compose/how-tos/startup-order/)
- [Docker Best Practices for Writing Dockerfiles](https://docs.docker.com/build/building/best-practices/)
- [GitHub Container Registry (GHCR) Documentation](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)
- [Nginx Official Unprivileged Docker Image](https://hub.docker.com/r/nginxinc/nginx-unprivileged)
