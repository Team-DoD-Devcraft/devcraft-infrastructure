# Infrastructure Troubleshooting

## Container Fails Health Check (`/api/ready` returns `503`)
- Verify the service's MongoDB URI is populated in `.env` and Atlas Network Access allows the host IP.
- Inspect service logs: `docker compose -f compose.yaml logs theory-dojo-api`

## Sibling Repository Not Found During `docker compose build`
- Either clone sibling repositories into the same parent folder (`../devcraft-theory-dojo-backend`), or set `THEORY_DOJO_BUILD_CONTEXT` / `THEORY_DOJO_IMAGE` in `.env`.

## Port Already in Use (`5001`)
- Stop any standalone `npm run dev` Express process running on port `5001` before running `sh scripts/start.sh`.
