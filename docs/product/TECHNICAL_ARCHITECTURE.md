# Freshly — Technical Architecture

> Smarter Food Management, Less Food Waste.

## 1. Purpose

This document defines the technical architecture of Freshly, including application layers, service responsibilities, communication patterns, data ownership, infrastructure, and architectural constraints.

It serves as the primary technical reference for developers and AI coding agents implementing Freshly.

## 2. Architecture Principles

Freshly follows these principles:

### 2.1 Simplicity First

Use the simplest architecture that can reliably support MVP requirements.

Avoid premature microservices, unnecessary infrastructure, and redundant abstractions.

### 2.2 Clear Separation of Responsibilities

Each application and service must have a well-defined responsibility.

### 2.3 Backend as the Source of Truth

The backend owns business rules, authorization, shared data, and final inventory state.

Clients must not independently determine authoritative shared inventory values.

### 2.4 Contract-Driven Development

Applications and services communicate through documented API and data contracts.

OpenAPI is the primary contract for the public REST API.

### 2.5 Security by Design

Authentication, authorization, household isolation, and data validation must be enforced at appropriate layers.

### 2.6 Offline Resilience

Android must support cached inventory access and queued operations without compromising server-side data consistency.

### 2.7 Explainable Intelligence

AI-assisted processing must remain separate from deterministic business decisions.

### 2.8 Incremental Scalability

Architecture should allow components to evolve independently when measurable operational needs justify it.

---

## 3. High-Level Architecture

Freshly uses a multi-client architecture with a shared backend.

### Client Applications

- Android application: Flutter and Dart.
- Web application: Next.js and TypeScript.

### Main Backend

- Language: Go.
- Architecture: Modular monolith.
- Router: Chi.
- Database access: pgx and sqlc.
- API style: REST.
- Contract: OpenAPI.

### AI Service

- Language: Python.
- Framework: FastAPI.
- Responsibility: Food recognition assistance and information extraction.

### Data and Infrastructure

- Database: PostgreSQL.
- Image storage: Private S3-compatible object storage.
- Background processing: Go worker and PostgreSQL-backed queue.
- Push notifications: Firebase Cloud Messaging.
- Containerization: Docker.
- CI/CD: GitHub Actions.

---

## 4. System Components

### 4.1 Android Application

**Technology:** Flutter + Dart.

Responsibilities:

- User authentication.
- Household selection and management.
- Inventory management.
- Camera-assisted scanning.
- Expiry information display.
- Consumption Planner.
- Personal and household analytics.
- In-app notifications.
- Android push notifications.
- Local inventory persistence.
- Offline operation queue.
- Synchronization and conflict presentation.

Required packages and tools:

| Responsibility | Technology |
|---|---|
| State Management | Riverpod |
| Navigation | go_router |
| HTTP Client | Dio |
| Local Database | SQLite |
| Secure Storage | flutter_secure_storage |
| Image Selection | image_picker or camera |
| Serialization | json_serializable |
| Push Notifications | Firebase Messaging |

Android is the first implementation priority.

### 4.2 Web Application

**Technology:** Next.js + TypeScript.

Responsibilities:

- Authentication.
- Household management.
- Inventory management.
- Expiry information and explanations.
- Planner.
- Analytics.
- Notifications.
- User and household settings.

Recommended libraries:

| Responsibility | Technology |
|---|---|
| Server Framework | Next.js |
| Language | TypeScript |
| Styling | Tailwind CSS |
| Design Tokens | CSS Variables |
| Server State | TanStack Query |
| Form Management | React Hook Form |
| Validation | Zod |

The web application must use the shared backend API.

It must not independently implement authoritative inventory or expiry business rules.

### 4.3 Go Backend

**Technology:** Go + Chi.

The backend is implemented as a modular monolith.

Responsibilities:

- Authentication and session management.
- User management.
- Household membership and authorization.
- Inventory operations.
- Inventory transaction ledger.
- Expiry evaluation.
- Planner recommendations.
- Analytics aggregation.
- Notification management.
- AI scan orchestration.
- Offline synchronization.
- Data validation.
- Background job coordination.

