# Freshly — Data Domain

> Smarter Food Management, Less Food Waste.

## 1. Purpose

This document defines the data domain of Freshly, including:

- Core business entities.
- Entity ownership and relationships.
- Household data boundaries.
- Inventory lifecycle.
- Quantity and transaction rules.
- Expiry evaluation history.
- AI-assisted scanning lifecycle.
- Notification and synchronization domains.

It serves as the conceptual reference for `DATABASE_SCHEMA.md`, database migrations, backend domain models, and API implementation.

This document defines what the data represents and how it behaves. Exact PostgreSQL column types, indexes, constraints, and SQL definitions are specified separately.

## 2. Domain Overview

Freshly organizes its data around six primary domains:

1. User and Authentication
2. Household and Membership
3. Food Catalog
4. Inventory Management
5. Expiry Intelligence
6. Supporting Operations

Supporting operations include AI scanning, notifications, analytics, activity history, and offline synchronization.

### 2.1 Core Domain Relationships

The primary relationship is:

- A User can belong to multiple Households.
- A Household has multiple Members.
- A Household owns its Inventory Items.
- Each Inventory Item represents one food batch.
- An Inventory Item can have multiple Inventory Transactions.
- An Inventory Item can have multiple Expiry Evaluations.
- An Inventory Item may reference a Food Product.
- A Household can have multiple Storage Locations.
- A User can create Scan Jobs for inventory entry.
- A Household can generate Notifications and Activity Logs.

All household operational data must be scoped to its owning Household.

## 3. User and Authentication Domain

### 3.1 User

Represents an individual Freshly account.

Responsibilities:

- Account identity.
- Profile information.
- Authentication association.
- Account status.
- Personal analytics context.

Core attributes:

| Attribute | Description |
|---|---|
| id | Unique user identifier |
| email | Account email |
| display_name | User's display name |
| avatar_url | Optional profile image |
| status | Account status |
| created_at | Account creation time |
| updated_at | Last update time |
| deleted_at | Optional account deactivation/deletion timestamp |

Email must be unique according to the authentication policy.

A User does not directly own household inventory. Inventory belongs to a Household.

### 3.2 Auth Identity

Represents an authentication method associated with a User.

Entity: `auth_identities`

Supported providers:

- EMAIL_PASSWORD
- GOOGLE

A User may associate multiple authentication identities, subject to account-linking and verification rules.

Authentication credentials must never be stored as plaintext.

### 3.3 User Session

Entity: `user_sessions`

Represents an authenticated session or refresh-token family.

Responsibilities:

- Session lifecycle.
- Token rotation.
- Logout and revocation.
- Device/session tracking.

Sessions must be revocable independently.

### 3.4 Authentication Support Entities

The following entities support authentication workflows:

- `email_verification_tokens`
- `password_reset_tokens`

These entities must have expiration and single-use semantics.

## 4. Household Domain

### 4.1 Household

Represents a shared food-management space.

A Household may represent:

- An individual living alone.
- A couple.
- A family.
- A student household.
- A shared residence.

Household is a data ownership boundary, not a family classification.

Entity: `households`

Core attributes:

| Attribute | Description |
|---|---|
| id | Unique household identifier |
| name | Household display name |
| timezone | Household timezone |
| created_by | User who created the household |
| status | Household status |
| created_at | Creation timestamp |
| updated_at | Last update timestamp |
| deleted_at | Optional archival/deletion timestamp |

Rules:

1. A User may own multiple Households.
2. A User may be a Member of multiple Households.
3. A Household must have at least one Owner.
4. A Household's operational data belongs to that Household.
5. Household timezone determines local date grouping and reminder scheduling.
6. Archiving a Household must not silently destroy its historical records.

### 4.2 Household Membership

Entity: `household_members`

Connects Users to Households.

Attributes:

- id
- household_id
- user_id
- role
- membership_status
- joined_at
- created_at
- updated_at

Supported roles:

