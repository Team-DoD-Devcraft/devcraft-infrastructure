# DevCraft Platform Architecture

## Repository Boundaries (`Team-DoD-Devcraft`)

| Repository | Responsibility | Default Port | Database |
| :--- | :--- | :--- | :--- |
| `devcraft` | Shared React + TypeScript Frontend | `5173` | None (API client only) |
| `devcraft-auth-backend` | Central Auth, JWT RS256 signing & JWKS | `5000` | `devcraft_auth` |
| `devcraft-theory-dojo-backend` | Theory Dojo lessons, puzzles & XP | `5001` | `devcraft_theory_dojo` |
| `devcraft-guided-workspace-backend` | Guided Coding Workspace | `5002` | `devcraft_guided_workspace` |
| `devcraft-debug-arena-backend` | Debug Arena challenges | `5003` | `devcraft_debug_arena` |
| `devcraft-blogs-backend` | Blogs & Community | `5004` | `devcraft_blogs` |
| `devcraft-mentorship-backend` | Mentorship & AI Agent | `5005` | `devcraft_mentorship` |
| `devcraft-infrastructure` | Central Docker Compose & deployment docs | — | — |

## Key Principles

1. **Single-Writer Database Isolation:** Each microservice reads and writes ONLY its own MongoDB Atlas database via a scoped DB user (`readWrite` on its assigned database).
2. **Stateless Asymmetric JWT Verification:** Only `devcraft-auth-backend` holds the private signing key; domain services verify access tokens locally via `JWKS_URI` or `JWT_PUBLIC_KEY`.
3. **Health & Readiness Dependencies:** Compose waits for `condition: service_healthy` using `/api/ready` before downstream services or gateways mark the stack ready.
