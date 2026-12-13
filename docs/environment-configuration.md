# Environment Configuration Guide

Copy `.env.example` to `.env` inside `devcraft-infrastructure/`. Never commit `.env`.

| Variable | Required | Purpose |
| :--- | :--- | :--- |
| `NODE_ENV` | Yes | Set `production` or `development` |
| `CLIENT_URL` | Yes | Approved frontend origin for CORS |
| `JWT_ISSUER` | Yes | Expected issuer claim (`devcraft-auth`) |
| `JWT_AUDIENCE` | Yes | Expected audience claim (`devcraft-services`) |
| `JWKS_URI` | Prod (or `JWT_PUBLIC_KEY`) | Auth service public JWKS URL (e.g. `http://auth-api:5000/.well-known/jwks.json`) |
| `THEORY_DOJO_MONGO_URI` | Yes | Scoped MongoDB URI for `devcraft_theory_dojo` |
| `THEORY_DOJO_IMAGE` | No | Pre-built container image tag (overrides local tag) |
| `THEORY_DOJO_BUILD_CONTEXT` | No | Local path to backend repo (default `../devcraft-theory-dojo-backend`) |
