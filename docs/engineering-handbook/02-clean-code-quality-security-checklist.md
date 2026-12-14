# 02 — DevCraft Backend Clean Code, Security & Quality Checklist

**Document ID:** `DEVCRAFT-STD-02`  
**Scope:** Pull Request review standard and Definition of Done for all six DevCraft backend microservices  
**Audited Tooling Baseline:** `devcraft-theory-dojo-backend` (`eslint.config.mjs`, `.prettierrc`, `package.json`, `ci.yml`, `security.yml`) `[Current implementation]`

---

## How to Use This Checklist

Every item below carries an explicit enforcement level:

- **`Mandatory`** — Required before merging any Pull Request to `main`. Reviewers must request changes if violated.
- **`Recommended`** — Strongly encouraged improvement; adopt incrementally or log a follow-up Jira issue when refactoring legacy code.

All rules are grounded in DevCraft's actual inspected repository configurations. Where a proposed upgrade goes beyond current CI/ESLint settings, it is explicitly labeled `[Recommended improvement]`.

---

## A. Naming Conventions

### A1. Semantic Identifiers Across Code & Databases
- **Priority:** `Mandatory`
- **Rule:** Use `camelCase` for variables, functions, and JSON fields; `PascalCase` for classes, Mongoose models, and TypeScript interfaces; `UPPER_SNAKE_CASE` for module-level constants and environment variables; lowercase `snake_case` for MongoDB database names (`devcraft_<service>`).
- **Why it exists:** Eliminates cross-repository cognitive friction when developers read or debug each other's microservices or database collections.
- **Correct implementation:**
```javascript
const MAX_SUBMISSION_BYTES = 100 * 1024;
const puzzleAttempt = await PuzzleAttempt.findOne({ userId, puzzleId });
```
- **What to avoid:**
```javascript
const x = 102400;
const Data_1 = await puzzle_attempt.findOne({ user_id: u, pid: p });
```

---

## B. File & Folder Naming

### B1. Consistent Role-Suffixed Filenames
- **Priority:** `Mandatory`
- **Rule:** Name directories in lowercase plural nouns (`routes/`, `controllers/`, `services/`, `models/`, `middleware/`, `tests/`); name Mongoose models singular `PascalCase` (`Progress.js`, `PuzzleAttempt.js`); name Express modules `camelCase` with explicit role suffixes (`courseRoutes.js`, `courseController.js`, `gradingService.js`).
- **Why it exists:** Predictable paths prevent case-sensitivity bugs when developing on Windows and deploying to Linux Docker containers (`node:20-alpine`).
- **Correct implementation:** `src/controllers/progressController.js`, `src/models/PuzzleAttempt.js`, `src/services/gradingService.js`
- **What to avoid:** `src/Controller/ProgressCtrl.js`, `src/models/puzzleattempt.js`, `src/utils/miscStuff.js`

---

## C. Function Design

### C1. Short, Early-Return Functions Without Deep Nesting
- **Priority:** `Mandatory`
- **Rule:** Keep functions focused on one logical step (target <= 40 lines), avoid nesting deeper than 3 levels, and use guard clauses (early returns or thrown operational errors) for failure paths.
- **Why it exists:** Deeply nested `if/else` pyramids hide authorization edge cases and make branch testing difficult.
- **Correct implementation:**
```javascript
if (!req.user) throw new UnauthorizedError('Authentication required');
if (!course) throw new NotFoundError('Course not found');
if (course.authorId !== req.user.id) throw new ForbiddenError('Not course owner');
return publishCourse(course);
```
- **What to avoid:**
```javascript
if (req.user) {
  if (course) {
    if (course.authorId === req.user.id) {
      return publishCourse(course);
    }
  }
}
```

---

## D. Single Responsibility Principle (SRP)