- OWNER
- MEMBER

Rules:

- A User must have an active membership to access household data.
- A User must not access another Household's records without membership.
- A Household may have multiple Owners.
- Owner permissions are enforced by the backend.
- Membership changes must be recorded in the activity history where appropriate.

### 4.3 Household Invitation

Entity: `household_invitations`

Represents an invitation to join a Household.

Attributes:

- id
- household_id
- invited_email
- invited_by
- invitation_token_hash
- status
- expires_at
- accepted_at
- created_at

Invitation states:

- PENDING
- ACCEPTED
- REJECTED
- REVOKED
- EXPIRED

Only an Owner may issue or revoke invitations.

## 5. Food Catalog Domain

### 5.1 Food Category

Entity: `food_categories`

Provides a structured classification of food.

Examples:

- Dairy
- Meat
- Seafood
- Vegetables
- Fruits
- Grains
- Bakery
- Beverages
- Frozen Food
- Packaged Food
- Other

Categories support:

- Inventory filtering.
- Analytics grouping.
- Food identification.
- Expiry rule applicability.

Categories do not automatically imply a shelf-life rule.

### 5.2 Food Product

Entity: `food_products`

Represents a catalog entry for a known food product.

Attributes:

- id
- category_id
- name
- brand
- description
- default_unit_code
- metadata
- status

A Food Product is optional for an Inventory Item.

Users must be able to create custom inventory entries without selecting a catalog product.

A catalog entry must not be treated as proof of a product's storage condition or expiry date.

### 5.3 Measurement Unit

Entity: `measurement_units`

Represents standardized measurement units.

Examples:

- g
- kg
- ml
- L
- piece
- pack
- bottle
- box

Rules:

1. Quantity must be nonnegative.
2. Unit conversions are allowed only between compatible dimensions.
3. Weight and volume must not be converted without a valid density or conversion reference.
4. Package-based units must not be assumed equivalent to weight-based units.

## 6. Inventory Domain

Inventory is the central operational domain of Freshly.

### 6.1 Inventory Item

Entity: `inventory_items`

An Inventory Item represents a specific food batch or group of food with the same relevant dates and storage conditions.

It does not necessarily represent every unit of an identical product in a Household.

For example:

- Milk purchased on Monday and milk purchased on Friday are separate batches if their relevant dates differ.
- Two packages with different storage conditions should be represented separately.
- Multiple identical packages may be represented as one batch when their relevant properties are equivalent.

Core attributes:

| Attribute | Description |
|---|---|
| id | Unique inventory identifier |
| household_id | Owning Household |
| food_product_id | Optional catalog reference |
| name | Inventory display name |
| category_id | Food category |
| quantity | Current available quantity |
| unit_code | Measurement unit |
| storage_location_id | Optional storage location |
| purchase_date | Date purchased |
| package_date | Date printed on packaging |
| package_date_type | Meaning of package date |
| opened_at | Timestamp when opened |
| estimated_shelf_life_end | Optional estimated date derived from an applicable reference |
| notes | Additional user information |
| created_by | User who created the record |
| created_at | Creation timestamp |
| updated_at | Last update timestamp |
| version | Optimistic concurrency version |

Package date types:

- EXPIRATION
- BEST_BEFORE
- USE_BY
- PRODUCTION
- PACKED_ON
- UNKNOWN

Important distinctions:

- `package_date` is information recorded from the packaging.
- `estimated_shelf_life_end` is a separate derived estimate.
- `purchase_date` is not equivalent to a production date.
- `opened_at` is not equivalent to a package date.

Freshly must not silently replace one date type with another.

### 6.2 Inventory Ownership

Every Inventory Item belongs to exactly one Household.

The backend must verify:

- The requesting User is an active Household Member.
- The Inventory Item belongs to the requested Household.
- Any referenced Food Product and Storage Location are valid.
- The operation is permitted for the User's role.

A client-provided `household_id` must never be treated as sufficient authorization.

