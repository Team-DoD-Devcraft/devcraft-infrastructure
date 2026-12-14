# 01 — DevCraft Backend Golden Template Documentation

**Document ID:** `DEVCRAFT-STD-01`  
**Scope:** All six DevCraft backend microservices (`devcraft-auth-backend`, `devcraft-theory-dojo-backend`, `devcraft-guided-workspace-backend`, `devcraft-debug-arena-backend`, `devcraft-blogs-backend`, `devcraft-mentorship-backend`)  
**Baseline Reference:** `Team-DoD-Devcraft/devcraft-theory-dojo-backend` (`1e50cfc`) `[Current implementation]`

---

## A. Architecture Overview

`[Agreed architecture]` DevCraft uses a **layered REST microservice architecture** built on **Node.js 20 LTS**, **Express**, and **Mongoose (MongoDB Atlas)**. Each of the six backend services runs in its own Git repository, owns a single isolated MongoDB Atlas database, verifies access tokens locally via asymmetric cryptography, and exposes predictable health/readiness probes.

Rather than forcing every service to clone empty directories just to look identical, the **DevCraft Golden Template** distinguishes between:

1. **Mandatory core layers** that every microservice must maintain for predictability, testability, and security.
2. **Optional (opt-in) layers** that a service adds only when its domain complexity warrants them (for example, `services/` for grading or code-execution logic, `repositories/` for multi-collection aggregations, or `seeds/` for reference curricula).

> `[Requires team decision]` **Runtime Language & Module System:** Our audit found three dialects across existing backends: CommonJS JavaScript (`devcraft-theory-dojo-backend`), TypeScript compiled to CommonJS (`devcraft-guided-backend`), and ESM TypeScript (`Hybrid-Mentorship-backend`). The folder layout and layer contracts below work identically in JavaScript (`.js`) or TypeScript (`.ts`), but Team DoD should decide whether new services (`auth`, `debug-arena`, `blogs`) standardize on **TypeScript (strict mode, ESM or CJS)** or **CommonJS JavaScript** so shared tooling and onboarding stay uniform.

![Golden Template Folder Responsibilities](diagrams/03-golden-template-folder-responsibilities.svg)

---

## B. Standard Folder Tree & Purpose of Every Folder

`[Agreed architecture]` Every DevCraft backend microservice should adopt the following directory tree, adding optional directories only when they hold real code:

```text
devcraft-<service>-backend/
├── .github/                              # [Mandatory] CI, security workflow, CODEOWNERS, dependabot.yml
│   ├── CODEOWNERS                        #   Designated service maintainer(s)
│   ├── dependabot.yml                    #   Automated npm & Actions dependency updates
│   └── workflows/
│       ├── ci.yml                        #   Lint, format check, unit & integration tests
│       └── security.yml                  #   Secret hygiene & npm audit gate
├── docs/                                 # [Recommended] OpenAPI 3.0 contract
│   └── openapi.yaml
├── src/                                  # [Mandatory] Application source root
│   ├── config/                           # [Mandatory] Environment validation & DB connection
│   │   ├── env.js                        #   Fail-fast startup config parser
│   │   └── db.js                         #   Mongoose connect/disconnect lifecycle
│   ├── routes/                           # [Mandatory] Express router definitions ONLY
│   ├── middleware/                       # [Mandatory] Auth, validation, rate limits, logging, errors
│   │   ├── auth.js                       #   Asymmetric JWT verification & requirePermission()
│   │   ├── validate.js                   #   Zod schema runner (body, params, query)
│   │   ├── rateLimiters.js               #   Global & sensitive-route rate limits
│   │   ├── requestLogger.js              #   X-Request-Id correlation + structured HTTP logs
│   │   └── errorHandler.js               #   Centralized error-to-HTTP translator
│   ├── controllers/                      # [Mandatory] HTTP request/response adapters
│   ├── services/                         # [Optional*] Domain business logic (Express-free)
│   ├── repositories/                     # [Optional]  Complex DB query/aggregation encapsulation
│   ├── models/                           # [Mandatory] Mongoose schemas, validators & indexes
│   ├── validators/                       # [Optional*] Reusable Zod schemas per resource
│   ├── utils/                            # [Optional]  Pure technical helpers (jwt.js, dtos.js)
│   ├── seeds/                            # [Optional]  Idempotent dev/demo data seed scripts
│   ├── app.js                            # [Mandatory] Express app factory (exported for Supertest)
│   └── index.js                          # [Mandatory] Process entry point & graceful shutdown
├── tests/                                # [Mandatory] Automated test suites
│   ├── unit/                             #   Pure business rules, DTOs, validators, JWT utils
│   └── integration/                      #   Supertest HTTP routes, authZ, DB interactions
├── .dockerignore                         # [Mandatory] Excludes .env, tests, .git, node_modules
├── .env.example                          # [Mandatory] Safe placeholder template (zero real secrets)
├── .gitignore                            # [Mandatory] Ignores .env, node_modules, coverage, dist
├── .prettierrc                           # [Mandatory] Shared formatting config
├── Dockerfile                            # [Mandatory] Multi-stage non-root runtime image
├── eslint.config.mjs                     # [Mandatory] Flat ESLint config
├── package.json                          # [Mandatory] Standard npm scripts & pinned semver
├── package-lock.json                     # [Mandatory] Committed lockfile for npm ci
├── CONTRIBUTING.md                       # [Mandatory] Branching, commits & PR checks
├── README.md                             # [Mandatory] Service overview, ports, env vars & setup
└── SECURITY.md                           # [Mandatory] Private vulnerability reporting policy
```