The backend owns all authoritative business operations.

### 4.4 Python AI Service

**Technology:** Python + FastAPI.

Responsibilities:

- Food recognition assistance.
- OCR processing.
- Package information extraction.
- Candidate food identification.
- Candidate date extraction.
- Candidate date-type suggestions.
- Structured AI processing results.

The AI service must not:

- Write inventory records directly.
- Change inventory quantities.
- Assign final expiry priority.
- Declare food safe or unsafe.
- Bypass user confirmation.
- Access household data beyond the authorized scan job context.

The Go backend remains responsible for validating and accepting AI processing results.

### 4.5 PostgreSQL

PostgreSQL is the primary persistent database.

Responsibilities:

- User and authentication records.
- Household records.
- Household memberships.
- Food catalog.
- Inventory batches.
- Inventory transactions.
- Expiry rules and evaluations.
- Notifications.
- Scan jobs and results.
- Synchronization operations.
- Background jobs.
- Audit and activity records.

Database access must follow the established schema and migration strategy.

### 4.6 Object Storage

Use private S3-compatible object storage for scan images and related files.

Requirements:

- Private buckets.
- Short-lived signed upload/download URLs.
- File type validation.
- File signature validation.
- Maximum initial upload size of 10 MB.
- JPEG, PNG, and WebP support.
- No permanent public image URLs.
- Retention policy enforcement.

Images must not be stored as large binary fields in PostgreSQL.

### 4.7 Background Worker

The Go worker handles asynchronous tasks.

Initial responsibilities:

- AI scan processing orchestration.
- Expiry-related notification generation.
- Push notification delivery.
- Analytics aggregation when asynchronous processing is justified.
- Cleanup and retention jobs.
- Outbox event processing.
- Retryable background operations.

Start with a PostgreSQL-backed queue.

Do not introduce Redis or a separate message broker unless measured workload and reliability requirements justify it.

---

## 5. Backend Modular Architecture

The Go backend must organize functionality by business domain.

Suggested modules:

| Module | Responsibility |
|---|---|
| Auth | Authentication and sessions |
| Users | User profile and account |
| Households | Household and membership |
| Catalog | Food categories, products, and units |
| Inventory | Batches and inventory transactions |
| Expiry | Shelf-life rules and evaluations |
| Planner | Consumption suggestions and confirmation |
| Analytics | Personal and household metrics |
| Notifications | Notification records and preferences |
| Scans | Scan job orchestration |
| Sync | Offline synchronization |
| Storage | Object storage integration |
| Activity | Household activity history |

Each module should separate relevant concerns:

- Domain models and rules.
- Application use cases.
- Repository interfaces.
- Infrastructure implementations.
- HTTP handlers and request validation.

Avoid circular module dependencies.

Shared code must be introduced only when it represents genuinely shared functionality.

---

## 6. Communication Architecture

### 6.1 Client to Backend

Web and Android communicate with Go through HTTPS REST APIs.

Format:

- JSON request and response bodies.
- UUID resource identifiers.
- ISO 8601 date and timestamp formats.
- Standard error structure.
- Cursor-based pagination where appropriate.

Base path:

`/api/v1`

API definitions are maintained in `API_CONTRACT.md`.

### 6.2 Backend to Database

Go accesses PostgreSQL through pgx and sqlc.

Requirements:

- Parameterized queries.
- Explicit transaction boundaries.
- Context-aware database operations.
- Connection pooling.
- Database migrations.
- Household authorization.
- Optimistic concurrency where required.

### 6.3 Backend to AI Service

The Go backend communicates with the Python AI service through an internal authenticated service interface.

The AI service must not be publicly exposed as a client-facing API.

The processing sequence is:

1. Client requests a scan.
2. Go creates a scan job.
3. Client uploads the image to private object storage.
4. Go marks the upload as complete.
5. Background worker schedules processing.
6. Worker sends an authorized processing request to Python.
7. Python returns structured candidate results.
8. Go validates and stores the result.
9. Client retrieves the result.
10. User reviews and confirms or rejects the candidate.

AI failures must not prevent manual inventory entry.

### 6.4 Backend to Push Notification Provider

The notification module creates in-app notification records.

When push delivery is enabled, the background worker sends the corresponding message through Firebase Cloud Messaging.

Push delivery must be retry-safe and must not create duplicate logical notifications.

---

## 7. Critical Data Flows

### 7.1 Manual Inventory Creation

1. User submits inventory information.
2. Backend authenticates the user.
3. Backend verifies household membership.
4. Backend validates the item and measurement unit.
5. Backend creates the inventory batch.
6. Backend creates an initial stock transaction.
7. Both writes commit atomically.
8. Backend returns the created inventory record.

### 7.2 Inventory Consumption

1. User selects an inventory batch.
2. User enters the amount consumed.
3. Backend validates membership and item ownership.
4. Backend checks available quantity and version.
5. Backend locks or safely updates the inventory row.
6. Backend updates quantity and inserts the transaction.
7. Both operations commit atomically.
8. Backend returns the updated inventory state.

### 7.3 Expiry Evaluation

1. Backend loads the inventory information.
2. Backend determines the applicable date basis.
3. Backend finds applicable shelf-life references.
4. Deterministic rules evaluate the available information.
5. Backend records an evaluation snapshot.
6. Backend returns the priority and explanation.

If no applicable rule or sufficient information exists, the result is Unknown.

### 7.4 AI-Assisted Scan

The flow must use asynchronous processing and explicit user confirmation.

AI output is a candidate, not an authoritative inventory record.

### 7.5 Offline Synchronization

1. Android reads cached data.
2. User performs an offline operation.
3. Application stores the operation locally.
4. Operation enters the pending queue.
5. Connectivity returns.
6. Android submits operations using idempotency identifiers.
7. Backend validates and processes operations.
8. Backend returns synchronization results.
9. Android updates local state.
10. Conflicts are presented for explicit resolution.

The MVP synchronization behavior is defined in this document's Offline Architecture section and the API contract. A separate sync specification is not required to begin MVP implementation.

---

## 8. Security Architecture

Security must be enforced across all layers.

### Authentication

- Email and password.
- Google Sign-In.
- Argon2id password hashing.
- Backend verification of Google tokens.
- Secure web cookies.
- Rotating Android refresh tokens.
- Session revocation.

### Authorization

- Backend membership validation.
- Owner and Member role checks.
- Household-scoped queries.
- PostgreSQL Row-Level Security as defense-in-depth.
- Composite foreign keys or equivalent database constraints.

RLS context must be established transaction-locally when using pooled connections.

The application database role must not bypass RLS.

### Sensitive Data

- Secrets must be stored in environment-specific secret management.
- Never log passwords, tokens, or private signed URLs.
- Scan images must use private object storage.
- Internal AI endpoints must not be publicly exposed.

Apply the security and privacy requirements in this document and `API_CONTRACT.md`; a separate security document is not currently present.

---

## 9. Offline Architecture

Offline support is required for Android.

### Local Persistence

SQLite stores:

- Cached household information.
- Cached inventory.
- Relevant inventory metadata.
- Pending synchronization operations.
- Synchronization cursors and versions.

### Synchronization

Use operation-based synchronization.

Quantity mutations must use explicit deltas rather than blind replacement of current quantity.

Metadata updates use optimistic concurrency.

Absolute quantity adjustments require a matching version.

### Conflict Handling

The backend is the source of truth.

Conflicting operations must be identifiable, retry-safe, and resolvable.

Never silently discard a pending operation.

---

## 10. Deployment Architecture

### Development

- Local development environments.
- Local PostgreSQL.
- Local object storage or development-compatible storage.
- Docker for supporting services.
- Separate environment variables.

### Staging

