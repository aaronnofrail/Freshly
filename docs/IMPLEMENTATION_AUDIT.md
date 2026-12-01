# Freshly — Implementation Audit Report

**Audit Date:** 2026-12-02  
**Auditor:** Project Orchestrator  
**Status:** Baseline Complete — Ready for Phase 2 (Database Foundation)

---

## 1. Current Repository Structure

The repository currently contains product/technical documentation, agent definitions, skills, and workflow templates, with **no application source code or SQL migrations implemented yet**:

- `docs/` — 21 Markdown files (~8,073 lines total):
  - `docs/REVISION_REPORT.md`
  - `docs/database/DATABASE_MIGRATION.md`
  - `docs/product/{README,PRODUCT_BRIEF,OPEN_QUESTIONS,STRUCTURE,DESIGN,DESIGN_TOKEN,COMPONENTS,ACCESSIBILITY,IA,NAVIGATION,PAGE_INVENTORY,USER_FLOWS,TECHNICAL_ARCHITECTURE,DATA_DOMAIN,DATABASE_SCHEMA,API_CONTRACT,MVP_SCOPE,AGENT_EXECUTION,EXPIRY_INTELLIGENCE}.md`
- `.gemini/agents/` — 7 specialist agent prompts (`project-orchestrator`, `database-agent`, `backend-agent`, `flutter-agent`, `web-agent`, `ai-agent`, `qa-agent`)
- `.agent-workflow/` — `TASK_BOARD.md`, `TASK_TEMPLATE.md`, `DEPENDENCY_MAP.md`, `EXECUTION_PROTOCOL.md`
- `.agents/skills/` & `.gemini/skills/` — Installed agent skills (`task-decomposition`, `dispatching-parallel-agents`, `karpathy-guidelines`, `using-superpowers`, `ui-ux-pro-max`, `frontend-ui-engineering`, `security-and-hardening`, `code-review-and-quality`, etc.)
- Not a Git repository (`.git` absent).

---

## 2. Existing Technology Versions & Local Environment

| Tool / Runtime | Status | Version / Path |
|---|---|---|
| Go | Installed | `go1.27.1 darwin/arm64` (`/usr/local/go/bin/go`) |
| Python 3 | Installed | `3.14.6` (`/opt/homebrew/bin/python3`) |
| Node.js / npm / pnpm | Installed | Node `v24.11.0`, pnpm `10.20.0` |
| PostgreSQL | Installed & Running | PostgreSQL 18 on `127.0.0.1:5432` (`/opt/homebrew/bin/psql`) |
| Flutter / Dart SDK | **Not Installed** | Missing locally (source & tests can be authored; `flutter test`/`analyze` cannot run on this host) |
| Docker | **Not Installed** | Missing locally (Dockerfiles & compose can be authored; container builds cannot run on this host) |
| `golang-migrate` CLI | **Not Installed** | Missing locally (migrations can be executed/verified via `psql` and embedded Go migration runner) |
| `sqlc` CLI | **Not Installed** | Missing locally (will author `sqlc.yaml` + SQL queries and clean parameterized `pgx/v5` repositories) |

---

## 3. Existing Implemented Features

- **None.** No Go backend, Python AI service, Flutter Android app, Next.js web app, OpenAPI specification, or SQL migration files exist yet.

---

## 4. Missing Features (Full MVP Backlog)

1. **Database (`services/api/migrations/`):** Migrations `000001`–`000013`, constraints, composite household FKs, RLS policies/session helper, and initial seed data (`food_categories`, `measurement_units`, baseline `shelf_life_rules`).
2. **Shared API Contract (`packages/contracts/openapi/openapi.yaml`):** OpenAPI 3.1 specification aligned with `API_CONTRACT.md` + sync/invitation/auth recovery endpoints.
3. **Go Backend (`services/api/`):** Modular monolith (`auth`, `users`, `households`, `catalog`, `inventory`, `expiry`, `planner`, `analytics`, `notifications`, `scans`, `sync`, `storage`, `activity`, `jobs`), Chi router, `pgx/v5`, Argon2id hashing, JWT + rotating refresh tokens, Google token verification interface, deterministic Expiry Intelligence rule engine, atomic `inventory_transactions` ledger, background worker.
4. **Python AI Service (`services/ai/`):** Internal FastAPI service for OCR & food candidate extraction with explicit confidence/uncertainty and strict non-authoritative boundary.
5. **Android App (`apps/mobile/`):** Flutter + Riverpod + `go_router` + Dio + `flutter_secure_storage` + SQLite offline cache & operation-based queued sync + camera/image scan review + shared design tokens.
6. **Web App (`apps/web/`):** Next.js + TypeScript + Tailwind CSS + CSS variable tokens + TanStack Query + React Hook Form + Zod + responsive sidebar shell + all MVP routes.
7. **Infrastructure & QA:** Dockerfiles, `docker-compose.yml`, `.env.example` files, GitHub Actions CI, cross-service integration tests.

---

## 5. Existing Reusable Components

- Complete design token specification in `docs/product/DESIGN_TOKEN.md` (Botanical Intelligence palette, Manrope / Inter / IBM Plex Mono, 4px spacing, radii, shadows).
- Complete domain & constraint baseline in `DATA_DOMAIN.md`, `DATABASE_SCHEMA.md`, `EXPIRY_INTELLIGENCE.md`, and `API_CONTRACT.md`.

---

## 6. Existing Database and API Status

- Local PostgreSQL 18 server is running (`127.0.0.1:5432`) with default databases (`postgres`, `template0`, `template1`) and no Freshly database or tables created yet.
- No OpenAPI file or Go server exists yet.