### D1. One Primary Reason to Change per Module
- **Priority:** `Mandatory`
- **Rule:** Never mix HTTP transport handling, authentication parsing, business rules, and database connection setup in the same file.
- **Why it exists:** In our audit, `devcraft-guided-backend/src/routes/guidedRoutes.ts` combines route definitions, business rules, and persistence in one file, making isolated unit testing impossible without a live HTTP server.
- **Correct implementation:** `puzzleRoutes.js` maps endpoints -> `puzzleController.js` handles HTTP -> `gradingService.js` grades code -> `Puzzle.js` persists data.
- **What to avoid:** A single `server.ts` or `routes.ts` containing `mongoose.connect()`, inline auth checks, grading algorithms, and `res.json()`.

---

## E. Separation of Concerns

### E1. Keep Services Express-Free & Domain Logic Out of `src/utils/`
- **Priority:** `Mandatory`
- **Rule:** Modules inside `src/services/` must accept plain values/objects and return plain domain results without importing `req`, `res`, or `next`. Keep `src/utils/` strictly for generic helpers (`jwt.js`, `dtos.js`).
- **Why it exists:** Decoupling business rules from Express lets Jest run grading and XP unit tests directly in milliseconds and reuse the logic in background workers or CLI scripts.
- **Correct implementation:** `gradePuzzleSubmission(puzzle, submittedCode)` returns `{ passed, score, feedback }`.
- **What to avoid:** `gradePuzzleSubmission(req, res)` calling `res.status(200).json(...)` inside `src/services/`.

---

## F. Avoiding Duplicated Code

### F1. Extract Shared Logic Without Premature Abstraction
- **Priority:** `Recommended`
- **Rule:** Extract repeated middleware, validation patterns, and DTO builders inside a service once logic appears in 3+ places, while preserving microservice independence (do not share Mongoose models across repositories).
- **Why it exists:** Copy-pasted auth or error-formatting snippets drift silently across endpoints, creating inconsistent security behavior.
- **Correct implementation:** One `src/middleware/validate.js` wrapper and `src/utils/dtos.js` mapper shared across all controllers in the service.
- **What to avoid:** Duplicating `jwt.verify(...)` try/catch blocks inside five different route files, OR coupling two microservices by importing another service's database model.

---

## G. Dependency Management

### G1. Commit Lockfiles & Audit Production Dependencies
- **Priority:** `Mandatory`
- **Rule:** Always commit `package-lock.json`, install in CI and Docker via `npm ci` (never bare `npm install`), keep dev-only tools (`jest`, `eslint`, `prettier`, `nodemon`, `supertest`) in `devDependencies`, and resolve high/critical `npm audit --omit=dev` advisories promptly.
- **Why it exists:** Unpinned installs cause "works on my machine" drift and supply-chain breaks. `[Current implementation]` Theory Dojo's `security.yml` runs `npm audit --omit=dev`; our audit noted two transitive `mongodb` advisories under `mongoose@^8.4.0` tracked via Dependabot PR `#6`.
- **Correct implementation:** `RUN npm ci --omit=dev` in `Dockerfile` and `npm ci` in `.github/workflows/ci.yml`.
- **What to avoid:** Adding `jest` or `nodemon` to `dependencies`, committing without `package-lock.json`, or ignoring Dependabot security alerts.

---

## H. Controller Design

### H1. Thin HTTP Adapters Using Explicit DTOs
- **Priority:** `Mandatory`
- **Rule:** Controllers only extract validated `req` fields and `req.user`, invoke the service/model, pass results through an explicit response DTO (`src/utils/dtos.js`), and forward errors via `next(err)`.
- **Why it exists:** Returning raw Mongoose documents accidentally exposes internal fields (`__v`, `_id` internals, quiz/puzzle `solutionCode`, `expectedAnswer`, or password hashes).
- **Correct implementation:**
```javascript
const puzzle = await Puzzle.findOne({ puzzleId: req.params.puzzleId }).lean();
if (!puzzle) return next(new NotFoundError('Puzzle not found'));
return res.status(200).json({ success: true, data: toPublicPuzzleDto(puzzle) });
```
- **What to avoid:** `return res.json(await Puzzle.findOne({ puzzleId: req.params.puzzleId }));` (leaks answer keys to students).

