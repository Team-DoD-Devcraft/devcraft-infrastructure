# DevCraft Platform Architecture

## Repository Boundaries (`Team-DoD-Devcraft`)

| Repository | Implementation Status | Responsibility | Default Port | Database |
| :--- | :--- | :--- | :--- | :--- |
| `devcraft` | Active (Implemented) | Shared React + TypeScript Frontend | `5173` | None (API client only) |
| `devcraft-theory-dojo-backend` | Active (Reference Microservice) | Theory Dojo lessons, puzzles & XP | `5001` | `devcraft_theory_dojo` |
| `devcraft-infrastructure` | Prepared (Ready to Publish) | Central Docker Compose & deployment docs | — | — |
| `devcraft-guided-workspace-backend` | Early / Mapping Pending | Guided Coding Workspace | `5002` | `devcraft_guided_workspace` |
| `devcraft-mentorship-backend` | Early Scaffold / Mapping Pending | Mentorship & AI Agent | `5005` | `devcraft_mentorship` |
| `devcraft-auth-backend` | Planned | Central Auth, JWT RS256 signing & JWKS | `5000` | `devcraft_auth` |
| `devcraft-debug-arena-backend` | Planned | Debug Arena challenges | `5003` | `devcraft_debug_arena` |
| `devcraft-blogs-backend` | Planned | Blogs & Community | `5004` | `devcraft_blogs` |

## Key Principles

1. **Single-Writer Database Isolation:** Each microservice reads and writes ONLY its own MongoDB Atlas database via a scoped DB user (`readWrite` on its assigned database).
2. **Stateless Asymmetric JWT Verification:** Only `devcraft-auth-backend` holds the private signing key; domain services verify access tokens locally via `JWKS_URI` or `JWT_PUBLIC_KEY`.
3. **Health & Readiness Dependencies:** Compose waits for `condition: service_healthy` using `/api/ready` before downstream services or gateways mark the stack ready.
