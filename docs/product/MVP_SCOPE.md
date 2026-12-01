# Freshly — MVP Scope

> Smarter Food Management, Less Food Waste.

## 1. Purpose

This document defines the Minimum Viable Product (MVP) scope of Freshly.

The MVP focuses on helping households record, organize, monitor, and utilize their food inventory while reducing avoidable household food waste.

The MVP must establish a reliable foundation before introducing advanced automation and extended planning capabilities.

## 2. MVP Product Objective

The primary objective is to provide users with:

1. A centralized household food inventory.
2. Explainable food expiry and priority information.
3. Practical consumption planning.
4. Shared inventory management across household members.
5. Personal and household analytics.
6. Reliable access to inventory data, including offline Android usage.

## 3. Target Platforms

| Platform | MVP Support | Priority |
|---|---|---|
| Android | Yes | First |
| Web | Yes | Second |
| iOS | No | Future consideration |

Android is the first implementation priority. Web remains part of the MVP product scope.

Both platforms must use the same backend APIs, domain rules, and design tokens.

Platform-specific interfaces may differ while preserving consistent behavior.

## 4. MVP Feature Scope

### 4.1 Authentication

**Included:**
- Email and password registration.
- Email and password login.
- Google Sign-In.
- Email verification.
- Password reset.
- Session management.
- Logout and session revocation.

**Acceptance criteria:**
- Users can register and authenticate.
- Google authentication is verified by the backend.
- Sessions are handled securely.
- Users can recover account access.

### 4.2 Household Management

**Included:**
- Create multiple households.
- Select an active household.
- Invite members through email.
- Accept and reject invitations.
- View household members.
- Owner and Member roles.
- Remove members.
- Transfer ownership.

**Role permissions:**

| Capability | Owner | Member |
|---|---|---|
| View inventory | Yes | Yes |
| Add inventory | Yes | Yes |
| Edit inventory | Yes | Yes |
| Record consumption | Yes | Yes |
| Record waste | Yes | Yes |
| View household analytics | Yes | Yes |
| Invite members | Yes | No |
| Remove members | Yes | No |
| Transfer ownership | Yes | No |
| Archive household | Yes | No |

All household operations must be authorized by the backend.

### 4.3 Smart Food Inventory

**Included:**
- Manual food entry.
- Camera-assisted food scanning.
- Food categories.
- Quantity and measurement units.
- Storage locations.
- Purchase date.
- Package date and package date type.
- Opened date.
- Estimated shelf-life information.
- Inventory search.
- Filtering and sorting.
- Inventory detail.
- Edit and archive.
- Inventory transaction history.

Each inventory item represents a food batch with relevant shared dates and storage conditions.

Different batches must be recorded separately when their relevant dates or storage conditions differ.

### 4.4 Inventory Transactions

**Included:**
- Initial stock.
- Consumption.
- Waste recording.
- Restocking.
- Quantity adjustment.
- Transaction history.

Quantity changes must be recorded through explicit transactions.

Inventory quantity changes and their corresponding transaction records must be committed atomically.

Partial consumption or waste must not automatically archive the remaining batch.

### 4.5 Expiry Intelligence

**Included:**
- Deterministic expiry evaluation.
- Package date interpretation.
- Estimated shelf-life evaluation.
- Storage-aware rule matching.
- Priority classification.
- Explainable evaluation results.
- Evaluation history.
- Unknown outcomes.

**Priority states:**
- Urgent Attention.
- Consume Soon.
- Normal.
- Unknown.

The deterministic rule engine is the final authority for evaluation.

AI may assist with recognition and information extraction, but must not independently determine final priority.

Unknown is a valid result when information is insufficient, conflicting, unsupported, or unavailable.

Freshly must not present expiry estimates or priority labels as guarantees of food safety.

### 4.6 AI-Assisted Scanning

**Included:**
- Food recognition assistance.
- OCR for package information.
- Candidate food identification.
- Candidate date extraction.
- Candidate date-type identification.
- Editable scan results.
- Confirm and reject actions.
- Manual entry fallback.

**Required flow:**

1. User captures or selects an image.
2. Backend creates a scan job.
3. AI service processes the image.
4. Candidate information is returned.
5. User reviews and edits the candidate.
6. User confirms or rejects the result.
7. Confirmed information may create an inventory record.

AI must never write directly to inventory without user confirmation.

### 4.7 Planner

**Included:**
- Inventory-based consumption suggestions.
- Priority-oriented recommendations.
- Consumption review.
- Explicit confirmation of consumption.
- Recording confirmed consumption as an inventory transaction.

The Planner must function independently of the Recipe Planner.

**Deferred:**
- Recipe catalog.
- Custom recipe creation.
- Recipe ingredient matching.
- Automated meal planning.
- Advanced nutritional planning.