### 6.3 Storage Location

Entity: `storage_locations`

Represents a place where food is stored.

Examples:

- Refrigerator
- Freezer
- Pantry
- Kitchen Cabinet
- Other

Attributes:

- id
- household_id
- name
- storage_type
- created_at
- updated_at
- archived_at

Rules:

- Storage Locations belong to a Household.
- An Inventory Item may have no assigned location.
- An active Inventory Item has at most one active storage location.
- Storage changes must preserve the Inventory Item's identity and transaction history.

### 6.4 Inventory Transaction

Entity: `inventory_transactions`

Represents an immutable record of a quantity-related inventory event.

Every stock mutation must produce a corresponding transaction.

Attributes:

- id
- household_id
- inventory_item_id
- transaction_type
- quantity_delta
- quantity_before
- quantity_after
- reason
- actor_user_id
- idempotency_key
- created_at

Transaction types:

- INITIAL_STOCK
- CONSUMED
- WASTED
- ADJUSTED
- RESTOCKED

Waste reasons:

- EXPIRED
- QUALITY_DETERIORATION
- LEFTOVER
- DAMAGED
- OTHER
- UNKNOWN

Rules:

1. `quantity_delta` must be non-zero; positive and negative signs follow the transaction type convention.
2. A transaction records the actual change in stock.
3. `quantity_before`, `quantity_delta`, and `quantity_after` must be consistent.
4. Inventory quantity updates and transaction creation must happen atomically.
5. Transaction history must not be silently edited or deleted.
6. Corrections must use a new ADJUSTED transaction.
7. Repeated requests must be protected by idempotency keys.
8. The backend must validate available quantity before consumption or waste operations.

An Inventory Item with partial consumption or waste remains ACTIVE while its quantity is greater than zero; it becomes DEPLETED when the resulting quantity reaches zero.

### 6.5 Inventory Lifecycle

An Inventory Item may have the following lifecycle:

- ACTIVE
- DEPLETED
- ARCHIVED

Rules:

- ACTIVE: available inventory quantity is greater than zero.
- DEPLETED: available inventory quantity has reached zero through any valid stock transaction.
- ARCHIVED: item is intentionally removed from active inventory while preserving history.

Partial consumption and partial waste do not terminate the Inventory Item.

An item must not be marked DEPLETED merely because its estimated date has passed. Expiry priority and inventory lifecycle are separate concepts.

Expiry priority and inventory lifecycle are separate concepts.

## 7. Expiry Intelligence Domain

### 7.1 Shelf-Life Rule

Entity: `shelf_life_rules`

Represents a documented reference used by the deterministic expiry evaluation engine.

Attributes:

- id
- food_product_id
- category_id
- food_subtype
- storage_condition
- condition_requirement
- duration_value
- duration_unit
- source_name
- source_url
- source_updated_at
- evidence_status
- version
- effective_from
- effective_until
- created_at
- updated_at

A rule must identify its applicable food, storage context, and relevant conditions.

Rules must preserve their source and version.

Missing or conflicting references must not be silently resolved through arbitrary selection or averaging.

### 7.2 Expiry Evaluation

Entity: `expiry_evaluations`

Represents one evaluation of an Inventory Item using the information and rules available at that time.

Attributes:

- id
- household_id
- inventory_item_id
- evaluation_status
- priority
- date_basis
- evaluated_date
- explanation
- missing_information
- shelf_life_rule_id
- rule_version
- input_snapshot
- evaluated_at
- created_at

Supported priority states:

- URGENT_ATTENTION
- CONSUME_SOON
- NORMAL
- UNKNOWN

The evaluation must retain:

- The information used.
- The selected date basis.
- The applicable rule and version, if any.
- The reason for the result.
- Missing or ambiguous information.

Rules:

1. Every evaluation is a historical record.
2. New evaluations must not overwrite old evaluations.
3. A previous explanation must remain reproducible from its stored snapshot.
4. Unknown is a valid evaluation outcome.
5. A missing rule must not be replaced with an invented estimate.
6. Expiry priority must not be interpreted as a food safety certification.
7. The engine must not declare food safe or unsafe solely from an estimated date.

### 7.3 Evaluation Relationship

One Inventory Item may have multiple Expiry Evaluations.

The latest evaluation is used for current display, while previous evaluations remain available for history and auditing.

## 8. AI Scanning Domain

### 8.1 Scan Job

Entity: `scan_jobs`

Represents an asynchronous request to identify food or extract package information from an image.

Attributes:

- id
- household_id
- requested_by
- status
- image_object_key
- processing_started_at
- processing_completed_at
- expires_at
- error_code
- created_at
- updated_at

Scan states:

- QUEUED
- PROCESSING
- REVIEW_REQUIRED
- CONFIRMED
- REJECTED
- FAILED
- EXPIRED

### 8.2 Scan Result

Entity: `scan_results`

Stores candidate information returned by the AI service.

Attributes may include:

- id
- scan_job_id
- candidate_name
- candidate_category
- candidate_brand
- candidate_quantity
- candidate_unit
- candidate_package_date
- candidate_date_type
- confidence
- extracted_text
- processing_metadata
- created_at

AI results are suggestions only.

Rules:

1. AI must not create Inventory Items directly.
2. AI must not mutate Inventory Transactions.
3. AI must not determine final expiry priority.
4. The user must review candidates before confirmation.
5. Rejected candidates must not enter the active inventory.
6. Manual inventory entry must remain available when scanning fails.
7. AI processing must use only the authorized scan context.

### 8.3 Scan Confirmation

When the User confirms a candidate:

1. Go validates the scan job and Household membership.
2. Go validates the selected candidate.
3. The User may edit candidate information before confirmation.
4. Go creates an Inventory Item.
5. Go creates an INITIAL_STOCK transaction.
6. Both writes commit atomically.
7. The scan job becomes CONFIRMED.

Confirmation must be idempotent.

## 9. Planner Domain

### 9.1 Consumption Suggestions

The Planner MVP provides inventory-based consumption suggestions.

It uses:

- Current inventory.
- Expiry evaluation results.
- Available quantity.
- User-selected preferences, if available.

Suggestions must explain why an item is recommended.

### 9.2 Confirmation

A suggestion is not an inventory transaction.

The User must explicitly confirm an actual consumption operation before inventory quantity changes.

The Planner must not silently:

- Decrease inventory.
- Mark items as consumed.
- Mark items as wasted.
- Create shopping purchases.

### 9.3 Deferred Planner Entities

The following entities are reserved for a later implementation:

- `recipes`
- `recipe_ingredients`
- `meal_plans`
- `meal_plan_items`

The full Recipe Planner is not part of the initial MVP implementation.

## 10. Notification Domain

### 10.1 Notification

Entity: `notifications`

Represents an event or update presented to a User.

Attributes:

- id
- user_id
- household_id
- notification_type
- title
- message
- reference_type
- reference_id
- read_at
- deduplication_key
- created_at

Notification types may include:

- INVENTORY_ATTENTION
- EXPIRY_PRIORITY_CHANGED
- HOUSEHOLD_INVITATION
- SCAN_COMPLETED
- HOUSEHOLD_ACTIVITY
- ACCOUNT
- SYSTEM

### 10.2 Notification Preferences

Entity: `notification_preferences`

Stores a User's notification settings.

Preferences may include:

- Push enabled or disabled.
- Notification categories.
- Reminder preferences.
- Scheduling preferences.

### 10.3 Device Token

Entity: `device_tokens`

Stores push notification device registrations.

Tokens must be revocable and associated with the relevant User and device.

Invalid or revoked tokens must not be used for future delivery.

## 11. Analytics Domain

Analytics is derived from operational data rather than an independent source of inventory truth.

### 11.1 Personal Analytics

