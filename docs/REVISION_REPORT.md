# Freshly Documentation Revision Report

## Scope

This archive contains the revised Markdown documentation supplied in `Freshly.zip`.
The existing folder paths and document names are preserved, except that all references
are normalized to the existing canonical filename `DESIGN_TOKEN.md`.

## Cross-document revisions

- Aligned product, MVP, navigation, and execution documents around Android-first delivery
  with Web remaining in the MVP scope.
- Clarified that the Planner MVP covers inventory-based consumption recommendations;
  the full Recipe Planner, recipe catalog, custom recipes, and meal planning are deferred.
- Standardized inventory stock changes around the append-only `inventory_transactions`
  ledger. Consumption and waste are transaction types, not separate MVP persistence tables.
- Standardized inventory item statuses to `ACTIVE`, `DEPLETED`, and `ARCHIVED`.
- Clarified that stock quantity changes and ledger inserts are atomic and idempotent.
- Standardized the design token filename to `DESIGN_TOKEN.md`.
- Corrected documentation paths and references to files that are actually present.
- Aligned migration numbering with the initial seed-data migration.

## Important implementation note

`docs/product/DATABASE_SCHEMA.md` in the supplied archive was a revision/constraint patch,
not a complete table-by-table schema. It has been reframed as the binding database decisions
and constraints document without inventing missing table definitions. The complete SQL
schema still needs to be materialized through the initial migration files, using
`DATA_DOMAIN.md`, `DATABASE_SCHEMA.md`, and `DATABASE_MIGRATION.md` together.

No SQL migration files, application source code, or UML image files were generated or
modified in this documentation-only revision.