---

## I. Service Design

### I1. Server-Side Grading & Concurrency-Safe State Transitions
- **Priority:** `Mandatory`
- **Rule:** All security-sensitive computations (grading, XP awards, streak increments, permission checks) execute server-side using atomic MongoDB operations (`$addToSet`, optimistic concurrency, unique constraints, or transactions).
- **Why it exists:** Never trust frontend-calculated XP or scores. Two simultaneous `POST /submit` requests can bypass a naive read-then-write check and double-award XP.
- **Correct implementation:** Enforce compound unique index `{ userId: 1, courseId: 1 }`, `optimisticConcurrency: true` on `Progress`, and atomic check-and-award logic (as implemented in `devcraft-theory-dojo-backend/src/services/progressService.js`).
- **What to avoid:** Accepting `{ xpEarned: 500 }` from `req.body`, or writing `if (!progress.solved.includes(id)) { progress.totalXp += 50; await progress.save(); }` without concurrency protection.

---

## J. Repository Design

### J1. Opt-In Query Encapsulation Only When Queries Grow Complex
- **Priority:** `Recommended`
- **Rule:** Introduce `src/repositories/<entity>Repository.js` only when a service executes multi-stage aggregation pipelines, complex filtering/pagination, or multi-model transactions; do not create thin 1-line passthrough wrappers around basic Mongoose CRUD.
- **Why it exists:** Keeps small microservices readable while ensuring complex database queries stay isolated and testable in data-heavy services.
- **Correct implementation:** Calling `Course.find({ published: true }).lean()` directly in `courseService.js`, while extracting a 50-line leaderboard `$facet` aggregation into `src/repositories/progressRepository.js`.
- **What to avoid:** Empty `repositories/` folders or writing 10 files of `findById(id) { return Model.findById(id); }`.

---

## K. Request Validation

### K1. Validate & Strip All Untrusted Input at the Route Boundary
- **Priority:** `Mandatory`
- **Rule:** Validate `req.body`, `req.params`, and `req.query` with Zod schemas before controllers run, rejecting unknown/protected fields and enforcing string length and array-size upper bounds.
- **Why it exists:** Prevents mass assignment (OWASP API3:2023), NoSQL operator injection, and memory-exhaustion payloads.
- **Correct implementation:**
```javascript
const createCourseSchema = z.object({
  body: z.object({
    courseId: z.string().trim().min(2).max(64),
    title: z.string().trim().min(3).max(120),
    difficulty: z.enum(['beginner', 'intermediate', 'advanced']),
  }).strict(),
});
```
- **What to avoid:** `await Course.create(req.body);` without schema validation.

---

## L. Error Handling

### L1. Centralized Error Middleware & Zero Production Stack Leaks
- **Priority:** `Mandatory`
- **Rule:** Every async handler routes failures to `src/middleware/errorHandler.js` via `next(err)`. Never swallow errors silently, and suppress stack traces and internal DB error messages when `NODE_ENV === 'production'`.
- **Why it exists:** Prevents leaking internal file paths, database names, and third-party dependency versions to attackers while giving frontend clients a consistent error envelope.
- **Correct implementation:** Returning `{ success: false, error: { code, message, requestId } }` with status `400`/`401`/`403`/`404`/`409`/`500`.
- **What to avoid:** `catch (err) { res.status(500).json({ error: err.stack }); }` or `catch (err) {}`.

---

## M. Logging

### M1. Request-ID Correlation Without Sensitive Data
- **Priority:** `Mandatory`
- **Rule:** Log HTTP request lifecycle events with a correlation `X-Request-Id`, HTTP method, route path, status code, and duration. Never log `Authorization` headers, JWTs, passwords, `MONGO_URI`, or raw request bodies containing credentials.
- **Why it exists:** Enables tracing a single user request across Nginx and microservices without turning container logs into a credential dump.
- **Correct implementation:** `[REQ] id=9c2f... POST /api/puzzles/p1/submit 200 18ms` (or structured JSON object containing those exact fields).
- **What to avoid:** `console.log('Connecting to', process.env.MONGO_URI);` or `console.log('Headers:', req.headers);`.