---

## 7. Conflicts & Gaps Identified in Documentation

1. **Incomplete SQL Table Definitions (`DATABASE_SCHEMA.md`):** `REVISION_REPORT.md` explicitly notes that `DATABASE_SCHEMA.md` is a constraint/index patch, so exact column definitions must be synthesized from `DATA_DOMAIN.md` + `DATABASE_SCHEMA.md` + `DATABASE_MIGRATION.md`.
2. **Measurement Units (`API_CONTRACT.md` vs `DATABASE_SCHEMA.md`):** `DATABASE_SCHEMA.md` §8 lists `g`, `kg`, `ml`, `L`, `piece`, `pack`, whereas `API_CONTRACT.md` §6.2 and `DATA_DOMAIN.md` §5.3 also use `bottle` and `box`. **Resolution:** Seed all 8 (`g`, `kg`, `ml`, `L`, `piece`, `pack`, `bottle`, `box`) in `000013_seed_food_categories_and_units`.
3. **Package Date Type Nullability (`API_CONTRACT.md` §6.2 vs `DATABASE_SCHEMA.md` §5.1):** `API_CONTRACT.md` example sends `"package_date_type": null`, while `DATABASE_SCHEMA.md` mandates `package_date_type NOT NULL` with `UNKNOWN` for missing/unclear values. **Resolution:** Backend accepts `null`/omitted on input and normalizes to `UNKNOWN` before persistence.
4. **Waste Reason Enum (`API_CONTRACT.md` §10.3 vs `DATABASE_SCHEMA.md` §6.3):** `API_CONTRACT.md` uses `"SPOILED"` in an illustrative payload while `DATABASE_SCHEMA.md` mandates `EXPIRED`, `QUALITY_DETERIORATION`, `LEFTOVER`, `DAMAGED`, `OTHER`, `UNKNOWN`. **Resolution:** Enforce the `DATABASE_SCHEMA.md` constraint enum in DB and map/validate cleanly in API (documenting canonical values in OpenAPI).
5. **Undocumented Route Details (`API_CONTRACT.md`):**
   - `MVP_SCOPE.md` requires email verification, password reset, invitation acceptance/rejection, and offline sync; `API_CONTRACT.md` omits exact paths for these. **Resolution:** Add consistent `/auth/verify-email`, `/auth/forgot-password`, `/auth/reset-password`, `/invitations/{token}/accept`, `/invitations/{token}/reject`, `/households/{id}/planner/recommendations`, and `/sync/*` routes to `openapi.yaml` while keeping deferred `/recipes/*` routes unimplemented.

---

## 8. Implementation Assumptions

- Create a dedicated local PostgreSQL database `freshly_dev` and `freshly_test` with a non-superuser application role (`freshly_app`) so PostgreSQL RLS policies are genuinely exercised and not bypassed by a superuser.
- Local object storage in development uses a local filesystem-backed S3-compatible abstraction in `services/api/internal/storage` (signed local upload/download tokens) alongside S3 configuration support via env vars, so scanning works end-to-end locally without requiring external AWS/MinIO.
- Google Sign-In verifies ID tokens via a pluggable verifier interface (supporting Google JWKS/tokeninfo in production and deterministic mock/test verifier in local tests).
- AI Service uses Tesseract/heuristic OCR + image analysis with optional external VLM provider via environment variables, returning deterministic, well-typed uncertain candidates when no external provider key is configured so local integration tests never depend on external APIs.

---

## 9. Potential Technical Risks

1. **Missing Flutter/Docker/migrate/sqlc CLIs on Host:** Cannot execute `flutter test` or `docker compose up` locally; mitigated by verifying Go, PostgreSQL, Python, and Next.js directly on host and keeping Flutter/Docker configs syntactically strict and well-tested structurally.
2. **PostgreSQL RLS with Connection Pooling (`pgxpool`):** Must always set `SET LOCAL app.current_user_id = '...'` inside an explicit transaction and ensure `freshly_app` does not have `BYPASSRLS`.
3. **Offline Sync Quantity Consistency:** Naive client updates could cause negative stock or double-counting; mitigated by delta-based `CONSUMED`/`WASTED`/`RESTOCKED` operations, version checks on `ADJUSTED`, `SELECT ... FOR UPDATE`, and `UNIQUE (household_id, idempotency_key)` + `UNIQUE (device_id, idempotency_key)`.

---

## 10. Recommended Implementation Plan

1. **Phase 2 (`FRESHLY-002`, `FRESHLY-003`):** Author migrations `000001`–`000013` and verify clean-DB up/down + RLS + ledger constraints on local PostgreSQL 18.
2. **Phase 3 (`FRESHLY-004`–`FRESHLY-008`):** Author `packages/contracts/openapi/openapi.yaml` + Go modular monolith (Auth/Users/Households, Catalog/StorageLocations/Inventory/Transactions, Expiry Engine, Planner/Analytics/Notifications/Activity, Scans/Sync/Background Worker) with unit & PostgreSQL integration tests.
3. **Phase 4 (`FRESHLY-009`):** Implement Python FastAPI internal AI service (`services/ai`) + pytest suite and wire Go worker integration.
4. **Phase 5 (`FRESHLY-010`, `FRESHLY-011`):** Implement Flutter Android app (`apps/mobile`, Android-first priority) and Next.js Web app (`apps/web`) in parallel once API contracts are locked.
5. **Phase 6 (`FRESHLY-012`, `FRESHLY-013`):** Cross-service QA verification, Docker/CI/env setup docs, and final milestone reporting.
