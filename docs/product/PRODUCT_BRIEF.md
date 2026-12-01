# Freshly — Product Brief

> **Smarter Food Management, Less Food Waste.**

## 1. Product Overview

**Freshly** is a household food management application designed to help individuals and households understand, organize, monitor, and make better use of their food inventory.

Freshly combines inventory management, explainable food intelligence, and consumption planning into one integrated platform.

The application helps users gain visibility into their available food, understand relevant date information, prioritize food that needs attention, and make informed consumption decisions.

Freshly aims to reduce avoidable household food waste through better inventory visibility and utilization.

## 2. Product Vision

To make household food management more visible, organized, intelligent, and sustainable.

Freshly envisions a future where households can understand what food they have, make informed decisions about what to consume, and minimize avoidable food waste.

## 3. Product Mission

- Simplify household food inventory management.
- Improve visibility into available food and its condition-related information.
- Provide explainable food expiry and consumption priorities.
- Support better household consumption decisions.
- Help households understand their food utilization and waste patterns.
- Encourage more responsible food management habits.

## 4. Core Problem

Households often struggle to understand, organize, and utilize the food they already own.

Food inventory is commonly recorded inconsistently or not recorded at all. Information about quantities, package dates, storage locations, and consumption is fragmented across household members.

As a result:

- Food is forgotten or overlooked.
- Existing supplies are not considered when purchasing new food.
- Package date information is difficult to track.
- Consumption decisions are poorly coordinated.
- Food may be discarded unnecessarily.
- Households lack visibility into their food waste patterns.

### Problem Statement

Households often experience difficulties in knowing, managing, and utilizing their available food supplies. Inconsistent inventory records, unorganized date information, and limited coordination among household members can cause food to be forgotten, purchases to be repeated, and consumption to become poorly planned, increasing the potential for avoidable food waste.

## 5. Proposed Solution

Freshly provides an integrated platform that enables households to:

1. Record and organize food inventory.
2. Monitor quantities, storage locations, and relevant dates.
3. Use AI-assisted scanning to simplify food information entry.
4. Evaluate food-related dates through explainable deterministic rules.
5. Identify inventory that requires attention.
6. Receive consumption suggestions based on available inventory.
7. Record consumption and food waste.
8. Understand personal and household food management patterns.

Freshly combines automation with user confirmation to maintain control and data reliability.

## 6. Core Product Pillars

### 6.1 Smart Food Inventory

The foundation of Freshly.

Users can record, organize, and manage food supplies in a centralized household inventory.

Core capabilities:

- Manual food entry.
- Camera-assisted scanning.
- Food categories.
- Quantity and measurement units.
- Storage locations.
- Package date information.
- Estimated shelf-life information.
- Inventory search and filtering.
- Inventory transaction history.

### 6.2 Household Food Intelligence

The intelligence layer that helps users understand their inventory.

Freshly uses structured food information, reference-based rules, and AI-assisted information extraction to support better decisions.

Core capabilities:

- Food recognition assistance.
- Package information extraction.
- Date interpretation.
- Storage-aware shelf-life evaluation.
- Explainable priority classification.
- Evaluation history.
- Unknown outcomes when information is insufficient.

The deterministic rule engine is the final authority for expiry-related evaluation. AI assists with information extraction but does not independently determine final priority.

Freshly does not certify food safety or guarantee that food is safe or unsafe based solely on AI predictions or estimated dates.

### 6.3 Food Waste Prevention

The action and impact layer of Freshly.

Users can make better use of available supplies through consumption planning, transaction records, and household insights.

Core capabilities:

- Inventory-based consumption suggestions.
- Explicit consumption confirmation.
- Consumption history.
- Waste recording.
- Inventory utilization insights.
- Personal and household analytics.

Full recipe catalog and advanced meal planning are planned for a later phase.

## 7. Target Users

Freshly is designed for different household arrangements.

| User Segment | Typical Needs |
|---|---|
| Individuals living alone | Simple personal inventory management |
| Couples | Shared food organization |
| Families | Coordinated household inventory |
| Students and boarding-house residents | Managing limited food supplies |
| Shared households | Coordinating supplies among multiple members |

### Household Concept

A household is the unit of food management, not a specific family structure.

Freshly supports:

- Multiple households per user.
- Single-user households.
- Shared households.
- Owner and Member roles.
- Household-scoped inventory.
- Shared consumption and waste records.
- Personal and household analytics.

Each household's operational data must remain isolated from other households.

## 8. Core User Needs

Users need to:

1. Know what food they currently have.
2. Understand how much food is available.
3. Know where food is stored.
4. Track relevant package dates.
5. Understand which inventory requires attention.
6. Record consumption and waste.
7. Coordinate inventory with other household members.
8. Understand patterns in their food utilization.