---

## N. Database Queries & Indexing

### N1. Index Every Query Filter, Bound List Queries & Use `.lean()`
- **Priority:** `Mandatory`
- **Rule:** Define explicit Mongoose indexes for every foreign/lookup key (`userId`, `courseId`, `slug`, `puzzleId`), enforce `.limit()` / pagination on list endpoints, select only required fields, and use `.lean()` on read-only queries.
- **Why it exists:** Unindexed queries degrade linearly as data grows and trigger Atlas slow-query alerts; unbounded `.find({})` calls cause Out-Of-Memory (OOM) crashes in containers.
- **Correct implementation:** `PuzzleAttempt.find({ userId }).sort({ createdAt: -1 }).limit(25).select('puzzleId passed score createdAt').lean();`
- **What to avoid:** `await PuzzleAttempt.find({});` returning every learner's attempts in one response.

---

## O. Authentication & Authorization

### O1. Asymmetric Local JWT Verification (`RS256`/`ES256` + JWKS)
- **Priority:** `Mandatory`
- **Rule:** Verify bearer JWTs locally using `JWKS_URI` or `JWT_PUBLIC_KEY` with explicit algorithm allowlist (`RS256`, `ES256`), validating `iss`, `aud`, `exp`, `nbf`, and `kid`. Disable development session-issuing routes whenever `NODE_ENV === 'production'`.
- **Why it exists:** Symmetric `HS256` secrets shared across services allow any single compromised microservice to forge tokens for the entire platform.
- **Correct implementation:** `devcraft-theory-dojo-backend/src/utils/jwt.js` (verifies asymmetric signature, issuer, audience, and disables `/api/auth/session` in production).
- **What to avoid:** `jwt.verify(token, process.env.JWT_SECRET || 'dev-secret')` (audit finding in `devcraft-guided-backend/src/middleware/auth.ts`).

### O2. Granular Permissions & Object-Level Ownership (BOLA Prevention)
- **Priority:** `Mandatory`
- **Rule:** Protect privileged endpoints with granular permission middleware (`requirePermission('course:create')`) and verify resource ownership against `req.user.id` on every user-scoped route.
- **Why it exists:** OWASP API1:2023 (Broken Object Level Authorization) is the #1 API vulnerability. Authentication proves *who* the caller is; authorization proves *what* they are allowed to read or mutate.
- **Correct implementation:** `requirePermission('lesson:create')` on admin writes; scoping `Progress.findOne({ userId: req.user.id, courseId })` strictly to the authenticated JWT subject.
- **What to avoid:** Trusting `req.params.userId` or `req.body.userId` without matching it to `req.user.id` or an elevated admin permission.

---

## P. API Security

### P1. Defense-in-Depth HTTP Hardening
- **Priority:** `Mandatory`
- **Rule:** Enable `helmet()`, explicit `CLIENT_URL` CORS allowlist in production, global + sensitive-endpoint `express-rate-limit` (e.g., stricter limits on `/auth` and `/submit`), body size caps (`100kb`), and `app.set('trust proxy', 1)` in production.
- **Why it exists:** Protects against clickjacking, MIME sniffing, brute-force credential stuffing, grading abuse, and JSON payload DoS.
- **Correct implementation:** `devcraft-theory-dojo-backend/src/app.js` lines 18–48.
- **What to avoid:** `app.use(cors())` (open wildcard) with no Helmet, no rate limit, and unlimited JSON body parsing (currently observed in `Hybrid-Mentorship-backend`).

---

## Q. Environment Variables & Secrets