Recipe Planner remains a planned integrated capability, but is not part of MVP implementation.

### 4.8 Analytics

**Included:**
- Personal analytics.
- Household analytics.
- Inventory overview.
- Consumption history.
- Waste records.
- Inventory utilization.
- Historical trends.
- Member participation indicators.

**Supported periods:**
- 7 days.
- 30 days.
- 90 days.
- Custom date range.

Analytics must distinguish missing data from zero values and must not claim verified waste reduction from incomplete records.

### 4.9 Notifications

**Included:**
- In-app notifications.
- Android push notifications.
- Inventory attention notifications.
- Priority updates.
- Household invitations.
- Scan processing results.
- Important household activity.
- Notification preferences.
- Read and unread states.

Notification delivery must support deduplication and configurable preferences.

### 4.10 Offline Android

**Included:**
- Local inventory cache.
- Offline inventory reading.
- Offline manual inventory operations.
- Offline consumption and waste recording.
- Offline storage-location changes.
- Queued synchronization.
- Sync status indicators.
- Conflict detection and resolution.

**Not available offline:**
- Google Sign-In.
- AI scanning and processing.
- Server-side expiry evaluation.
- Household invitation processing.
- Real-time updates from other members.
- Push notification delivery.

The server remains the source of truth for shared household data.

Quantity changes must use operation-based synchronization and idempotent processing rather than blind last-write-wins replacement.

## 5. Explicitly Out of Scope

The following features are not required for MVP completion:

- iOS application.
- Full Recipe Planner.
- Advanced meal planning.
- Nutritional recommendation engine.
- Automatic grocery purchasing.
- Shopping marketplace.
- Food donation and redistribution integrations.
- Advanced predictive food-waste modeling.
- Complex AI-driven autonomous inventory updates.
- Multi-language expansion beyond the initial supported language.
- Advanced integrations with smart refrigerators and IoT devices.

These features may be evaluated after the MVP has been validated.

## 6. MVP Implementation Priorities

### Priority 1 — Foundation

- Authentication.
- Household management.
- Backend authorization.
- Database structure.
- API contracts.
- Core Android application structure.

### Priority 2 — Inventory

- Manual entry.
- Inventory overview.
- Categories and storage locations.
- Quantity management.
- Transaction ledger.
- Inventory detail and history.

### Priority 3 — Expiry Intelligence

- Shelf-life reference data.
- Deterministic evaluation engine.
- Priority classification.
- Explainable results.
- Unknown handling.

### Priority 4 — AI Scanning

- Image upload.
- OCR and food recognition.
- Candidate review.
- Confirmation and rejection.
- Manual fallback.

### Priority 5 — Planner and Analytics

- Inventory-based suggestions.
- Explicit consumption confirmation.
- Personal analytics.
- Household analytics.

### Priority 6 — Collaboration and Reliability

- Notifications.
- Offline synchronization.
- Conflict resolution.
- Security testing.
- Backup and recovery testing.

Implementation may proceed in parallel when dependencies and contracts are stable.

## 7. MVP Acceptance Criteria

The MVP is considered functionally complete when:

- Users can register and authenticate.
- Users can create and manage multiple households.
- Household roles are enforced by the backend.
- Household data is isolated.
- Users can create and manage food inventory batches.
- Quantity changes generate consistent transaction records.
- Expiry Intelligence returns explainable results or Unknown.
- AI scan results require user confirmation.
- Manual inventory entry remains available.
- Planner suggestions do not silently modify inventory.
- Personal and household analytics are available.
- In-app and Android push notifications work.
- Android supports offline reading and queued writes.
- Synchronization is idempotent and handles conflicts.
- Critical security and recovery tests pass.

## 8. Release Blockers

The following issues must block production release:

- Cross-household data exposure.
- Unauthorized household operations.
- Insecure authentication or session handling.
- Inconsistent inventory quantities and transaction history.
- Duplicate inventory mutations during synchronization.
- AI-generated inventory records without user confirmation.
- Incorrect handling of Unknown expiry evaluations.
- Unrecoverable offline operations.
- Untested backup restoration.
- Critical privacy or security vulnerabilities.

## 9. Post-MVP Direction

After MVP validation, Freshly may expand through:

- Full Recipe Planner.
- Advanced meal planning.
- Shopping list integration.
- Food donation and redistribution.
- Better food recognition.
- Improved household insights.
- Advanced food-waste trend analysis.

Post-MVP features must be prioritized using user feedback, measurable product impact, and technical feasibility.

## 10. Scope Governance

Any proposed feature addition must be evaluated against:

1. The core Freshly problem.
2. MVP objectives.
3. Technical dependencies.
4. User value.
5. Development and maintenance cost.
6. Privacy and security implications.

A feature must not enter the MVP simply because it is technically possible.

This document is the source of truth for MVP implementation scope.