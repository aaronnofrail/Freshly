# Freshly — Open Questions & Decision Register

## 1. Purpose

This document tracks unresolved product, design, technical, and operational decisions for Freshly.

Its purpose is to prevent assumptions, inconsistent implementation, and unnecessary scope expansion.

A decision marked as FINALIZED must be treated as an established project constraint.

Implementation-level details may be decided by developers when they do not contradict finalized decisions.

Future decisions must not block MVP implementation unless they become necessary dependencies.

---

## 2. Decision Status Definitions

| Status | Meaning |
|---|---|
| FINALIZED | Explicitly decided and approved |
| IMPLEMENTATION | Can be decided during implementation within established constraints |
| DEFERRED | Intentionally postponed |
| VALIDATION REQUIRED | Requires testing, measurement, or external validation |

---

## 3. Finalized Product Decisions

| Topic | Final Decision |
|---|---|
| Product Name | Freshly |
| Product Purpose | Household food inventory and food-waste prevention |
| Product Tagline | Smarter Food Management, Less Food Waste |
| Household Model | Multiple households per user |
| Household Roles | Owner and Member |
| Household Scope | Inventory, Planner, Analytics, and related operations |
| Analytics | Personal and household analytics |
| Planner | Integrated into the product for inventory-based consumption recommendations |
| Full Recipe Planner MVP | Deferred; no recipe catalog or meal-planning implementation in MVP |
| Inventory Input | Manual and camera-assisted |
| AI Confirmation | Required before saving scan candidates |
| Expiry Evaluation | Deterministic rule engine |
| Insufficient Information | Unknown |
| Expiry Explanation | Explainable |
| MVP Food Coverage | Broad category support, subject to applicable reference data |
| Notifications | In-app and Android push |
| Offline Android | Read and queued writes |
| Target Mobile Platform | Android only |
| Development Priority | Android first, Web second |
| Inventory Stock Source of Truth | `inventory_transactions` append-only ledger |
| Consumption / Waste Persistence | `CONSUMED` / `WASTED` rows in `inventory_transactions`; no separate MVP tables |
| Inventory Item Status | `ACTIVE`, `DEPLETED`, `ARCHIVED` |
| Stock Mutation | Atomic quantity update + ledger insert; idempotent |
| Unknown Package Date Type | `UNKNOWN`; missing date value may be NULL |

---

## 4. Finalized Design Decisions

| Topic | Decision |
|---|---|
| Visual Direction | Contemporary Swiss Design × Soft Neo-Brutalist SaaS |
| Color Direction | Botanical Intelligence |
| Primary Color | `#174C3C` |
| Secondary Color | `#A8B8A0` |
| Accent Color | `#F2A65A` |
| Background | `#F7F5EF` |
| Surface | `#FFFFFF` |
| Heading Typeface | Manrope |
| Body/UI Typeface | Inter |
| Metadata Typeface | IBM Plex Mono |
| Spacing Base | 4px |
| Web Navigation | Persistent sidebar |
| Android Navigation | Bottom navigation |
| Shared Design Tokens | Yes |
| Platform Components | Native implementation per platform |

Refer to `DESIGN.md` and `DESIGN_TOKEN.md`.

---

## 5. Finalized Technical Decisions

### 5.1 Architecture

| Topic | Decision |
|---|---|
| Architecture Style | Modular monolith for the main backend |
| Web | Next.js + TypeScript |
| Android | Flutter + Dart |
| Backend | Go |
| Backend Router | Chi |
| AI Service | Python + FastAPI |
| Database | PostgreSQL |
| Database Access | pgx + sqlc |
| Migrations | golang-migrate |
| API Style | REST |
| API Documentation | OpenAPI |
| Web Server State | TanStack Query |
| Web Forms | React Hook Form + Zod |
| Flutter State Management | Riverpod |
| Flutter Navigation | go_router |
| Flutter HTTP Client | Dio |
| Android Local Database | SQLite |
| Android Secure Storage | flutter_secure_storage |
| Image Storage | Private S3-compatible object storage |
| Background Jobs | PostgreSQL-backed queue initially |
| Containerization | Docker |
| CI/CD | GitHub Actions |

Redis is not required initially. It may be introduced only when measured requirements justify it.

### 5.2 Database and Data Integrity

| Topic | Decision |
|---|---|
| Primary Identifiers | UUID |
| Inventory Representation | Food batch |
| Household Data Isolation | Server-side membership checks |
| Database Protection | PostgreSQL RLS as defense-in-depth |
| Cross-Household References | Prevented by database constraints |
| Quantity Changes | Transaction-based |
| Transaction History | Append-only |
| Stock Update | Atomic with ledger insertion |
| Concurrent Updates | Database transactions, row locking, and optimistic concurrency |
| Duplicate Mutations | Idempotency keys |
| Deletion Strategy | Archive where historical integrity is required |

RLS must not be treated as a replacement for backend authorization.

Database connection pooling must use transaction-local security context. The application database role must not bypass RLS.

### 5.3 Expiry Intelligence

| Topic | Decision |
|---|---|
| Final Evaluation Authority | Deterministic rule engine |
| AI Responsibility | Recognition and information extraction |
| Unknown Handling | Valid evaluation outcome |
| Evaluation Output | Explainable |
| Evaluation History | Retained as versioned records |
| Conflicting Rules | Must not be silently averaged or arbitrarily selected |
| Missing Reference | Unknown |
| Safety Guarantee | Not provided by Freshly |

Priority labels:

- Urgent Attention
- Consume Soon
- Normal
- Unknown

These labels represent inventory-management priorities, not food safety certifications.

### 5.4 Authentication and Authorization

