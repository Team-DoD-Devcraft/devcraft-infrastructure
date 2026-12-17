# DevCraft Shared Authentication & JWKS Integration Contract

## 1. Current State Across Available Backend Services (Verified)

| Service | Current Auth Mechanism | Algorithm(s) | Key Source / Discovery | Claims Verified | Identity Mapping | Authorization / RBAC | Unavailable / Failure Behavior |
|---|---|---|---|---|---|---|---|
| `devcraft-auth-backend` | **UNKNOWN** (not in org) | Target: `RS256` / asymmetric | Target: `/.well-known/jwks.json` | Target: `iss`, `aud`, `sub`, `iat`, `exp` | Canonical `sub` | Emits roles/scopes/permissions | N/A |
| `devcraft-theory-dojo-backend` | Custom Node `crypto` verifier (`src/utils/jwt.js`) | `RS256`, `ES256` allowlist | `JWKS_URI` (5m TTL cache by `kid`) or static `JWT_PUBLIC_KEY` (+ dev-only ephemeral RSA when `ENABLE_DEV_SESSION` in dev) | `iss` (`JWT_ISSUER`), `aud` (`JWT_AUDIENCE`), `exp`, `nbf` | `decoded.sub \|\| decoded.userId \|\| cleanEmail` | `req.user.permissions` (`requirePermission(...)`) | Returns `401` (`Authentication required` / `Invalid or expired`) |
| `devcraft-debug-arena-backend` | `jose` `createRemoteJWKSet` + `jwtVerify` (`src/middleware/identity.ts`) | Config allowlist (`AUTH_ALGORITHMS`, asymmetric-only Set) | `AUTH_JWKS_URL` (HTTPS required, 3s timeout, 30s cooldown, 10m cache) | `iss` (`AUTH_ISSUER`), `aud` (`AUTH_AUDIENCE`), `sub`, `iat`, `exp` (`maxTokenAge: 24h`) | Canonical `sub` only (`principal.subject`) | `roles` + `scopes` claims mapped to `learner`, `curator`, `service` policies | `401` for token/sig/claim errors; **`503 Identity unavailable`** when config/JWKS unreachable |
| `devcraft_community_backend` | Custom Node `crypto` verifier (`src/middleware/authenticate.ts`) | `RS256` hardcoded | Static PEM `AUTH_JWT_PUBLIC_KEY` only (**no `JWKS_URI` / `kid` rotation**) | `iss` (`AUTH_JWT_ISSUER`), `aud` (`AUTH_JWT_AUDIENCE`), `sub`, `exp`, `nbf` | `claims.sub` (`req.authUser.id`) | Authenticated user identity; no granular scope claims yet | **`503`** if public key/iss/aud missing; `401` on token errors |
| `devcraft-guided-backend` | Symmetric `jsonwebtoken` (`src/middleware/auth.ts`) + unauthenticated `POST /api/auth/session` | Default HMAC (`HS256`, using `JWT_SECRET` with dev default fallback!) | Shared secret `JWT_SECRET` | `exp` only (**no `iss` / `aud` checks**) | `email` (`userId: resolvedEmail`) | Authenticated `req.user`; no RBAC roles/scopes | `401` on invalid/missing token |
| `devcraft-mentorship-backend` | **None** (early Express scaffold) | N/A | N/A | N/A | N/A | Open mock routes | N/A |

---

## 2. Target Platform Authentication Contract (v1.0)

Once `devcraft-auth-backend` is onboarded into `Team-DoD-Devcraft` and verified, all backend microservices must converge on the following non-negotiable contract:

### 2.1 Signing & Verification
- **Allowed Algorithms:** Asymmetric only (`RS256` primary; optionally `ES256` via explicit allowlist). Never allow symmetric `HS256`/`HS*` or `none` in token verification (`jwtVerify(..., { algorithms: [...] })`).
- **Key Distribution & Rotation:**
  - Auth service exposes a standard JWKS endpoint over TLS in staging/production (`AUTH_JWKS_URL` / `JWKS_URI`), publishing `kid`, `kty`, `use: "sig"`, `alg`, and public key material.
  - Consuming services verify by `kid`, cache JWKS keys with bounded TTL (5–10 minutes), and trigger an on-demand refresh (rate-limited by cooldown, e.g., 30s) on unknown `kid` to support zero-downtime key rotation.
  - Static `JWT_PUBLIC_KEY` may be retained solely for isolated single-key local testing or emergency offline fallback — never as an excuse to skip JWKS support in production-ready services.

### 2.2 Mandatory Claims & Identity Mapping
Every access token issued by Auth and verified by microservices MUST validate:
1. `iss`: Exact match against expected Auth issuer.
2. `aud`: Must include expected DevCraft service audience (`AUTH_AUDIENCE` / `JWT_AUDIENCE`).
3. `sub`: Non-empty immutable string subject identifier. **Services must key persisted progress, attempts, and ownership by `sub` — never trust mutable `email` equality or request-body user IDs.**
4. `exp` and `iat` (plus `nbf` if present): Reject expired, future-dated (`nbf > now`), or over-aged tokens (`<= 24h`).

### 2.3 Failure Semantics (Fail Closed)
- Missing, malformed, expired, wrong-audience/issuer, or bad-signature tokens -> **`401 Unauthorized`** with `WWW-Authenticate: Bearer`.
- Authenticated user missing required role/scope/permission -> **`403 Forbidden`**.
- Unconfigured auth verifier or unreachable JWKS endpoint -> **`503 Service Unavailable`** (fail closed; **never** fall back to `JWT_SECRET` HMAC verification or anonymous access).

### 2.4 Environment Variable Alignment Plan
Because services currently use both `JWT_*` (`theory-dojo`, `infrastructure/compose.yaml`) and `AUTH_*` (`debug-arena`, `community`) naming:
- Standardize canonical Compose/env injection on explicit service env blocks while supporting a clean deprecation alias period during service migration PRs.
- Remove open development token-issuing routes (`POST /api/auth/session` in `devcraft-guided-backend`) from staging/production environments cleanly and gate local test fixtures strictly to `NODE_ENV=development|test`.

---

## 3. Safe Migration Gates (Prerequisites Before Modifying Live Auth Code)
1. **Locate & audit `devcraft-auth-backend`** (confirm JWKS URL path, issuer string, audience format, `sub` UUID/ID format, and `roles`/`scopes`/`permissions` claim schema).
2. **Guided Workspace (`devcraft-guided-backend`):** Prepare an Auth migration PR replacing `JWT_SECRET` with JWKS/asymmetric verification + database ownership migration strategy for existing `email`-keyed records, backed by integration tests before merging.
3. **Blogs / Community (`devcraft_community_backend`):** Extend `src/middleware/authenticate.ts` to support `AUTH_JWKS_URL` / `kid` rotation alongside `AUTH_JWT_PUBLIC_KEY` cleanly.
4. **Mentorship (`devcraft-mentorship-backend`):** Implement JWKS auth middleware once the scaffold transitions from in-memory mocks to persisted data.
