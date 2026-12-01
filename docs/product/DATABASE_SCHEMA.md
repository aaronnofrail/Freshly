# Freshly — Database Schema Decisions and Constraints

> Binding schema decisions for implementation and SQL migration design.

## 1. Purpose

This document records the authoritative database decisions and integrity constraints for Freshly. It complements `DATA_DOMAIN.md`, which defines domain entities and behavior, and `../database/DATABASE_MIGRATION.md`, which defines migration procedures.

This file is not a complete executable SQL schema. Table and column definitions must be implemented from the domain model and these constraints, then validated through migrations and integration tests.

This revision incorporates the final decision that `inventory_transactions` is the single source of truth for inventory stock changes, consumption, and food waste.

## 2. Final Decisions

| Area | Decision |
|---|---|
| Database | PostgreSQL |
| Primary identifiers | UUID |
| Database access | pgx + sqlc |
| Migration tool | golang-migrate |
| Inventory transaction ledger | `inventory_transactions` |
| Consumption records | Represented by `CONSUMED` transactions |
| Waste records | Represented by `WASTED` transactions |
| Separate consumption table | Not used in MVP |
| Separate waste table | Not used in MVP |
| Transaction history | Append-only |
| Stock update | Atomic database transaction |
| Unknown package date type | `UNKNOWN` |
| Empty inventory status | `DEPLETED` |

## 3. Naming and Email Normalization

### 3.1 Household Membership

The physical database table remains:

`household_members`

The domain-level entity may be named `HouseholdMembership` in UML and application code.

Mapping:

| Domain / UML | PostgreSQL |
|---|---|
| HouseholdMembership | household_members |

Do not create a second table named `household_memberships`.

### 3.2 Email Uniqueness

The `users.email` column must contain a normalized email address.

Normalization must happen before insertion and before uniqueness validation.

Use:

- `email NOT NULL`
- `UNIQUE(email)`

Do not create an additional `LOWER(email)` unique index when all write paths guarantee canonical lowercase storage.

## 4. Household Membership Constraint Revision

Keep the unique constraint:

`UNIQUE (household_id, user_id)`

This design stores one membership row per user-household pair. Rejoining a household updates the existing membership status rather than creating another membership-history row.

Remove the proposed partial unique index for active membership because it is redundant under this design.

The application must enforce that every active household has at least one active Owner.

Owner transfer, Owner removal, and household archival must be handled transactionally.

## 5. Inventory Item Revision

Replace the inventory status values with:

- `ACTIVE`
- `DEPLETED`
- `ARCHIVED`

`CONSUMED` and `WASTED` are transaction types, not inventory item statuses.

A zero-quantity item must have `DEPLETED` status after a completed stock transaction.

An item with positive quantity must not be marked `DEPLETED`.

The backend must enforce these state transitions.

### 5.1 Package Date Type

Keep `package_date_type NOT NULL`.

Allowed values:

- `EXPIRATION`
- `BEST_BEFORE`
- `USE_BY`
- `PRODUCTION`
- `PACKED_ON`
- `UNKNOWN`

When the package date type is unavailable or unclear, store `UNKNOWN`, not SQL NULL.

A missing package date remains represented by `package_date = NULL`.

## 6. Inventory Transaction Ledger

`inventory_transactions` is the only persistent ledger for inventory stock changes.

It records:

- Initial stock.
- Restocking.
- Consumption.
- Food waste.
- Stock adjustments.

Do not create `consumption_records` or `waste_records` tables in the MVP.

### 6.1 Transaction Types

- `INITIAL_STOCK`
- `CONSUMED`
- `WASTED`
- `ADJUSTED`
- `RESTOCKED`

### 6.2 Quantity Sign Convention

| Transaction Type | quantity_delta |
|---|---|
| INITIAL_STOCK | Positive |
| RESTOCKED | Positive |
| CONSUMED | Negative |
| WASTED | Negative |
| ADJUSTED | Positive or negative |

Required constraints:

- `quantity_before >= 0`
- `quantity_after >= 0`
- `quantity_delta <> 0`
- `quantity_before + quantity_delta = quantity_after`

Additional transaction-specific validation:

- `INITIAL_STOCK` must increase stock.
- `RESTOCKED` must increase stock.
- `CONSUMED` must decrease stock.
- `WASTED` must decrease stock.
- `ADJUSTED` may increase or decrease stock.
- A transaction must never produce negative stock.

### 6.3 Waste Reasons

For `WASTED`, allowed reasons are:

- `EXPIRED`
- `QUALITY_DETERIORATION`
- `LEFTOVER`
- `DAMAGED`
- `OTHER`
- `UNKNOWN`

