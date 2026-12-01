# Freshly — Database Migrations

> Database Schema Versioning and Migration Procedures

## 1. Purpose

This document defines how Freshly manages PostgreSQL schema changes.

All database schema changes must be version-controlled and executed through `golang-migrate`.

The migration system must support:

- Reproducible database setup.
- Version tracking.
- Controlled schema evolution.
- Development and staging environments.
- Production deployment.
- Migration rollback where safe.
- Database consistency across environments.

## 2. Migration Technology

| Component | Technology |
|---|---|
| Database | PostgreSQL |
| Migration tool | golang-migrate |
| Migration language | SQL |
| Migration location | `services/api/migrations/` |
| Database driver | pgx |
| Query generation | sqlc |

## 3. File Naming Convention

Every migration consists of two files:

```text
000001_create_extensions.up.sql
000001_create_extensions.down.sql
```

- `.up.sql`: applies the migration.
- `.down.sql`: reverses the migration when safe.

Migration numbers must be sequential and unique.

Applied migrations must never be edited or renumbered.

A correction must be introduced through a new migration.

## 4. Migration Order

The initial migration sequence is:

| Version | Migration | Purpose |
|---|---|---|
| 000001 | create_extensions | PostgreSQL extensions |
| 000002 | create_users | User accounts |
| 000003 | create_auth_tables | Authentication identities and sessions |
| 000004 | create_household_tables | Households and memberships |
| 000005 | create_catalog_tables | Food categories and units |
| 000006 | create_inventory_tables | Inventory and transactions |
| 000007 | create_expiry_tables | Shelf-life rules and evaluations |
| 000008 | create_scan_tables | AI scan jobs and results |
| 000009 | create_notification_tables | Notifications and device tokens |
| 000010 | create_activity_tables | Activity logs |
| 000011 | create_sync_tables | Offline synchronization |
| 000012 | create_background_tables | Outbox events and background jobs |
| 000013 | seed_food_categories_and_units | Versioned baseline food categories and measurement units |

The sequence above is the planned initial baseline. Add later migrations with the next unused version; do not renumber applied migrations.

## 5. Migration Rules

1. Every schema change requires a migration.
2. Never edit an already-applied migration.
3. Test migrations against an empty database.
4. Test rollback behavior where applicable.
5. Review destructive operations before deployment.
6. Use transactions for migration operations where supported.
7. Keep production data separate from development seed data.
8. Do not put credentials or secrets in migration files.
9. Coordinate application deployment with schema compatibility.
10. Record any manual recovery procedure for exceptional migrations.

## 6. Development Workflow

When introducing a schema change:

1. Update `../product/DATABASE_SCHEMA.md` and `../product/DATA_DOMAIN.md` when the domain behavior changes.
2. Create a new migration pair.
3. Run the migration locally.
4. Validate constraints and relationships.
5. Run backend tests.
6. Update relevant sqlc queries.
7. Regenerate sqlc code.
8. Review the migration diff.
9. Commit the migration and corresponding application changes.

## 7. Environment Strategy

Maintain separate databases for:

- Development.
- Testing.
- Staging.
- Production.

Never use production credentials in local development.

Migration execution must use environment-specific connection configuration.

## 8. Migration Commands

Install the migration CLI and configure the PostgreSQL driver.

Typical commands:

```bash
# Check migration version
migrate -path services/api/migrations \
  -database "$DATABASE_URL" version

# Apply all pending migrations
migrate -path services/api/migrations \
  -database "$DATABASE_URL" up

# Apply one migration
migrate -path services/api/migrations \
  -database "$DATABASE_URL" up 1

# Roll back one migration
migrate -path services/api/migrations \
  -database "$DATABASE_URL" down 1

# Check migration state
migrate -path services/api/migrations \
  -database "$DATABASE_URL" version
```

Never execute `down` against production without an explicit recovery plan and backup verification.

## 9. Migration Failure Handling

If a migration fails:

1. Stop further migration execution.
2. Inspect the database state.
3. Check the migration error.
4. Determine whether the migration partially applied.
5. Repair the database safely.
6. Use `force` only after verifying the actual schema state.
7. Rerun validation before proceeding.

Do not use `force` as a generic fix for migration errors.

## 10. CI/CD Integration

The CI pipeline should:

- Start a clean PostgreSQL instance.
- Apply all migrations.
- Verify migration version.
- Run integration tests.
- Validate database constraints.
- Test sqlc generation consistency.

Production deployment should use a controlled migration step before deploying code that requires the new schema.

## 11. Backup and Recovery

Before significant production schema changes:

- Verify the latest database backup.
- Confirm backup retention.
- Confirm restoration procedures.
- Review destructive migration operations.
- Prefer backward-compatible schema changes.

A migration rollback does not replace database backup and recovery.

## 12. Acceptance Criteria

- [ ] Migration files follow the naming convention.
- [ ] Every migration has an appropriate up/down pair.
- [ ] Migrations work on a clean database.
- [ ] Applied migrations are versioned.
- [ ] Development and production configurations are separated.
- [ ] CI validates migration execution.
- [ ] Destructive migrations have recovery procedures.
- [ ] sqlc remains synchronized with database queries.

---

**Document status:** Database migration specification  
**Migration tool:** golang-migrate  
**Database:** PostgreSQL  
**Migration language:** SQL