*\*Note: `src/services/` and `src/validators/` are marked Optional for trivial scaffolding, but become effectively mandatory as soon as a service performs grading, state transitions, multi-document writes, or non-trivial input validation.*

### Folder Mandate Classification Table

| Folder | Status | Purpose | When to Omit |
| :--- | :--- | :--- | :--- |
| `src/config/` | **Mandatory** | Centralizes environment parsing (`env.js`) and database lifecycle (`db.js`). | Never omit. |
| `src/routes/` | **Mandatory** | Declares URL paths, HTTP verbs, and attaches middleware + controller handlers. | Never omit. |
| `src/middleware/` | **Mandatory** | Cross-cutting request guards: auth, permissions, Zod validation, rate limits, logging, error handling. | Never omit. |
| `src/controllers/` | **Mandatory** | Translates HTTP inputs (`req.params`, `req.body`, `req.user`) into service/model calls and returns DTOs. | Never omit. |
| `src/models/` | **Mandatory** | Mongoose schemas, constraints, unique indexes, and optimistic concurrency settings. | Only if a service has zero database persistence (none of the 6 DevCraft services qualify). |
| `tests/` | **Mandatory** | Houses Jest `unit/` and `integration/` suites; at least one active suite must run in CI. | Never omit. |
| `src/services/` | **Optional (Opt-in)** | Domain business logic independent of Express `req`/`res` (e.g., server-side grading, XP awards, AST code checks). | Omit only in pure single-collection CRUD services with no business rules. |
| `src/repositories/` | **Optional (Opt-in)** | Isolates complex Mongoose aggregation pipelines, multi-model transactions, or swappable storage engines. | Omit for standard CRUD services where Mongoose models already act as repositories. |
| `src/validators/` | **Optional (Opt-in)** | Stores reusable Zod schemas separated from route files for readability and unit testing. | Omit only if a service has fewer than 3 endpoints with simple payloads. |
| `src/utils/` | **Optional (Opt-in)** | Pure, domain-agnostic helpers (`jwt.js`, `dtos.js`, pagination parsers). Never hide domain rules here. | Omit if no shared pure helpers exist. |
| `src/seeds/` | **Optional (Opt-in)** | Idempotent seed scripts for local development and demo curricula. | Omit for services without starter datasets (e.g., Blogs). |
| `docs/` | **Recommended** | OpenAPI 3.0 specification (`openapi.yaml`) for frontend and inter-service integration. | Omit only during initial prototype spikes before PR merge. |

---

## C. Responsibilities of Every Major File

### 1. Separating `src/app.js` and `src/index.js` `[Current implementation in Theory Dojo]`

- **What the pattern is:** `src/app.js` constructs and configures the Express application (middleware, probes, routes, error handler) and exports `app` **without** calling `app.listen()` or `connectDB()`. `src/index.js` loads `.env`, validates configuration, opens the database connection, starts the HTTP listener, and wires `SIGINT`/`SIGTERM` graceful shutdown.
- **Why we chose it:** Automated integration tests using Supertest need to invoke Express routes in memory without binding real TCP ports or triggering duplicate database connections.
- **The problem it prevents:** Port-already-in-use (`EADDRINUSE`) test collisions, hanging Jest worker processes, and accidental database mutations when importing routes in unit tests.
- **Advantages:** Deterministic Supertest runs, clean startup ordering (`validateEnv` -> `connectDB` -> `listen`), and zero side effects on `require('./src/app')`.
- **Trade-offs:** Adds one extra file at the root of `src/`, requiring developers to always point `npm start` and `Dockerfile` `CMD` to `src/index.js` rather than `src/app.js`.
- **Practical code example** (from `devcraft-theory-dojo-backend/src/index.js`):