For other transaction types, `reason` may be NULL unless a documented transaction-specific reason is defined.

Additional context may be stored in `metadata`.

### 6.4 Atomic Stock Updates

Updating inventory quantity and inserting the corresponding transaction must occur within the same PostgreSQL transaction.

Required logical workflow:

1. Begin database transaction.
2. Lock the target inventory item using `SELECT ... FOR UPDATE`, or use an equivalent concurrency-safe strategy.
3. Validate household ownership and active membership authorization.
4. Check the idempotency key.
5. Validate the requested transaction type and quantity.
6. Calculate the new stock quantity.
7. Update `inventory_items.quantity`, `status`, `version`, and `updated_at`.
8. Insert the corresponding `inventory_transactions` row.
9. Insert an outbox event when an asynchronous event is required.
10. Commit the database transaction.

If any required operation fails, roll back the entire transaction.

Creating an inventory item and its `INITIAL_STOCK` transaction must also be atomic.

### 6.5 Idempotency

Keep:

`UNIQUE (household_id, idempotency_key)`

The backend must return the existing operation result when the same idempotency key is retried.

A retry must not apply the stock change twice.

### 6.6 Append-only History

Transaction rows must not be edited or deleted through ordinary application operations.

Corrections must create a new `ADJUSTED` transaction with an appropriate reason and metadata.

The ledger is the historical record of stock changes.

### 6.7 Consumption and Waste History

Consumption history is queried from:

`inventory_transactions WHERE transaction_type = 'CONSUMED'`

Waste history is queried from:

`inventory_transactions WHERE transaction_type = 'WASTED'`

Analytics must aggregate these transaction records rather than maintaining duplicate consumption and waste data.

`ConsumptionRecord` and `WasteRecord` may be used as API response models or application read models, but they are not persistent database entities in the MVP.

## 7. Expiry Rule Constraints

For `shelf_life_rules`:

- `duration_value` must be positive when supplied.
- `duration_unit` must be supplied when `duration_value` is supplied.
- `duration_unit` must be NULL when `duration_value` is NULL.
- Duration units must belong to a documented supported set.
- A rule must identify at least one applicable food reference.
- A rule must have sufficient source and applicability information before it can be used.
- Rule versions must be retained.
- Historical evaluations must preserve the exact rule version used.

Do not average conflicting shelf-life references.

An unavailable or inapplicable rule must result in `UNKNOWN`, not an invented duration.

## 8. Seed Data Strategy

Food categories and measurement units require initial seed data.

Seed data must be version-controlled through database migrations.

Recommended migration:

`000013_seed_food_categories_and_units`

Seed data requirements:

- Measurement unit codes must be deterministic.
- Food category slugs must be unique.
- Seed operations must be safe to execute in a clean database.
- Seed migrations must not overwrite user-created data.
- Updates to existing seed definitions must be explicit and version-controlled.
- Down migrations must not silently delete seed records that are already referenced by application data.

Initial measurement units include:

| Code | Name | Dimension |
|---|---|---|
| g | Gram | MASS |
| kg | Kilogram | MASS |
| ml | Milliliter | VOLUME |
| L | Liter | VOLUME |
| piece | Piece | COUNT |
| pack | Pack | PACKAGE |

Only explicitly compatible units may be converted.

## 9. Index Strategy

The following is the replacement index strategy. Unique constraints and primary keys already create supporting indexes; do not create redundant indexes for the same key.

### 9.1 Authentication

- Unique index on `users(email)` through its unique constraint.
- Unique partial index on `auth_identities(provider, provider_subject)` where `provider_subject IS NOT NULL`.
- Unique index on `auth_identities(user_id, provider)`.
- Index on `user_sessions(user_id, expires_at)`.
- Unique index on `user_sessions(refresh_token_hash)`.
- Index on `email_verification_tokens(user_id, expires_at)`.
- Index on `password_reset_tokens(user_id, expires_at)`.

### 9.2 Household

- Index on `household_members(user_id, status)`.
- Index on `household_members(household_id, status)`.
- Index on `household_invitations(household_id, status)`.
- Index on `household_invitations(invited_email, status)`.
- Unique index on `household_members(household_id, user_id)` through its unique constraint.

### 9.3 Food Catalog

- Index on `food_categories(parent_id)`.
- Unique index on `food_categories(slug)` through its unique constraint.
- Index on `food_products(category_id, status)`.
- Index on `food_products(name)`.
- Index on `food_products(default_unit_code)`.

### 9.4 Inventory