### Q1. Zero Committed Secrets & Fail-Fast Startup Validation
- **Priority:** `Mandatory`
- **Rule:** Never commit `.env`, MongoDB Atlas passwords, private signing keys, or GitHub tokens. Maintain a placeholder-only `.env.example` using `<angle_bracket>` placeholders, and validate all required production variables in `src/config/env.js` before startup.
- **Why it exists:** Public repositories under `Team-DoD-Devcraft` are immediately scraped by automated bots if any secret is ever committed—even briefly in Git history.
- **Correct implementation:** `MONGO_URI=mongodb+srv://<theory_dojo_user>:<password>@cluster0.devcraft.mongodb.net/devcraft_theory_dojo` in `.env.example`; real values injected strictly at runtime.
- **What to avoid:** Hardcoding fallback passwords/secrets in code or committing `.env.local` / `.env.production`.

---

## R. Unit & Integration Testing

### R1. Deterministic Jest + Supertest Suites Without `--forceExit`
- **Priority:** `Mandatory`
- **Rule:** Organize tests into `tests/unit/` (business logic, DTOs, validators, JWT utilities) and `tests/integration/` (HTTP routes, 401/403 security guards, DB persistence). Run `jest --runInBand` by default; reserve `--detectOpenHandles` for debugging (`test:debug`). Never use `--forceExit` as the default `npm test` script.
- **Why it exists:** `--forceExit` masks unclosed MongoDB sockets and leaked timers that later cause memory leaks in production containers.
- **Audited Baseline `[Current implementation]`:** `devcraft-theory-dojo-backend` runs 4 test suites / 33 tests via `jest --runInBand` with **no arbitrary coverage threshold enforced in `package.json` yet**. `devcraft-guided-backend` and `Hybrid-Mentorship-backend` currently have zero tests.
- **Proposed Upgrade `[Recommended improvement]`:** Once every service has baseline unit + integration suites and a dedicated test database, adopt a team-agreed coverage gate (e.g., 70% statements/branches on `src/services/` and `src/middleware/`) rather than enforcing an arbitrary number retroactively.
- **Required Security Test Cases (every service):**
  1. Unauthenticated request returns `401`.
  2. Expired, wrong-issuer, wrong-audience, or `HS256`-forged JWT returns `401`.
  3. Caller lacking required permission returns `403`.
  4. Learner A cannot read or modify Learner B's data (`403`/`404`).
  5. Public `GET` endpoints never leak private answers, solutions, or internal credentials.

---

## S. ESLint & Prettier

### S1. Match Audited Formatting & Linting Baseline
- **Priority:** `Mandatory`
- **Rule:** Every backend repository must pass `npm run lint` and `npm run format:check` with zero errors before merging.
- **Audited Baseline `[Current implementation]`:**
  - `devcraft-theory-dojo-backend/eslint.config.mjs`: Flat config (`eslint@^10.17.0`, `@eslint/js` recommended, `ecmaVersion: 2022`, `sourceType: 'commonjs'`, `no-unused-vars: ['error', { argsIgnorePattern: '^_', varsIgnorePattern: '^_' }]`, `no-console: 'off'`).
  - `devcraft-theory-dojo-backend/.prettierrc`: `{ "semi": true, "singleQuote": true, "trailingComma": "es5", "tabWidth": 2, "printWidth": 100 }`.
  - `devcraft-guided-backend/.eslintrc.cjs`: Legacy ESLint `8.57.1` with `@typescript-eslint`; no Prettier configured.
  - `Hybrid-Mentorship-backend`: Neither ESLint nor Prettier configured.
- **Proposed Upgrade `[Recommended improvement]`:** Standardize all services on ESLint v9/v10 flat config (`eslint.config.mjs`) + the exact `.prettierrc` above, and consider adding `eslint-plugin-security` once services stabilize.
- **Correct implementation:** Running `npm run lint` and `npm run format:check` locally before `git push`.
- **What to avoid:** Disabling ESLint globally (`/* eslint-disable */`) to silence real unused-variable or unreachable-code bugs.

---

## T. TypeScript & JavaScript Standards