```javascript
// src/index.js
const dotenv = require('dotenv');
dotenv.config();

const { validateEnv } = require('./config/env');
const { connectDB, disconnectDB } = require('./config/db');
const app = require('./app');

async function startServer() {
  const config = validateEnv();
  await connectDB();
  const server = app.listen(config.port, () => {
    console.log(`[Server] Running on port ${config.port}`);
  });
  // Graceful SIGINT/SIGTERM shutdown registered here (see Section P)
}

startServer().catch((err) => {
  console.error('[Startup Fatal]', err.message);
  process.exit(1);
});
```

- **Common mistakes:** Combining `mongoose.connect()` and `app.listen()` inside a single `server.ts` (currently observed in `devcraft-guided-backend/src/server.ts` and `Hybrid-Mentorship-backend/src/server.ts`), making HTTP integration testing impossible without spawning a live port.

---

## D. HTTP Request Lifecycle

`[Current implementation in Theory Dojo]` Every incoming HTTP request traverses a strict, predictable pipeline so security, input hygiene, observability, and error formatting are never bypassed.

![Backend HTTP Request Lifecycle](diagrams/02-backend-request-lifecycle.svg)

1. **Global Security & Parsing (`src/app.js`):**
   - `app.set('trust proxy', 1)` when `NODE_ENV === 'production'` (ensures `express-rate-limit` reads client IP behind Nginx/load balancers).
   - `helmet()` sets secure HTTP response headers.
   - `apiRateLimiter` throttles abusive traffic on `/api/*`.
   - `cors()` validates browser origins against `CLIENT_URL` (explicit allowlist in production; `localhost:*` permitted only outside production).
   - `express.json({ limit: '100kb' })` and `express.urlencoded({ extended: true, limit: '100kb' })` cap payload size against memory-exhaustion attacks.
   - `requestLogger` attaches a correlation `X-Request-Id` and logs method, path, status, and duration on response finish.
2. **Operational Probes (Before Auth):** `GET /api/health` (liveness) and `GET /api/ready` (readiness).
3. **Route & Route-Level Guards (`src/routes/*.js`):** Matches path/verb, executes `verifyToken`, `requirePermission('...')`, specialized rate limiters (e.g., `submissionRateLimiter`), and `validate(zodSchema)`.
4. **Controller (`src/controllers/*.js`):** Extracts validated inputs and trusted `req.user.id`, delegates to a service (or model for trivial reads), maps output through an explicit DTO (`src/utils/dtos.js`), and returns the HTTP status code.
5. **Service (`src/services/*.js`):** Executes domain rules (grading, anti-duplicate XP, AST validation, state transitions) using plain JS/TS inputs with zero Express coupling.
6. **Model & MongoDB Atlas (`src/models/*.js`):** Persists or queries documents via indexed Mongoose schemas over TLS.
7. **Centralized Error Handler (`src/middleware/errorHandler.js`):** Any thrown error or `next(err)` exits cleanly through one translator that maps domain, Zod, JWT, and Mongoose errors into a safe JSON error envelope without leaking stack traces in production.

---

## E. Separation of Concerns

- **What the pattern is:** Dividing the backend into horizontal layers where each module owns exactly one reason to change: HTTP routing, request guarding, HTTP adaptation, domain logic, and persistence.
- **Why we chose it:** Five university developers maintain six independent microservices; clear layer boundaries let a reviewer inspect a PR in minutes and catch security bugs (like trusting `req.body.userId`) immediately.
- **The problem it prevents:** "Fat routes" and 600-line controller files that mix Express `res.status()`, raw Mongoose queries, business rules, and password/answer filtering in one untestable block (an issue currently visible in `devcraft-guided-backend/src/routes/guidedRoutes.ts`).
- **Advantages:** Domain functions can be unit-tested in milliseconds without mocking Express or MongoDB; controllers stay concise (typically 15–35 lines per handler).
- **Trade-offs:** Simple endpoints require tracing across 2–3 files instead of 1.
- **Common mistakes:** Placing domain business rules inside `src/utils/` (for example, keeping grading or XP calculations in `utils/` instead of `services/`), or importing `req`/`res` objects inside `src/services/`.

---

## F. Controller vs. Service vs. Repository Responsibilities

`[Agreed architecture]` Knowing where code belongs prevents both tangled controllers and unnecessary over-abstraction.