- Separate database.
- Separate object storage.
- Separate credentials.
- Production-like service configuration.
- Integration and acceptance testing.

### Production

- A Vercel multi-service project contains the web, Go API, and Python AI services.
- The web service builds the repository-root Docker context with `apps/web/Dockerfile`
  so the Flutter demo preview is included.
- Public `/api/*` requests route to the Go API; all other public paths route to web.
- The AI service remains internal and has no public rewrite.
- The services use Vercel's Container Runtime, which is currently Beta.
- Managed PostgreSQL.
- Private object storage.
- Background worker deployment.
- Firebase Cloud Messaging.

Domains:

- `freshly.app`

The API currently has no active call to the AI service, so no Vercel service
binding is configured yet. Add a binding when the Go API or worker implements
that call. The API's current local scan-file storage is ephemeral in Vercel
containers; durable object storage is required before scan uploads can be
treated as persistent production data.

Deployment environment variables and setup notes are documented in the root
`README.md` and `vercel.json`.

---

## 11. Observability and Reliability

All services must support structured operational visibility.

### Logging

Use structured JSON logs containing relevant fields:

- Timestamp.
- Service.
- Environment.
- Request ID.
- Operation.
- Status.
- Duration.
- Error code.

Never include secrets, passwords, access tokens, or private user content unnecessarily.

### Monitoring

Monitor:

- API latency.
- API error rates.
- Database connections and query performance.
- Background queue depth.
- AI processing time and failure rate.
- Notification delivery.
- Synchronization conflicts.
- Android crash reports.

### Backup and Recovery

- Automated database backups.
- Encrypted backup storage.
- Defined backup retention.
- Restoration testing.
- Point-in-time recovery where supported.

---

## 12. Performance Targets

Initial engineering targets:

| Metric | Target |
|---|---|
| Simple API P95 Latency | Below 500 ms |
| Service Availability | 99.5% |
| Android Crash-Free Sessions | 99% |

These are initial targets, not established production measurements.

External processing such as AI scans is measured separately from ordinary API response latency.

---

## 13. Architectural Constraints

The following constraints are mandatory:

1. No direct client access to PostgreSQL.
2. No direct client access to internal AI processing.
3. No AI-generated inventory writes without user confirmation.
4. No client-side authority over household permissions.
5. No blind last-write-wins quantity synchronization.
6. No silent inventory quantity changes from Planner recommendations.
7. No expiry safety guarantees from estimated information.
8. No premature microservice decomposition.
9. No public permanent scan-image URLs.
10. No untracked quantity mutation outside inventory transactions.

---

## 14. Repository Structure

The proposed monorepo structure is:

```text
freshly/
├── apps/
│   ├── web/
│   └── mobile/
├── services/
│   ├── api/
│   │   ├── cmd/
│   │   ├── internal/
│   │   ├── migrations/
│   │   └── tests/
│   └── ai/
│       ├── app/
│       ├── models/
│       ├── pipelines/
│       └── tests/
├── packages/
│   └── contracts/
│       └── openapi/
├── infrastructure/
│   ├── docker/
│   ├── deployment/
│   └── monitoring/
├── docs/
│   ├── product/
│   ├── design/
│   ├── architecture/
│   ├── database/
│   ├── api/
│   ├── backend/
│   ├── web/
│   ├── mobile/
│   ├── ai/
│   ├── infrastructure/
│   └── development/
├── .github/
│   └── workflows/
├── .gitignore
└── README.md
```

The structure may be refined during implementation, but domain boundaries and service responsibilities must remain consistent.

Do not add empty placeholder modules solely to match this diagram.

---

## 15. Architecture Governance

Any architecture change must:

1. Identify the reason for change.
2. Evaluate the impact on existing modules.
3. Preserve API and database compatibility where possible.
4. Update relevant technical documents.
5. Include migration and testing requirements.
6. Avoid unnecessary infrastructure complexity.

AI coding agents must follow this document and must not independently replace the selected architecture.

This document is the authoritative high-level technical architecture for Freshly.