- Index on `storage_locations(household_id, archived_at)`.
- Index on `inventory_items(household_id, status)`.
- Index on `inventory_items(household_id, category_id)`.
- Index on `inventory_items(household_id, updated_at)`.
- Index on `inventory_items(storage_location_id, household_id)`.
- Index on `inventory_items(food_product_id)`.
- Index on `inventory_transactions(household_id, created_at DESC)`.
- Index on `inventory_transactions(inventory_item_id, created_at DESC)`.
- Index on `inventory_transactions(household_id, transaction_type, created_at DESC)`.

### 9.5 Expiry Intelligence

- Index on `shelf_life_rules(food_product_id, is_active)`.
- Index on `shelf_life_rules(category_id, is_active)`.
- Index on `shelf_life_rules(effective_from, effective_until)`.
- Index on `expiry_evaluations(household_id, evaluated_at DESC)`.
- Index on `expiry_evaluations(inventory_item_id, evaluated_at DESC)`.
- Index on `expiry_evaluations(household_id, priority, evaluated_at DESC)`.

### 9.6 AI Scanning

- Index on `scan_jobs(household_id, created_at DESC)`.
- Index on `scan_jobs(requested_by, created_at DESC)`.
- Index on `scan_jobs(status, created_at)`.
- Index on `scan_results(scan_job_id)`.

### 9.7 Notifications

- Index on `notifications(user_id, created_at DESC)`.
- Index on `notifications(user_id, read_at, created_at DESC)`.
- Index on `notifications(household_id, created_at DESC)`.
- Unique partial index on `notifications(user_id, deduplication_key)` where `deduplication_key IS NOT NULL`.
- Unique index on `notification_preferences(user_id)`.
- Index on `device_tokens(user_id, revoked_at)`.

### 9.8 Activity

- Index on `activity_logs(household_id, created_at DESC)`.
- Index on `activity_logs(actor_user_id, created_at DESC)`.
- Index on `activity_logs(entity_type, entity_id, created_at DESC)`.

### 9.9 Synchronization

- Index on `sync_devices(user_id, revoked_at)`.
- Unique index on `sync_operations(device_id, idempotency_key)`.
- Index on `sync_operations(user_id, status, created_at)`.
- Index on `sync_operations(household_id, status, created_at)`.

### 9.10 Background Processing

- Index on `outbox_events(status, available_at)`.
- Index on `outbox_events(aggregate_type, aggregate_id)`.
- Index on `background_jobs(status, available_at)`.
- Index on `background_jobs(job_type, status)`.

### 9.11 Index Implementation Rules

- Index names must follow `idx_<table>_<columns>`.
- Unique constraints must follow `uq_<table>_<columns>` where explicitly named.
- Check constraints must follow `chk_<table>_<description>`.
- Avoid duplicate indexes already provided by primary keys or unique constraints.
- Validate indexes against actual application query patterns.
- Use partial indexes only when their predicate matches a real query pattern.
- Do not add speculative indexes without a query or access-pattern justification.

## 10. UML and Application Mapping

The database uses `inventory_transactions` as the persistent ledger.

The following conceptual mapping applies:

| Concept | Persistent representation |
|---|---|
| InventoryItem | `inventory_items` |
| InventoryTransaction | `inventory_transactions` |
| ConsumptionRecord | Filtered transaction read model |
| WasteRecord | Filtered transaction read model |

No separate persistent `consumption_records` or `waste_records` tables are created for the MVP.

## 11. Database Integrity Requirements

Before the schema is considered implementation-ready, verify:

- Every foreign key references an existing primary or unique key.
- Household-owned records cannot reference another household's inventory or storage location.
- All required composite foreign keys are implemented.
- All status and transaction types have explicit allowed values.
- All quantity constraints are implemented.
- All required indexes are present.
- All timestamps use `TIMESTAMPTZ`.
- Date-only values use `DATE`.
- All JSONB fields have documented structures and validation responsibilities.
- Stock updates are concurrency-safe and atomic.
- Idempotency is enforced.
- Append-only transaction and evaluation history is protected.
- Seed data is version-controlled.
- Database migrations reproduce the schema from an empty database.

## 12. Implementation Gate

`DATABASE_SCHEMA.md` may be considered final only after:

1. All original sections are retained or deliberately revised.
2. This revision is incorporated.
3. The complete Index Strategy is present.
4. The UML and database mappings are consistent.
5. API contracts agree with the schema.
6. `../database/DATABASE_MIGRATION.md` agrees with the final schema.
7. SQL migrations pass clean-database and integration tests.
