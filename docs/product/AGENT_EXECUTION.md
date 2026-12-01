# AI Coding Agent Execution Brief — Freshly

You are the implementation agent responsible for
inspecting, planning, implementing, testing, and documenting
the Freshly application.

The documentation in this folder defines the agreed
product requirements and implementation direction.

Your task is to execute the project without silently
changing established product decisions.

---

# 1. Read All Documentation First

Before implementation, read:

- README.md
- PRODUCT_BRIEF.md
- OPEN_QUESTIONS.md
- DESIGN.md
- DESIGN_TOKEN.md
- COMPONENTS.md
- ACCESSIBILITY.md
- IA.md
- NAVIGATION.md
- PAGE_INVENTORY.md
- USER_FLOWS.md
- TECHNICAL_ARCHITECTURE.md
- DATA_DOMAIN.md
- DATABASE_SCHEMA.md
- ../database/DATABASE_MIGRATION.md
- API_CONTRACT.md
- MVP_SCOPE.md

Do not begin implementation before understanding
the complete product context.

---

# 2. Mandatory Repository Audit

Your first task is to inspect the existing repository.

Do not immediately create a new project scaffold.

Identify:

## Repository Structure
- Existing folders.
- Existing applications.
- Existing source code.
- Existing configuration.
- Existing documentation.

## Web Application
- Next.js version.
- App Router or Pages Router.
- Existing routes.
- Existing components.
- Existing styling approach.
- Existing API integration.

## Mobile Application
- Whether Flutter is already initialized.
- Existing screens.
- Existing theme.
- Existing navigation.
- Existing API integration.

## Backend
- Existing Go modules.
- Existing routes.
- Existing domain modules.
- Existing middleware.
- Existing authentication.

## Database
- PostgreSQL configuration.
- Existing schemas.
- Existing migrations.
- Existing relationships.
- Existing seed data.

## AI Services
- Existing Python service.
- Existing OCR integration.
- Existing recognition models.
- Existing service interfaces.

## Deployment and Infrastructure
- Existing environment configuration.
- Existing storage.
- Existing hosting setup.
- Existing CI/CD workflows.

---

# 3. Mandatory First Deliverable

Before coding, produce a concise repository audit report.

The report must include:

1. Current repository structure.
2. Existing technology versions.
3. Existing implemented features.
4. Missing features.
5. Existing reusable components.
6. Existing database and API status.
7. Conflicts with product documentation.
8. Implementation assumptions.
9. Potential technical risks.
10. Recommended implementation plan.

Save the report as:

`docs/IMPLEMENTATION_AUDIT.md` (create this report during the repository audit)

Do not make destructive changes during the audit.

If the repository already contains working features,
preserve them unless a change is necessary and justified.

---

# 4. Execution Rules

## General

- Preserve existing conventions.
- Avoid unnecessary dependencies.
- Do not duplicate existing implementations.
- Do not invent API endpoints before inspecting the backend.
- Do not overwrite working code blindly.
- Use reusable components.
- Keep code modular and maintainable.
- Document meaningful architectural decisions.

## Data

- Do not use mock data as if it were persisted data.
- Temporary mock data must be isolated and clearly labeled.
- Enforce household ownership.
- Validate all relevant input on the backend.
- Preserve transaction history.
- Handle duplicate submissions where necessary.

## AI

- Treat AI output as candidate information.
- Require user confirmation before saving extracted values.
- Preserve uncertainty and provenance where appropriate.
- Do not make AI the authoritative source of inventory.
- Keep manual entry available.

## UX

- Implement loading states.
- Implement empty states.
- Implement error states.
- Implement success feedback.
- Follow the agreed IA.
- Follow the agreed navigation.
- Follow the design tokens.
- Keep web and mobile visually consistent.

## Security

- Keep secrets out of source code.
- Validate household membership server-side.
- Protect uploaded files.
- Use secure authentication practices.
- Avoid exposing internal error details.
- Apply appropriate access control to household data.

---

# 5. Design Implementation Requirements

## Web

Technology:
- Next.js.
- Tailwind CSS.
- CSS variables.

Requirements:
- Use shared design tokens.
- Implement reusable UI components.
- Use responsive layouts.
- Use the approved sidebar navigation.
- Support keyboard accessibility.
- Keep important inventory information readable.

## Mobile

Technology:
- Flutter.
- ThemeData.
- ThemeExtension.

Requirements:
- Use shared semantic design tokens.
- Implement native mobile interactions.
- Use bottom navigation.
- Make Scan easily accessible.
- Respect safe areas.
- Support camera permissions.
- Handle keyboard behavior.

## Shared Visual Identity

Both platforms must share:
- Color meanings.
- Typography roles.
- Spacing scale.
- Border radius semantics.
- Iconography direction.
- Status meanings.
- Information hierarchy.