| Responsibility | Controller (`controllers/`) | Service (`services/`) | Repository (`repositories/`, Optional) |
| :--- | :--- | :--- | :--- |
| Read `req.params`, `req.query`, `req.body`, `req.user` | **Yes** | No | No |
| Set HTTP status codes (`200`, `201`, `404`) & headers | **Yes** | No | No |
| Transform results via explicit response DTOs | **Yes** | Optionally returns plain domain objects | No |
| Enforce business rules (grading, XP idempotency, state machines) | No | **Yes** | No |
| Orchestrate multi-model operations or transactions | No | **Yes** | Assists with query helpers |
| Build complex MongoDB aggregation pipelines / queries | No | Simple model calls OK | **Yes** (when queries grow complex) |
| Import `express` types/objects | **Yes** | **Never** | **Never** |

### Architectural Decision: Opt-In Repository Layer

- **What the pattern is:** Keeping Mongoose models directly callable by services for standard CRUD, and introducing `src/repositories/` only when a resource has repeated complex aggregations, cursor pagination, or multi-collection queries.
- **Why we chose it:** Mongoose models already implement the Active Record / Data Mapper query API (`findOne`, `findOneAndUpdate`, `aggregate`). Wrapping every `Course.findById(id)` in a one-line `courseRepository.findById(id)` creates boilerplate with no engineering benefit for small student microservices.
- **The problem it prevents:** Boilerplate fatigue on small services while still keeping complex query pipelines isolated in larger ones.
- **Advantages:** Lower cognitive overhead for new contributors; clear escalation trigger when a service file accumulates complex query logic.
- **Trade-offs:** Services that call Mongoose directly must mock models or run against a dedicated test database during integration tests.
- **Practical code example** (clean Controller -> Service delegation):

```javascript
// src/controllers/puzzleController.js
const { gradeSubmission } = require('../services/gradingService');
const { recordPuzzleAttemptAndAwardXp } = require('../services/progressService');
const { toAttemptResultDto } = require('../utils/dtos');

async function submitPuzzle(req, res, next) {
  try {
    const userId = req.user.id; // Always from verified JWT, never req.body
    const { puzzleId } = req.params;
    const { answer } = req.body;

    const result = await recordPuzzleAttemptAndAwardXp({
      userId,
      puzzleId,
      answer,
      gradeFn: gradeSubmission,
    });

    return res.status(200).json({
      success: true,
      data: toAttemptResultDto(result),
    });
  } catch (err) {
    return next(err);
  }
}
```

- **Common mistakes:** Creating empty `repositories/` folders containing thin passthrough wrappers, OR putting `req.body` parsing inside a service function.

---

## G. Models & Database Access

- **What the pattern is:** Explicit Mongoose schemas in `src/models/` enforcing types, required constraints, enums, `timestamps: true`, compound unique indexes, and concurrency guards (`optimisticConcurrency: true` or atomic `$addToSet` / unique reward collections).
- **Why we chose it:** MongoDB is schema-flexible at the engine level; without strict Mongoose schemas and database-level unique indexes, concurrent requests or malformed payloads corrupt learner XP and progress records.
- **The problem it prevents:** Duplicate XP awards under simultaneous double-click submissions, full-collection scans on user lookups, and silent schema drift across developers.
- **Advantages:** Database-enforced invariants (`E11000` duplicate key protection) and predictable query latency via indexes.
- **Trade-offs:** Index maintenance consumes slight write overhead and RAM; schema changes require migration discipline once data exists.
- **Practical code example** (verified in `devcraft-theory-dojo-backend/src/models/Progress.js`):

```javascript
const progressSchema = new mongoose.Schema(
  {
    userId: { type: String, required: true, trim: true },
    courseId: { type: String, required: true, trim: true },
    completedLessons: { type: [String], default: [] },
    solvedPuzzles: { type: [String], default: [] },
    totalXp: { type: Number, default: 0, min: 0 },
  },
  { timestamps: true, optimisticConcurrency: true }
);

// Enforces one progress document per learner per course at the database engine level
progressSchema.index({ userId: 1, courseId: 1 }, { unique: true });
```

- **Common mistakes:** Relying solely on a JavaScript `if (alreadySolved) return;` check before awarding XP (vulnerable to race conditions when two requests arrive concurrently), or omitting `.lean()` on large read-only list queries.

---

## H. Middleware Architecture

- **What the pattern is:** Composable Express middleware functions in `src/middleware/` registered in a strict security-first order in `src/app.js` (global) and `src/routes/*.js` (per-route).
- **Why we chose it:** Security checks (headers, rate limits, auth, input validation) must run uniformly before any controller touches business logic or database connections.
- **The problem it prevents:** Unprotected endpoints caused by copy-pasting auth checks inside individual controllers, or oversized payloads reaching JSON parsers.
- **Advantages:** Single source of truth for security headers, CORS, rate limits, request tracing, and error normalization.
- **Trade-offs:** Middleware registration order is critical — placing `errorHandler` before routes or `express.json()` after route mounting silently breaks behavior.
- **Practical code example** (route-level middleware composition):