Personal analytics represents a User's own recorded activity.

It may include:

- Inventory records created by the User.
- Consumption transactions recorded by the User.
- Waste transactions recorded by the User.
- Activity within a selected Household.

### 11.2 Household Analytics

Household analytics represents aggregate activity within one Household.

It may include:

- Inventory distribution.
- Expiry priority distribution.
- Consumption records.
- Waste records.
- Historical trends.
- Household member participation.

### 11.3 Analytics Rules

1. Analytics must respect Household access boundaries.
2. Personal analytics must not expose other Households' private data.
3. Household analytics must be based on recorded data.
4. Missing records must not be interpreted as zero waste.
5. Incomplete data must be identified as incomplete.
6. Incompatible measurement units must not be aggregated without valid conversion.
7. Date grouping must use the Household timezone.
8. Analytics must not claim measured waste reduction without a valid baseline and sufficient data.

Analytics may initially be calculated directly from PostgreSQL queries. Aggregated tables or background processing may be introduced when justified by measured performance needs.

## 12. Activity Domain

### 12.1 Activity Log

Entity: `activity_logs`

Records meaningful events within a Household.

Examples:

- Inventory created.
- Inventory updated.
- Quantity consumed.
- Food recorded as wasted.
- Storage location changed.
- Member joined.
- Member removed.
- Household settings changed.

Attributes:

- id
- household_id
- actor_user_id
- activity_type
- entity_type
- entity_id
- metadata
- created_at

Activity Logs are historical records.

Sensitive authentication information must not be stored in activity metadata.

## 13. Offline Synchronization Domain

### 13.1 Sync Device

Entity: `sync_devices`

Represents a registered client installation participating in synchronization.

Attributes:

- id
- user_id
- device_identifier
- platform
- last_synced_at
- created_at
- revoked_at

### 13.2 Sync Operation

Entity: `sync_operations`

Represents a client operation waiting to be accepted or processed by the backend.

Attributes:

- id
- device_id
- user_id
- household_id
- operation_type
- entity_type
- entity_id
- payload
- idempotency_key
- base_version
- status
- server_result
- created_at
- processed_at

Operation states:

- PENDING
- SYNCING
- SYNCED
- CONFLICT
- FAILED

Rules:

1. Offline operations must be retry-safe.
2. Quantity changes must use explicit operations or deltas.
3. Absolute quantity adjustments require version validation.
4. The backend is the source of truth.
5. Conflicts must be visible to the User.
6. Pending operations must not be silently discarded.
7. The backend must validate permissions and business rules during synchronization.

### 13.3 Outbox Event

Entity: `outbox_events`

Stores events that must be delivered to background processing reliably.

Examples:

- Scan processing requested.
- Notification delivery requested.
- Analytics aggregation requested.
- Cleanup task requested.

Event processing must be idempotent.

## 14. Background Processing Domain

### 14.1 Background Job

Entity: `background_jobs`

Represents asynchronous work managed by the Go backend.

Attributes:

- id
- job_type
- payload
- status
- attempts
- available_at
- started_at
- completed_at
- last_error
- created_at
- updated_at

Jobs must support:

- Retry policies.
- Failure tracking.
- Idempotent processing.
- Delayed execution where needed.

The initial implementation uses PostgreSQL-backed job processing.

## 15. Data Ownership Matrix

| Entity | Ownership Scope | Primary Owner |
|---|---|---|
| users | Global account | User |
| auth_identities | Global account | User |
| user_sessions | User account | User |
| households | Household | Household |
| household_members | Household | Household |
| household_invitations | Household | Household |
| food_categories | Global catalog | System |
| food_products | Global catalog | System |
| measurement_units | Global catalog | System |
| inventory_items | Household | Household |
| storage_locations | Household | Household |
| inventory_transactions | Household | Household |
| shelf_life_rules | Global reference | System |
| expiry_evaluations | Household | Household |
| scan_jobs | Household | Household |
| scan_results | Household through scan job | Household |
| notifications | User and optional Household | User |
| notification_preferences | User | User |
| device_tokens | User | User |
| activity_logs | Household | Household |
| sync_devices | User | User |
| sync_operations | Household and User | Household |
| outbox_events | System | System |
| background_jobs | System | System |

