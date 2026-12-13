# DevCraft Local & Stack Deployment Guide

## Prerequisites

- Docker Desktop / Docker Engine with `docker compose` v2
- Sibling repository clones (or overridden `*_BUILD_CONTEXT` / `*_IMAGE` environment variables)
- Valid MongoDB Atlas scoped connection strings in `.env`

## Local Stack Steps

1. Copy `.env.example` to `.env` inside `devcraft-infrastructure/` and fill in your local service credentials.
2. Validate the Compose configuration without starting containers:
   ```bash
   docker compose -f compose.yaml config
   ```
3. Build and start the stack:
   ```bash
   sh scripts/start.sh
   ```
4. Check container health and stop cleanly when done:
   ```bash
   docker compose -f compose.yaml ps
   sh scripts/stop.sh
   ```