## 9. Product Value Proposition

Freshly helps households move from fragmented food management to a centralized, understandable, and actionable inventory system.

### Functional Value

- Centralized food inventory.
- Simplified food entry.
- Explainable food date evaluation.
- Consumption suggestions.
- Shared household management.
- Inventory and waste analytics.

### Practical Value

- Better visibility into existing supplies.
- More informed consumption decisions.
- Better coordination among household members.
- Improved awareness of food utilization.
- Reduced likelihood of avoidable food waste.

## 10. Product Differentiation

Freshly combines several capabilities into one household-centered workflow:

| Capability | Role |
|---|---|
| Inventory Management | Records available food |
| AI-Assisted Scanning | Simplifies information entry |
| Expiry Intelligence | Evaluates relevant date information |
| Consumption Planner | Helps users decide what to prioritize |
| Household Collaboration | Coordinates shared inventory |
| Analytics | Shows utilization and waste patterns |

The differentiation is not merely the use of AI. It is the integration of reliable inventory data, explainable evaluation, and user-confirmed actions.

## 11. Platform Strategy

Freshly is developed for two platforms.

| Platform | Technology | Priority |
|---|---|---|
| Android | Flutter | First |
| Web | Next.js | Second |

Both platforms share:

- Backend APIs.
- Authentication and authorization rules.
- Household data model.
- Business logic.
- Design tokens.
- Core product behavior.

Platform-specific interactions are allowed where they improve usability.

## 12. MVP Definition

The MVP establishes the essential household food management workflow.

Included capabilities:

- Email/password and Google authentication.
- Multiple household management.
- Owner and Member roles.
- Smart Food Inventory.
- Manual and AI-assisted food entry.
- Inventory transaction history.
- Explainable Expiry Intelligence.
- Basic consumption Planner.
- Personal and household analytics.
- In-app and Android push notifications.
- Android offline reading and queued writes.

The complete Recipe Planner is deferred.

Refer to `MVP_SCOPE.md` for the authoritative feature boundaries and acceptance criteria.

## 13. Success Metrics

Freshly evaluates its effectiveness through measurable product usage and inventory outcomes.

### Inventory Metrics

- Number of recorded inventory batches.
- Inventory update frequency.
- Percentage of inventory with relevant date information.
- Active household inventory coverage.

### Consumption Metrics

- Recorded consumption events.
- Consumption frequency.
- Inventory utilization.
- Remaining inventory trends.

### Food Waste Metrics

- Recorded waste events.
- Recorded waste quantity or weight when available.
- Waste trends over comparable periods.
- Waste reasons.

### Household Engagement Metrics

- Active household members.
- Member participation.
- Shared inventory updates.
- Planner usage frequency.

### Measurement Principles

- Compare equivalent periods.
- Distinguish missing data from zero values.
- Avoid combining incompatible units.
- Do not infer actual waste reduction from application usage alone.
- Label incomplete or estimated information.
- Avoid presenting unverified improvements as proven impact.

## 14. Expected Impact

Freshly aims to contribute to more responsible household food utilization by improving inventory visibility, supporting informed consumption decisions, and helping households understand their food waste patterns.

Its most direct connection to the Sustainable Development Goals is through responsible food utilization and reducing avoidable food waste, supporting the broader ambition of SDG 2: Zero Hunger.

Freshly does not claim to directly solve hunger or food accessibility.

Future community partnerships may explore food surplus redistribution and donation capabilities.

## 15. Product Principles

All product decisions should follow these principles:

1. **Visibility First** — users must understand what they have.
2. **Explainability** — recommendations and evaluations must have understandable reasons.
3. **User Control** — AI suggestions require user confirmation.
4. **Data Reliability** — inventory and transaction records must remain consistent.
5. **Household Collaboration** — shared inventory must support multiple members.
6. **Privacy by Design** — household data must be properly isolated.
7. **Graceful Offline Experience** — Android users must retain access to cached data and queued operations.
8. **Measurable Impact** — product outcomes must be evaluated using reliable data.

## 16. Product Governance

This document defines the product identity, vision, mission, target users, and value proposition.

Detailed implementation requirements are maintained in their respective specifications:

- `MVP_SCOPE.md`
- `DESIGN.md`
- `TECHNICAL_ARCHITECTURE.md`
- `DATA_DOMAIN.md`
- `EXPIRY_INTELLIGENCE.md`
- `API_CONTRACT.md`
- `DATABASE_SCHEMA.md`
- `TECHNICAL_ARCHITECTURE.md` (offline synchronization section)

When implementation details conflict with the product's core principles, the relevant specifications must be reviewed before implementation.