Ownership scope does not replace authorization. Every request must still be checked against the authenticated User and the relevant resource.

## 16. Data Integrity and Consistency Rules

The following rules are mandatory:

1. Every operational inventory record belongs to exactly one Household.
2. Every Household operation requires backend membership validation.
3. Cross-household references must be rejected.
4. Inventory quantity cannot become negative.
5. Every stock mutation must create an immutable transaction.
6. Inventory updates and their transaction records must commit atomically.
7. Expiry evaluations must preserve historical snapshots.
8. AI candidates require explicit User confirmation.
9. Planner suggestions must not silently mutate inventory.
10. Offline operations must be idempotent and conflict-aware.
11. Archived records must retain necessary historical relationships.
12. User-facing dates must respect the Household timezone.
13. Unknown must remain a valid result when information is insufficient.
14. Derived analytics must not replace source operational records.

## 17. Deletion and Retention

### 17.1 Inventory

Inventory Items should be archived rather than hard-deleted when historical transactions or evaluations exist.

### 17.2 Transactions

Inventory Transactions are immutable historical records.

Corrections must be represented through additional transactions.

### 17.3 Scan Images

Scan images must follow the retention and deletion requirements documented in this domain's scan-image section and the technical architecture. Do not retain source images longer than required for the scan workflow.

The initial policy is:

- Successfully processed scan images: maximum 30 days.
- Failed scan images: maximum 7 days.
- Rejected candidate images: maximum 30 days.

Images may be deleted earlier when requested, subject to applicable operational and legal requirements.

### 17.4 Household

Household archival must preserve required historical records.

A Household must not be permanently removed while doing so would violate transaction history or other required integrity constraints.

### 17.5 User

Account deletion or deactivation must follow the account lifecycle and retention policy.

References required for valid historical records must be handled through an explicit anonymization or retention strategy rather than uncontrolled cascading deletion.

## 18. Deferred Domain Entities

The following entities are intentionally excluded from the initial MVP database implementation unless a confirmed requirement changes the scope:

- `recipes`
- `recipe_ingredients`
- `meal_plans`
- `meal_plan_items`
- `shopping_lists`
- `shopping_list_items`

Their future introduction must not require redesigning the core Household, Inventory, and Transaction domains.

## 19. Implementation Mapping

The Go backend should organize domain logic according to these boundaries:

| Domain | Go Module |
|---|---|
| User and Authentication | auth, users |
| Household | households |
| Food Catalog | catalog |
| Inventory | inventory |
| Expiry Intelligence | expiry |
| AI Scanning | scans |
| Planner | planner |
| Analytics | analytics |
| Notifications | notifications |
| Activity | activity |
| Synchronization | sync |
| Background Processing | jobs |

Domain rules must live in the Go backend.

The Python AI service is limited to AI processing and must not become the owner of Freshly's core business entities.

## 20. Relationship to Other Documents

This document must remain consistent with:

- `PRODUCT_BRIEF.md`
- `MVP_SCOPE.md`
- `TECHNICAL_ARCHITECTURE.md`
- `EXPIRY_INTELLIGENCE.md`
- `API_CONTRACT.md`

The next implementation references are `DATABASE_SCHEMA.md` for binding database constraints and `../database/DATABASE_MIGRATION.md` for migration procedures. This repository does not yet contain a full SQL schema; the initial migrations must define the tables from this domain model.

---

**Document status:** Domain model specification  
**Primary backend:** Go  
**Primary database:** PostgreSQL  
**Architecture:** Modular monolith  
**Scope:** Freshly MVP and explicitly deferred extensions

# Freshly — Data Domain Revision