```javascript
// src/routes/puzzleRoutes.js
router.post(
  '/:puzzleId/submit',
  verifyToken,
  submissionRateLimiter,
  validate(submitPuzzleSchema),
  puzzleController.submitPuzzle
);
```

- **Common mistakes:** Mounting `cors({ origin: '*' })` with credentials, forgetting `next(err)` in async middleware, or placing rate limiters behind expensive database lookups.

---

## I. Request Validation

- **What the pattern is:** Declarative schema validation using **Zod** (`zod@^4.6.7` in Theory Dojo) executed by a reusable `src/middleware/validate.js` wrapper that validates `req.body`, `req.params`, and `req.query` and replaces them with parsed, stripped output.
- **Why we chose it:** Express does not validate input types, lengths, or unexpected fields. Validating with Zod strips unknown fields automatically, blocking mass-assignment attacks (such as a learner injecting `totalXp: 99999` or `role: "admin"`).
- **The problem it prevents:** NoSQL operator injection (e.g., `{ "$ne": null }` in JSON bodies), mass assignment, and unhandled `TypeError` crashes inside controllers.
- **Advantages:** Self-documenting contracts, automatic type coercion/trimming, and uniform `400 Bad Request` error payloads.
- **Trade-offs:** Adds a schema definition step per mutating endpoint.
- **Practical code example:**

```javascript
// src/middleware/validate.js
function validate(schema) {
  return (req, res, next) => {
    const parsed = schema.safeParse({
      body: req.body,
      params: req.params,
      query: req.query,
    });
    if (!parsed.success) {
      return res.status(400).json({
        success: false,
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Invalid request payload',
          details: parsed.error.issues.map((i) => ({
            path: i.path.join('.'),
            message: i.message,
          })),
        },
      });
    }
    req.body = parsed.data.body ?? req.body;
    req.params = parsed.data.params ?? req.params;
    req.query = parsed.data.query ?? req.query;
    return next();
  };
}
```

- **Common mistakes:** Passing `req.body` directly into `Model.create(req.body)` or `Model.findByIdAndUpdate(id, req.body)` without allowlisted Zod parsing.

---

## J. Centralized Error Handling

- **What the pattern is:** A single 4-argument Express error middleware `(err, req, res, _next)` in `src/middleware/errorHandler.js` paired with structured operational error classes (`AppError`, `NotFoundError`, `ForbiddenError`, `ConflictError`).
- **Why we chose it:** Inconsistent error formats break frontend error handling, and ad-hoc `res.status(500).json({ error: err.message })` calls leak database hostnames, collection schemas, and stack traces.
- **The problem it prevents:** Information disclosure in production, duplicated `try/catch` error formatting across controllers, and unhandled promise rejections crashing the Node process.
- **Advantages:** One predictable JSON error envelope across all endpoints, automatic mapping of Mongoose `CastError` (400) and duplicate key `11000` (409), and correlation via `requestId`.
- **Trade-offs:** Express 4 does not automatically catch rejected `async` controller promises — controllers must wrap calls in `try { ... } catch (err) { next(err); }` or use an `asyncHandler` wrapper.
- **Practical code example:**

```javascript
// src/middleware/errorHandler.js
function errorHandler(err, req, res, _next) {
  const isProd = process.env.NODE_ENV === 'production';
  const statusCode = err.statusCode || (err.code === 11000 ? 409 : err.name === 'CastError' ? 400 : 500);
  const message =
    statusCode >= 500 && isProd
      ? 'Internal server error'
      : err.code === 11000
        ? 'Resource already exists'
        : err.message || 'Request failed';

  if (statusCode >= 500) {
    console.error(`[Error] reqId=${req.requestId || 'n/a'} status=${statusCode}`, err);
  }

  return res.status(statusCode).json({
    success: false,
    error: {
      code: err.errorCode || 'REQUEST_ERROR',
      message,
      requestId: req.requestId,
    },
  });
}
```

- **Common mistakes:** Sending `err.stack` in production responses, swallowing errors inside empty `catch {}` blocks, or calling `res.json()` after headers were already sent.

---

## K. Configuration Management