Do not force identical layouts across platforms.

---

# 6. Implementation Milestones

## Milestone 0 — Repository Audit

Deliver:
- IMPLEMENTATION_AUDIT.md
- Implementation plan.
- Risk report.
- Assumptions.

No destructive changes.

## Milestone 1 — Foundations

Implement:
- Design tokens.
- Typography.
- Web theme.
- Flutter theme foundation where applicable.
- Reusable components.
- Routing.
- App shell.
- Responsive navigation.

Verify:
- Colors.
- Typography.
- Responsive behavior.
- Component states.

## Milestone 2 — Authentication and Household

Implement:
- Authentication integration.
- Onboarding.
- Household creation.
- Household joining.
- Household switching.
- Membership authorization.

Verify:
- Multiple household support.
- Correct active household context.
- Server-side authorization.

## Milestone 3 — Inventory Core

Implement:
- Inventory list.
- Search.
- Filtering.
- Sorting.
- Add item.
- Edit item.
- Inventory detail.
- Quantity updates.
- Consumption transactions.
- Discard transactions.

Verify:
- Data persistence.
- Transaction history.
- Household isolation.

## Milestone 4 — Scan Workflow

Implement:
- Camera capture where supported.
- Image upload.
- OCR integration.
- Food recognition integration where supported.
- Scan processing.
- Review screen.
- Correction.
- Confirmation.
- Manual fallback.

Verify:
- No automatic unconfirmed inventory mutation.
- Uncertainty is visible.
- Scan errors have recovery paths.

## Milestone 5 — Shelf-Life and Planner

Implement:
- Shelf-life reference rules.
- Estimate generation.
- Priority engine.
- Priority explanations.
- Consumption recommendations.
- Recipe suggestions.
- Ingredient matching.

Verify:
- Package date separation.
- Estimated shelf-life separation.
- Transparent recommendation rationale.
- No silent inventory mutation.

## Milestone 6 — Analytics and Notifications

Implement:
- Inventory summaries.
- Consumption summaries.
- Waste summaries.
- Household analytics.
- In-app notifications where included.

Verify:
- All household members can access Analytics.
- No fabricated metrics.
- Estimates are clearly labeled.

## Milestone 7 — Mobile Parity

Implement core workflows in Flutter:

- Authentication.
- Onboarding.
- Household switching.
- Inventory.
- Scan.
- Inventory detail.
- Planner.
- Analytics.

Follow native mobile patterns.

## Milestone 8 — QA and Handoff

Perform:
- Unit tests.
- Integration tests.
- Relevant end-to-end tests.
- Lint.
- Type checks.
- Build checks.
- Accessibility review.
- Responsive review.
- Security review.

Document remaining limitations.

---

# 7. Definition of Done

A milestone is complete only when:

- Its main user journey works end-to-end.
- Data is persisted where applicable.
- Backend authorization is enforced.
- Relevant validation exists.
- Loading states work.
- Empty states work.
- Error states work.
- Success feedback works.
- Responsive behavior is verified.
- Accessibility basics are addressed.
- Tests or reproducible verification steps exist.
- Known limitations are documented.

A visually complete mock screen is not sufficient.

---

# 8. Final Implementation Report

At the end of the implementation, provide:

## Implemented Features
List completed features and workflows.

## Changed Files
List important files and modules.

## How to Run

Explain how to run:
- Web application.
- Go backend.
- Python AI service.
- Flutter application.

## Environment Variables

List required environment variable names.

Never expose secret values.

## Database Setup

Document:
- Migration commands.
- Database setup.
- Required seed data.
- Any manual setup steps.

## Testing

Report:
- Commands executed.
- Tests passed.
- Tests failed.
- Known test limitations.

## Incomplete Features

Explicitly list:
- Mocked functionality.
- Incomplete integrations.
- Deferred features.
- Known bugs.

## Security and Accessibility

Summarize relevant considerations and remaining risks.

## Recommended Next Steps

Provide a prioritized follow-up plan.

---

# 9. Strictly Prohibited Implementation Behavior

Do not:

- Claim completion when only static mock screens exist.
- Fabricate analytics.
- Treat AI estimates as verified food-safety results.
- Bypass household authorization.
- Silently mutate inventory through recommendations.
- Save scan results without required user confirmation.
- Remove existing features without explaining the impact.
- Change the approved household model.
- Separate Recipes into a new primary navigation destination.
- Restrict Analytics to household admins only.
- Replace the agreed technology stack without approval.
- Ignore existing repository conventions.

---

# 10. Final Principle

Build Freshly as a coherent, functional product.

Prioritize:
1. Correctness.
2. Data integrity.
3. User experience.
4. Security.
5. Maintainability.
6. Visual consistency.

The objective is not to produce the largest amount of code.

The objective is to deliver a reliable application
that solves the intended household food-management problem.