### T1. Strict Typing (TS) or Explicit Runtime Schemas (JS)
- **Priority:** `Mandatory` (for each repo's chosen language)
- **Rule:**
  - **TypeScript services** (`devcraft`, `devcraft-guided-backend`, `Hybrid-Mentorship-backend`): Enable `"strict": true` in `tsconfig.json`, ban implicit `any`, compile via `tsc --noEmit` in CI, and still validate external HTTP inputs at runtime with Zod (TypeScript types vanish at runtime!).
  - **JavaScript services** (`devcraft-theory-dojo-backend`): Enforce Zod runtime validation on all API boundaries, use `'use strict'`/ESLint recommended rules, and document complex domain helper signatures with JSDoc.
- **Why it exists:** TypeScript prevents compile-time contract bugs, while Zod prevents malformed JSON payloads at runtime—neither replaces the other.
- **Correct implementation:** `const parsed = SubmitSchema.parse(req.body);` in TypeScript so runtime data matches compile-time types.
- **What to avoid:** Casting untrusted HTTP payloads with `req.body as SubmitPayload` without runtime validation.

---

## U. Documentation

### U1. Keep `README.md`, `.env.example`, and `docs/openapi.yaml` Synchronized
- **Priority:** `Mandatory`
- **Rule:** Every PR that adds/changes an endpoint, environment variable, or port must update `.env.example`, `README.md`, and `docs/openapi.yaml` in the same PR.
- **Why it exists:** Stale docs cause frontend integration failures and waste teammate hours debugging renamed fields or missing environment variables.
- **Correct implementation:** Updating `docs/openapi.yaml` alongside `src/routes/lessonRoutes.js` in the same PR.
- **What to avoid:** Merging a breaking response change and telling teammates over chat to "read the controller."

---

## V. Git Branching & Pull Requests

### V1. Protected `main`, Scoped Branches & Conventional Commits
- **Priority:** `Mandatory`
- **Rule:** Never push directly to `main`. Create short-lived branches named `feature/<jira-id>-<slug>`, `fix/<jira-id>-<slug>`, `docs/<slug>`, or `chore/<slug>`, write Conventional Commits (`feat(api):`, `fix(auth):`, `docs(handbook):`), link the Jira ticket ID in the PR description, and keep PRs focused (< 400 net lines where practical).
- **Why it exists:** Small, ticket-linked PRs enable thorough Code Owner review and clean `git revert` rollbacks if a bug reaches `main`.
- **Correct implementation:** Branch `fix/DEV-42-mentorship-port-5005` -> PR linking `DEV-42` -> CI green -> Code Owner approval -> merge.
- **What to avoid:** Committing 30 unrelated files directly onto `main` with message `"update"` or `"fix stuff"`.

---

## W. CI/CD Quality Gates

### W1. Every Repository Enforces Automated Checks Before Merge
- **Priority:** `Mandatory`
- **Rule:** Every backend repository must run GitHub Actions workflows on PRs to `main` covering:
  1. `verify` — `npm ci`, `npm run lint`, `npm run format:check`, `npm test` (and `tsc --noEmit` for TS services).
  2. `secret-hygiene` — Verify zero `.env` files are tracked and scan tracked files for MongoDB credentials, private key blocks, and GitHub tokens.
  3. `dependency-audit` — Run `npm audit --omit=dev` (and track dev dependencies separately).
- **Audited Baseline `[Current implementation]`:** Enforced via active GitHub Rulesets on `devcraft-theory-dojo-backend` (`29431452`) and `devcraft-infrastructure` (`29431096`). Missing in `devcraft-guided-backend` and `Hybrid-Mentorship-backend`.
- **What to avoid:** Merging with failing or skipped CI checks, or adding `continue-on-error: true` to hide broken tests.

---

## X. Security Reviews

### X1. Pre-Merge Security Checklist & Private Vulnerability Reporting
- **Priority:** `Mandatory`
- **Rule:** Reviewers explicitly verify OWASP API Top 10 controls (BOLA, AuthN, Mass Assignment, Rate Limiting, Secret Hygiene) on every PR touching auth, routes, models, or Dockerfiles. Report discovered vulnerabilities exclusively via **GitHub Private Vulnerability Reporting** (`Security -> Advisories`), never via public GitHub issues.
- **Why it exists:** All `Team-DoD-Devcraft` repositories are **Public** under GitHub Free; posting a vulnerability in a public issue discloses an exploit immediately to the internet.
- **Correct implementation:** `SECURITY.md` directing reporters to GitHub Private Vulnerability Reporting (already enabled on `.github`, `devcraft-infrastructure`, and `devcraft-theory-dojo-backend`).
- **What to avoid:** Including a public `security_issue.md` issue template or pasting stack traces containing credentials into public PR comments.

---

## Pull Request Review Checklist (Copy into PRs)

### Author Pre-Flight Check
- [ ] Branch created from latest `main` using `feature/<jira-id>-<slug>`, `fix/...`, `docs/...`, or `chore/...`.
- [ ] `npm run lint`, `npm run format:check`, and `npm test` (plus `tsc --noEmit` if TS) pass locally.
- [ ] Zero `.env` files, real MongoDB URIs, private keys, or tokens staged (`git status` & `git diff` reviewed).
- [ ] `.env.example`, `README.md`, and `docs/openapi.yaml` updated if config or API contracts changed.
- [ ] No breaking API contract change introduced without coordinating `frontend-team`.

### Reviewer Verification Check
- [ ] **Architecture:** Routes, controllers, services, and models follow single-responsibility boundaries; no Express objects in `src/services/`.
- [ ] **Auth & AuthZ:** Protected routes enforce `verifyToken`, `requirePermission(...)`, and `req.user.id` ownership checks (no BOLA).
- [ ] **Input & Output Safety:** All untrusted inputs validated/stripped with Zod; responses use explicit DTOs (no leaked answers/secrets).
- [ ] **Data Integrity:** New queries are indexed, bounded with `.limit()`, and state-changing XP/progress writes are concurrency-safe.
- [ ] **Operations:** Errors route to `errorHandler` without leaking stack traces; logs omit secrets; `/api/health` and `/api/ready` intact.
- [ ] **CI Green:** All required status checks pass (`verify`, `secret-hygiene`, `dependency-audit`, or `validate-compose`).

---

## Backend Definition of Done (DoD) — Team DoD

A backend Jira task is **Done** only when **all** of the following are verified:

1. **Functional & Contract Complete:** Acceptance criteria met; `docs/openapi.yaml` and `.env.example` reflect every change.
2. **Clean & Formatted:** Code follows Golden Template boundaries and passes ESLint + Prettier with zero warnings/errors.
3. **Tested:** Automated unit and/or integration tests cover happy paths, validation errors, and 401/403 authorization checks; all tests pass without `--forceExit`.
4. **Secure:** No hardcoded secrets, no symmetric JWT fallbacks, no mass-assignment vulnerabilities, no BOLA, and `npm audit --omit=dev` reviewed.
5. **Container-Ready:** Service boots cleanly with `validateEnv()`, exposes `/api/health` + `/api/ready`, handles `SIGTERM`, and builds via its non-root `Dockerfile`.
6. **Reviewed & Merged:** Pull Request linked to Jira ticket, all CI checks green, approved by the designated repository `CODEOWNER`, conversations resolved, and merged into protected `main`.

---

## Official Reference Links

- [OWASP API Security Top 10 (2023)](https://owasp.org/API-Security/editions/2023/en/0x00-header/)
- [OWASP JSON Web Token Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/JSON_Web_Token_for_Java_Cheat_Sheet.html)
- [ESLint Flat Configuration Guide](https://eslint.org/docs/latest/use/configure/configuration-files)
- [Prettier Configuration Options](https://prettier.io/docs/en/options)
- [Jest CLI & Open Handles Diagnostics](https://jestjs.io/docs/cli)
- [GitHub Private Vulnerability Reporting](https://docs.github.com/en/code-security/security-advisories/guidance-on-reporting-and-writing-information-about-vulnerabilities/privately-reporting-a-security-vulnerability)