- **What the pattern is:** Centralized, fail-fast environment parsing in `src/config/env.js` invoked before `connectDB()` and `app.listen()`. No application file outside `src/config/env.js` reads raw `process.env` directly for critical settings.
- **Why we chose it:** Discovering a missing `MONGO_URI` or `JWKS_URI` only when the first user hits an API route causes silent outages in staging and production.
- **The problem it prevents:** Half-booted containers accepting traffic without valid JWT keys, invalid port numbers, or insecure dev fallbacks leaking into production.
- **Advantages:** Immediate, human-readable startup diagnostics (`Environment validation failed: ...`) and strict separation between `development` defaults and `production` mandatory variables.
- **Trade-offs:** Developers must maintain `.env.example` in lockstep with `src/config/env.js`.
- **Practical code example** (modeled on `devcraft-theory-dojo-backend/src/config/env.js`):
  - Validates `PORT` is an integer `1..65535`.
  - In `NODE_ENV=production`, requires `MONGO_URI`, `CLIENT_URL`, and (`JWKS_URI` or `JWT_PUBLIC_KEY`), and forces `enableDevSession = false`.
- **Common mistakes:** Providing hardcoded fallback secrets such as `process.env.JWT_SECRET || 'dev-secret'` (currently present in `devcraft-guided-backend/src/middleware/auth.ts`).

---

## L. Authentication & Authorization

`[Agreed architecture]` `[Current implementation in Theory Dojo]`

![Asymmetric Authentication and Local Token Verification](diagrams/06-auth-token-verification.svg)

