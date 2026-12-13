# Contributing to DevCraft Infrastructure

This repository manages Docker Compose orchestration, deployment scripts, and infrastructure architecture docs for **Team DoD DevCraft**. Application source code stays in each microservice repository.

## Branching & Commits

- Never commit directly to `main`. Use `feature/<jira-id>-<slug>`, `fix/<jira-id>-<slug>`, `docs/<slug>`, or `chore/<slug>`.
- Use Conventional Commits (`feat(infra):`, `fix(infra):`, `docs(infra):`, `chore(infra):`).

## Required Local Checks Before Opening a PR

1. Validate Compose configuration cleanly:
   ```bash
   THEORY_DOJO_MONGO_URI=mongodb://placeholder:placeholder@localhost:27017/devcraft_theory_dojo \
     docker compose -f compose.yaml config
   ```
2. Confirm `.env` and real MongoDB/JWT secrets are **not** staged or committed (`git ls-files .env` must be empty).
3. Request review from `@Team-DoD-Devcraft/platform-team` (once active).