> Revision Patch — Inventory Transaction Ledger

## 1. InventoryItem

`InventoryItem` represents a food batch stored within a household.

An inventory item contains:

- Food identity and category.
- Current quantity and measurement unit.
- Storage location.
- Relevant date information.
- Inventory status.
- Creation and update metadata.

### Inventory Status

Allowed values:

- `ACTIVE` — The item currently has available stock.
- `DEPLETED` — The item's available quantity has reached zero.
- `ARCHIVED` — The item is no longer actively managed.

`CONSUMED` and `WASTED` are not inventory statuses. They are transaction types recorded in `InventoryTransaction`.

## 2. InventoryTransaction

`InventoryTransaction` is the authoritative ledger for all inventory quantity changes.

Every stock mutation must produce a corresponding transaction.

### Transaction Types

- `INITIAL_STOCK` — Initial quantity when an inventory item is created.
- `RESTOCKED` — Additional quantity added.
- `CONSUMED` — Quantity used or consumed.
- `WASTED` — Quantity discarded or no longer usable.
- `ADJUSTED` — Manual correction of inventory quantity.

### Quantity Convention

- `INITIAL_STOCK`: positive quantity delta.
- `RESTOCKED`: positive quantity delta.
- `CONSUMED`: negative quantity delta.
- `WASTED`: negative quantity delta.
- `ADJUSTED`: positive or negative quantity delta.

Each transaction records the quantity before and after the operation.

The following invariant must hold:

`quantity_before + quantity_delta = quantity_after`

The resulting quantity must never be negative.

### Transaction Integrity

- Transactions are append-only.
- Existing transactions must not be silently edited or deleted.
- Corrections must create a new `ADJUSTED` transaction.
- Stock updates and transaction insertion must happen atomically.
- Each operation must support idempotency to prevent duplicate processing.

## 3. Consumption History

Consumption history is derived from `InventoryTransaction` records where:

`transaction_type = CONSUMED`

It is a read model, not a separate persistent domain entity.

## 4. Food Waste History

Food waste history is derived from `InventoryTransaction` records where:

`transaction_type = WASTED`

It is a read model, not a separate persistent domain entity.

Waste transactions may include a reason:

- `EXPIRED`
- `QUALITY_DETERIORATION`
- `LEFTOVER`
- `DAMAGED`
- `OTHER`
- `UNKNOWN`

## 5. Analytics

Consumption and waste analytics must be derived from the inventory transaction ledger.

The system must not maintain separate quantity histories that can contradict `InventoryTransaction`.

Analytics may provide:

- Total consumed quantity.
- Total wasted quantity.
- Consumption trends.
- Waste trends.
- Waste reasons distribution.
- Household and personal summaries.

## 6. Domain-to-Database Mapping

| Domain Concept | Database Table |
|---|---|
| User | `users` |
| Household | `households` |
| HouseholdMembership | `household_members` |
| FoodCategory | `food_categories` |
| FoodProduct | `food_products` |
| MeasurementUnit | `measurement_units` |
| StorageLocation | `storage_locations` |
| InventoryItem | `inventory_items` |
| InventoryTransaction | `inventory_transactions` |
| ShelfLifeRule | `shelf_life_rules` |
| ExpiryEvaluation | `expiry_evaluations` |
| ScanJob | `scan_jobs` |
| ScanResult | `scan_results` |

`ConsumptionRecord` and `WasteRecord` are query/read models derived from `InventoryTransaction`; they are not separate database tables.

## 7. Mandatory Domain Invariants

1. Every inventory quantity change must be represented by an `InventoryTransaction`.
2. The inventory item's current quantity must agree with its transaction history.
3. A completed stock operation must update the item and insert its transaction atomically.
4. A transaction must belong to the same household as its inventory item.
5. Consumption and waste history must be derived from the ledger.
6. Planner recommendations must not mutate inventory automatically.
7. Corrections must be recorded as new transactions.
8. Inventory quantity must never become negative.