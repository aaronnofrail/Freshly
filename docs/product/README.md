# Freshly

> Smarter Food Management, Less Food Waste.

Freshly is a household-focused food inventory management
application designed to help users track food items, understand
shelf-life information, reduce avoidable food waste, and make
better consumption decisions.

This repository documentation serves as the product, design,
architecture, and implementation reference for AI coding agents
and human developers.

---

## 1. Product Overview

Freshly helps households answer three important questions:

1. What food do we currently have?
2. Which food items need our attention?
3. What should we consume or prepare next?

The application combines:

- Smart food inventory management.
- Camera-assisted food and package recognition.
- OCR-based date extraction.
- Reference-based shelf-life estimation.
- Food consumption recommendations.
- Inventory-based consumption recommendations.
- Household food-waste analytics.
- Multi-member household collaboration.

Freshly is designed for both web and mobile platforms.

## 2. Agreed Product Decisions

The following decisions are established and must not be
changed without explicit product-owner approval.

### Product
- Target users: households.
- Input methods: camera and manual entry.
- Platforms: Android and Web; Android is the first implementation priority.
- Inventory: shared household inventory.
- Household model: multiple households per user.
- Planner: integrated into the product; full Recipe Planner is deferred from MVP.
- Analytics: accessible to all household members.

### Technology

| Layer | Technology |
|---|---|
| Web | Next.js + TypeScript |
| Web Styling | Tailwind CSS |
| Design Tokens | CSS Variables |
| Android | Flutter + Dart |
| Mobile Theme | ThemeData + ThemeExtension |
| Backend | Go + Chi |
| Backend Architecture | Modular Monolith |
| AI Service | Python + FastAPI (internal only) |
| Database | PostgreSQL |

### Design
- Visual direction: Contemporary Swiss Design × Soft Neo-Brutalist SaaS.
- Color direction: Botanical Intelligence.
- Shared visual identity across web and mobile.
- Native component implementation for each platform.
- `DESIGN.md` is the primary design reference.

## 3. Documentation Structure

The documentation is divided into the following files:

### Product Foundation
- `README.md`
- `PRODUCT_BRIEF.md`
- `OPEN_QUESTIONS.md`

### Design System
- `DESIGN.md`
- `DESIGN_TOKEN.md`
- `COMPONENTS.md`
- `ACCESSIBILITY.md`

### Information Architecture
- `IA.md`
- `NAVIGATION.md`
- `PAGE_INVENTORY.md`
- `USER_FLOWS.md`

### Engineering
- `TECHNICAL_ARCHITECTURE.md`
- `DATA_DOMAIN.md`
- `DATABASE_SCHEMA.md`
- `../database/DATABASE_MIGRATION.md`
- `API_CONTRACT.md`

### Execution
- `MVP_SCOPE.md`
- `AGENT_EXECUTION.md`

## 4. Source of Truth

AI agents must read all documentation before implementation.

When requirements conflict, use this priority:

1. `PRODUCT_BRIEF.md`
2. `IA.md`
3. `NAVIGATION.md`
4. `PAGE_INVENTORY.md`
5. `USER_FLOWS.md`
6. `DESIGN.md`
7. `DESIGN_TOKEN.md`
8. `ACCESSIBILITY.md`
9. `TECHNICAL_ARCHITECTURE.md`
10. `DATA_DOMAIN.md`
11. `DATABASE_SCHEMA.md`
12. `../database/DATABASE_MIGRATION.md`
13. `API_CONTRACT.md`
14. `MVP_SCOPE.md`
15. `AGENT_EXECUTION.md`

Explicit product-owner decisions in the conversation override
assumptions made by the agent.

## 5. Important Product Safety Principle

Freshly is NOT a food-safety certification tool.

The system must never claim that food is safe to consume based
only on:
- AI recognition.
- OCR results.
- An image.
- Estimated shelf-life.
- A prediction model.

The system must distinguish:
- Printed package dates.
- User-confirmed information.
- Reference-based estimates.
- AI-extracted candidate values.

Users must be able to review and correct AI-generated data.

## 6. Instructions for AI Agents

Before implementation:

1. Inspect the existing repository.
2. Understand the current project structure.
3. Identify existing implementations.
4. Read all documentation.
5. Identify conflicts and missing information.
6. Produce an implementation plan.
7. Explain assumptions before making significant decisions.

Do not blindly scaffold a new project or overwrite existing code.

Implement the application incrementally and verify each milestone.

## 7. Expected Outcome

The goal is a functional, maintainable, and consistent
cross-platform application.

The implementation must prioritize:
- Correct business logic.
- Reliable household data isolation.
- Usable inventory workflows.
- Transparent AI assistance.
- Consistent design.
- Accessible interfaces.
- Maintainable architecture.