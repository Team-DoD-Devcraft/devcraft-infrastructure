# DevCraft Infrastructure

Central Docker Compose orchestration and deployment documentation for all **Team DoD DevCraft** microservices.

> Application source code lives inside each service repository (`devcraft`, `devcraft-auth-backend`, `devcraft-theory-dojo-backend`, etc.). This repository coordinates builds, health checks, and service startup dependencies without duplicating application code.

---

## Structure

- [compose.yaml](compose.yaml) — Central service definitions with `/api/ready` health checks
- [.env.example](.env.example) — Safe placeholder template for stack configuration
- [scripts/start.sh](scripts/start.sh) / [scripts/stop.sh](scripts/stop.sh) — Convenience startup & shutdown helpers
- [docs/architecture.md](docs/architecture.md) — Service map, ports, isolated DBs & JWT verification contract
- [docs/deployment.md](docs/deployment.md) — Docker Compose validation and deployment steps

---

## Quick Start

```bash
cp .env.example .env
docker compose -f compose.yaml --env-file .env up --build -d
```

As additional microservices (`devcraft-auth-backend`, `devcraft-guided-workspace-backend`, `devcraft-debug-arena-backend`, `devcraft-blogs-backend`, `devcraft-mentorship-backend`, and `devcraft`) are finalized, register them in `compose.yaml` with `condition: service_healthy` dependencies.