- **What the pattern is:** Asymmetric JWT signing (**`RS256`** or **`ES256`**). Only `devcraft-auth-backend` holds the **private signing key** and publishes public verification keys at `/.well-known/jwks.json`. Every domain microservice verifies access tokens **locally** using cached JWKS public keys (or pinned `JWT_PUBLIC_KEY`), strictly checking algorithm allowlist (`['RS256', 'ES256']`), `iss`, `aud`, `exp`, `nbf`, and `kid`. Authorization enforces granular permissions (`requirePermission('course:create')`) and explicit resource ownership (`req.user.id`).
- **Why we chose it:** With a shared symmetric HMAC secret (`HS256`), compromising any single microservice lets an attacker forge valid tokens for every other service. Conversely, calling Auth over HTTP on every request creates a single point of failure and doubles latency.
- **The problem it prevents:** Cross-service token forgery, `alg: none` / HS256 algorithm confusion attacks, Auth-service bottlenecks, and Broken Object-Level Authorization (BOLA — Student A reading Student B's progress).
- **Advantages:** Zero per-request network calls to Auth, safe key rotation via `kid` + JWKS TTL cache, and least-privilege separation between token issuer and verifiers.
- **Trade-offs:** Revoked tokens remain valid until short access-token expiry (mitigated by short access-token TTLs such as 15 minutes + refresh token rotation in Auth).
- **Practical code example:**

```javascript
// Route guard enforcing both authentication and granular permission
router.post('/', verifyToken, requirePermission('course:create'), validate(createCourseSchema), createCourse);

// Ownership enforcement inside controller/service (never trust req.params/body userId without check)
if (req.params.userId && req.params.userId !== req.user.id && !req.user.permissions.includes('progress:read:any')) {
  throw new ForbiddenError('Cannot access another learner progress');
}
```

- **Common mistakes:** Leaving `/api/auth/session` dev-token endpoints active in `production`, skipping `iss`/`aud` validation, or accepting `req.body.userId` instead of `req.user.id`.

---

## M. Testing Architecture

- **What the pattern is:** Standardized `tests/unit/` and `tests/integration/` directories executed with **Jest** and **Supertest** via `npm test` (`jest --runInBand`), with `npm run test:debug` (`jest --runInBand --detectOpenHandles`) reserved for diagnosing leaks.
- **Why we chose it:** Unit tests verify deterministic business logic (grading, DTO answer stripping, JWT rejection, env validation) in under a second; integration tests exercise the full Express middleware chain, status codes, and MongoDB persistence.
- **The problem it prevents:** Regressions in security guards (e.g., accidentally leaking puzzle answers or breaking 401/403 enforcement) and hidden connection leaks masked by `--forceExit`.
- **Advantages:** Fast CI feedback (`verify (20.x)` in Theory Dojo currently executes 4 test suites / 33 tests cleanly without `--forceExit`).
- **Trade-offs:** Database-backed integration tests require a dedicated test database (`devcraft_<service>_test`) or ephemeral MongoDB instance so tests never touch production or shared dev data.
- **Common mistakes:** Making `--forceExit` the default test flag (hides unclosed Mongoose/timer handles), or requiring live production Atlas credentials just to run pure unit tests.

---

## N. Database Connection Handling

- **What the pattern is:** Dedicated `src/config/db.js` exporting `connectDB()` and `disconnectDB()`, setting `serverSelectionTimeoutMS: 5000`, logging only `host/dbName` (never the URI or credentials), failing fast in `production` when `MONGO_URI` is missing or unreachable, and cleanly closing on shutdown.
- **Why we chose it:** Unbounded connection waits hang container startup, and logging raw `MONGO_URI` leaks Atlas passwords into container stdout and CI logs.
- **The problem it prevents:** Credential leaks in logs, hanging Docker healthchecks, and zombie connections exhausting MongoDB Atlas M0/M2 connection limits.
- **Advantages:** Clean readiness reporting (`mongoose.connection.readyState === 1` drives `/api/ready`) and predictable reconnect/failover behavior.
- **Trade-offs:** In local offline development without `MONGO_URI`, startup logs a clear warning and `/api/ready` reports `503` while unit/liveness checks still function.
- **Common mistakes:** Calling `mongoose.connect()` inside route handlers, opening a new client per request, or ignoring `disconnectDB()` during shutdown.

---

## O. Logging & Monitoring

- **What the pattern is:** Structured request logging via `src/middleware/requestLogger.js` assigning/forwarding `X-Request-Id`, logging `{ requestId, method, path, status, durationMs }` without request bodies/Authorization headers, paired with two distinct operational endpoints:
  - `GET /api/health` (**Liveness**): Returns `200` if the Node.js event loop is alive.
  - `GET /api/ready` (**Readiness**): Returns `200` only when required dependencies (MongoDB `readyState === 1`) are ready, otherwise `503`.
- **Why we chose it:** Separating liveness from readiness prevents Docker/orchestrators from restarting a healthy Node container during a transient Atlas network blip, while still stopping traffic until the DB connection recovers.
- **The problem it prevents:** Restart storms during transient DB blips, leaking JWTs/passwords into logs, and untraceable production bugs.
- **Advantages:** Direct compatibility with Docker Compose `healthcheck` (`condition: service_healthy`) and reverse-proxy routing.
- **Trade-offs:** `[Recommended improvement]` Current Theory Dojo logging uses structured `console.log` strings; upgrading to JSON structured logging (e.g., `pino` or JSON `console.log(JSON.stringify(...))`) improves machine parsing as traffic grows.
- **Common mistakes:** Checking MongoDB inside `/api/health` (causes unnecessary container kills), or exposing connection strings/internal stack details in `/api/ready` JSON.

---

## P. Graceful Shutdown

- **What the pattern is:** Handling `SIGINT` and `SIGTERM` in `src/index.js` with an idempotent guard (`shuttingDown`), calling `server.close()` to stop accepting new connections while in-flight requests drain, calling `await disconnectDB()`, and enforcing a 10-second safety timeout (`forceTimer.unref()`) before `process.exit(1)`.
- **Why we chose it:** Docker sends `SIGTERM` on container stop/restart and waits 10 seconds before `SIGKILL`. Without graceful shutdown, active puzzle submissions or progress writes terminate mid-flight and leave half-written state or open Atlas sockets.
- **The problem it prevents:** Corrupted in-flight writes, dropped HTTP responses during deployments, and Atlas connection-pool exhaustion after rapid restarts.
- **Advantages:** Clean zero-leak exits (`process.exit(0)`) compatible with Docker Compose and PaaS rolling restarts.
- **Trade-offs:** Long-running requests (>10s) must be bounded or offloaded asynchronously so they do not trigger the forced-exit timer.
- **Common mistakes:** Calling `process.exit(0)` immediately inside the `SIGTERM` handler without waiting for `server.close()` and `disconnectDB()`, or forgetting `forceTimer.unref()` (which keeps the event loop alive).

---

## Q. API Versioning & Documentation

- **What the pattern is:** Maintaining a machine-readable **OpenAPI 3.0** specification at `docs/openapi.yaml` inside every microservice (already implemented in `devcraft-theory-dojo-backend/docs/openapi.yaml`). Current routes use `/api/<resource>` (`[Current implementation]`); breaking contract changes introduce explicit URL versioning `/api/v2/<resource>` (`[Agreed architecture]`).
- **Why we chose it:** Frontend developers (`devcraft`) and sibling microservices need an authoritative contract for request shapes, status codes, permission strings, and response DTOs without reading backend controllers line by line.
- **The problem it prevents:** Silent breaking API changes between frontend and backend PRs and stale manual Postman collections.
- **Advantages:** Enables contract review during PRs, automated schema validation, and Swagger/Redoc rendering.
- **Trade-offs:** `docs/openapi.yaml` must be updated in the same PR whenever an endpoint or DTO changes.
- **Common mistakes:** Modifying response fields in a controller without updating `docs/openapi.yaml` or notifying `frontend-team`.

---

## Comparison of Existing Repositories Against the Golden Template

`[Current implementation]` Audit comparison of all three inspected backend repositories:

| Golden Template Standard | `devcraft-theory-dojo-backend` (`1e50cfc`) | `inusha-thathsara/devcraft-guided-backend` (`d52b45b`) | `Dinisuru-PWL/Hybrid-Mentorship-backend` (`579f657`) |
| :--- | :---: | :---: | :---: |
| Separate `app` & `index` entrypoints | **Yes** | No (`src/server.ts` combines all) | No (`src/server.ts` combines all) |
| Fail-fast `config/env` validation | **Yes** | No (raw `process.env` + dev fallback secret) | No (defaults to Port `5000` — collides with Auth!) |
| Routes / Controllers / Services split | **Yes** (5 routes, 5 controllers, 2 services) | Partial (services exist; logic in `guidedRoutes.ts`, no `controllers/`) | No (routes return mock arrays directly) |
| Mongoose models & indexes | **Yes** (5 models, optimistic concurrency) | **Yes** (6 TS models, DB named `devcraft_guided`) | No (in-memory `mockData.ts`) |
| Asymmetric JWT (`RS256`/`ES256` + JWKS) | **Yes** (`src/utils/jwt.js`) | No (symmetric `HS256` + passwordless session) | No auth middleware |
| Request validation (Zod) | **Yes** (`zod@^4.6.7`) | No | No |
| Helmet + Rate Limiting + CORS allowlist | **Yes** | CORS only (no Helmet / rate limit) | CORS only (no Helmet / rate limit) |
| Centralized `errorHandler` | **Yes** | Partial (inline route `try/catch`) | No |
| `/api/health` + `/api/ready` + Graceful shutdown | **Yes** | `/health` only, no `/api/ready` or shutdown | `/api/health` only, no `/api/ready` or shutdown |
| Jest + Supertest suites | **Yes** (4 suites, 33 tests) | No tests | No tests |
| ESLint + Prettier + GitHub Actions CI | **Yes** (`ci.yml`, `security.yml`) | ESLint only (no Prettier, no CI) | None |
| Multi-stage non-root `Dockerfile` + `.dockerignore` | **Yes** | None | None |
| OpenAPI spec (`docs/openapi.yaml`) | **Yes** | None | None |

---

## Gradual Migration Strategy (Zero Big-Bang Rewrites)

`[Recommended improvement]` Existing personal services (`devcraft-guided-backend` and `Hybrid-Mentorship-backend`) should migrate incrementally across four small PRs rather than halting feature work for a full rewrite:

1. **Phase 1 — Safety & Contract Alignment (Priority P0, 1–2 days):**
   - Fix port collisions (move Mentorship from `5000` to `5005`) and align DB names (`devcraft_guided` -> `devcraft_guided_workspace`).
   - Add `.env.example`, `.gitignore`, fail-fast `src/config/env`, `/api/health`, `/api/ready`, `helmet()`, `express-rate-limit`, and graceful `SIGINT`/`SIGTERM` shutdown.
   - Replace symmetric `JWT_SECRET` / dev fallback in Guided Workspace with asymmetric `RS256`/`ES256` JWKS verification (matching Theory Dojo's contract) and disable dev session endpoints in production.
2. **Phase 2 — Structure & Testability (Priority P1, 2–3 days):**
   - Split `server.ts` into `src/app` and `src/index`.
   - Extract route handlers into `src/controllers/`, add Zod validation middleware and centralized `errorHandler`, and add baseline unit + Supertest integration tests (`tests/unit/`, `tests/integration/`).
3. **Phase 3 — Containerization & Governance (Priority P1, 1–2 days):**
   - Add multi-stage non-root `Dockerfile`, `.dockerignore`, ESLint + Prettier configs, `.github/workflows/ci.yml`, `security.yml`, `dependabot.yml`, and `.github/CODEOWNERS`.
   - Transfer/publish repositories into `Team-DoD-Devcraft` under designated service maintainers and register them in `devcraft-infrastructure/compose.yaml`.
4. **Phase 4 — Documentation & Hardening (Priority P2, ongoing):**
   - Add `docs/openapi.yaml`, enforce response DTOs everywhere, and enable dedicated test-DB integration tests in CI.

---

## Official Reference Links

- [Node.js Best Practices & Release Schedule](https://nodejs.org/en/about/previous-releases)
- [Express Production Best Practices: Security](https://expressjs.com/en/advanced/best-practice-security.html)
- [Express Error Handling Guide](https://expressjs.com/en/guide/error-handling.html)
- [Mongoose Documentation: Connections & Schemas](https://mongoosejs.com/docs/connections.html)
- [Zod Schema Validation Documentation](https://zod.dev/)
- [OWASP API Security Top 10 (2023)](https://owasp.org/API-Security/)
- [OpenAPI 3.0 Specification](https://swagger.io/specification/)