| Topic | Decision |
|---|---|
| Email Authentication | Email and password |
| Social Authentication | Google Sign-In |
| Password Hashing | Argon2id |
| Google Token Validation | Backend verification |
| Web Session | Secure, HttpOnly, SameSite cookies |
| Android Session | Short-lived access token and rotating refresh token |
| Session Revocation | Supported |
| Email Verification | Required |
| Password Reset | Supported |
| Household Authorization | Backend enforced |

### 5.5 Offline Synchronization

| Topic | Decision |
|---|---|
| Local Storage | SQLite |
| Offline Read | Supported |
| Offline Write | Supported through operation queue |
| Server Authority | Server is source of truth |
| Quantity Synchronization | Operation-based deltas |
| Metadata Synchronization | Optimistic concurrency |
| Absolute Quantity Adjustment | Requires matching version |
| Duplicate Operation Protection | Idempotency |
| Conflict Handling | Explicit resolution |
| Sync Processing | Server-ordered operations |

Never use blind last-write-wins for quantity changes.

### 5.6 Notifications and Analytics

| Topic | Decision |
|---|---|
| In-App Notifications | Supported |
| Android Push | Firebase Cloud Messaging |
| Notification Storage | PostgreSQL |
| Notification Deduplication | Required |
| Personal Analytics | Supported |
| Household Analytics | Supported |
| Analytics Periods | 7d, 30d, 90d, custom |
| Comparison Baseline | Previous equal-length period |
| Incomplete Data | Explicitly labeled |

### 5.7 Privacy and Retention

| Data | Retention Baseline |
|---|---|
| Successfully Processed Scan Images | Maximum 30 days |
| Failed Scan Images | Maximum 7 days |
| Rejected Scan Candidates | Maximum 30 days |
| Structured Scan Results | Retained only as needed |
| Transaction History | Retained according to audit and legal requirements |
| Activity Logs | Retained according to operational and security needs |
| Sessions | Revoked on logout or expiry |
| Backups | Independent retention policy |

Earlier deletion requests must be supported where applicable, subject to legal and operational obligations.

### 5.8 Infrastructure

| Topic | Decision |
|---|---|
| Environments | Development, staging, production |
| Web Hosting | Vercel or equivalent |
| Backend Hosting | Docker-compatible platform |
| AI Hosting | Internal Docker-compatible service |
| Database Hosting | Managed PostgreSQL |
| Push Notifications | Firebase Cloud Messaging |
| Web Domain | `freshly.app` |
| API Domain | `api.freshly.app` |
| AI Service Exposure | Internal only |
| Monitoring | Structured logs and service metrics |
| Backup | Automated and restoration-tested |

---

## 6. Implementation Decisions

The following details may be determined during implementation without reopening product-level decisions.

| Topic | Implementation Responsibility |
|---|---|
| Exact package versions | Select stable compatible versions |
| Go package organization | Follow modular architecture |
| Flutter folder organization | Follow feature-oriented structure |
| React component organization | Follow reusable component conventions |
| SQL naming conventions | Use consistent snake_case |
| API pagination internals | Follow cursor pagination contract |
| Exact rate limits | Calibrate through testing |
| Queue retry intervals | Determine through reliability testing |
| UI animation duration | Follow platform usability |
| Image compression parameters | Validate image quality and upload performance |
| Monitoring thresholds | Establish from measured baseline |
| CI workflow details | Implement required quality gates |

These decisions must be documented when they affect interfaces, data contracts, or operational behavior.

---

## 7. Deferred Product Decisions

The following items are intentionally postponed.

| Topic | Status | Revisit When |
|---|---|---|
| Full Recipe Planner | DEFERRED | After MVP validation |
| Custom Recipes | DEFERRED | After Planner validation |
| Advanced Meal Planning | DEFERRED | After core consumption workflow |
| Shopping List Automation | DEFERRED | After inventory workflow stabilizes |
| Food Donation Integration | DEFERRED | When community partners are available |
| Nutritional Recommendation | DEFERRED | After reliable food data foundation |
| Smart Refrigerator Integration | DEFERRED | When hardware integration is justified |
| iOS Application | DEFERRED | After Android and web validation |
| Advanced Predictive Analytics | DEFERRED | When sufficient reliable data exists |

Deferred items must not be implemented as MVP requirements.

---

## 8. Validation Required

The following decisions are established as implementation baselines but require measurement or external verification.

| Area | Validation |
|---|---|
| API Performance | Measure latency under realistic workloads |
| Availability | Monitor production uptime |
| Android Reliability | Measure crash-free sessions |
| Offline Sync | Test retries, duplicates, and concurrent updates |
| Expiry References | Validate source quality and applicability |
| OCR | Measure extraction accuracy across representative packaging |
| Food Recognition | Measure recognition accuracy across supported categories |
| Analytics | Validate calculations and unit compatibility |
| Security | Conduct authorization and vulnerability testing |
| Backup | Perform restoration exercises |
| Notification Delivery | Monitor delivery and duplication rates |

Initial engineering targets:

- Simple API operations: P95 below 500 ms, excluding external processing.
- Service availability target: 99.5%.
- Android crash-free sessions target: 99%.

These are initial targets, not measured production guarantees.

---

## 9. Decision Change Governance

A finalized decision may be changed only when:

1. A concrete technical or product issue is identified.
2. The impact on existing features and data is evaluated.
3. Related documents are updated.
4. Migration or compatibility requirements are documented.
5. The change is explicitly approved.

AI coding agents must never silently change finalized product or architecture decisions.

---

## 10. Current Readiness

The product-level and architecture-level decisions are sufficiently established to begin implementation planning.

Remaining validation tasks belong to implementation and testing, not open-ended product discussion.

This document is the authoritative decision register for Freshly.