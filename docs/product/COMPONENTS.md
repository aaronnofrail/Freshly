# Component Specification — Freshly

## 1. General Principles

All components must follow the design tokens defined
in DESIGN_TOKEN.md.

Web and Flutter must implement components natively.

The implementations may differ technically, but their:
- Visual semantics.
- Interaction behavior.
- States.
- Accessibility expectations.

must remain consistent.

## 2. Core Components

### 2.1 Button

Variants:
- Primary.
- Secondary.
- Tertiary / Ghost.
- Destructive.

Sizes:
- Small.
- Medium.
- Large.

States:
- Default.
- Hover (web).
- Focus.
- Pressed.
- Disabled.
- Loading.

Rules:
- Use clear action labels.
- Avoid multiple competing primary buttons.
- Destructive actions must be clearly identified.
- Consequential destructive actions should require confirmation.

### 2.2 Text Field

Supported use cases:
- Text input.
- Search.
- Numeric input.
- Date input.
- Notes.

States:
- Default.
- Focused.
- Filled.
- Disabled.
- Invalid.
- Loading where applicable.

Rules:
- Labels must remain visible.
- Placeholder text is not a replacement for a label.
- Validation errors must explain how to correct the input.
- Numeric fields must communicate units where relevant.

### 2.3 Select and Picker

Use for:
- Food categories.
- Storage locations.
- Quantity units.
- Filters.
- Date types.

Rules:
- Show the selected value clearly.
- Support searchable options when lists become large.
- Use native mobile picker behavior where appropriate.

### 2.4 Card

Use for:
- Dashboard summaries.
- Inventory items.
- Recommendations.
- Analytics summaries.

Rules:
- Avoid excessive nested cards.
- Keep information hierarchy clear.
- Make interactive areas and actions unambiguous.

### 2.5 Badge and Status Label

Use for:
- Priority status.
- Inventory status.
- Transaction status.
- Notification status.

Rules:
- Always pair color with a readable label.
- Do not communicate status through color alone.
- Avoid using badges for ordinary metadata.

### 2.6 Navigation Item

Requirements:
- Accessible label.
- Active state.
- Focus state.
- Hover state on web.
- Selected state on mobile.

Primary navigation must not depend on icons alone.

### 2.7 Dialog and Bottom Sheet

Use for:
- Confirmation.
- Short focused forms.
- Contextual actions.
- Destructive operation warnings.

Rules:
- Keep content concise.
- Provide clear confirm and cancel actions.
- Restore focus appropriately on web.
- Respect mobile safe areas.

### 2.8 Toast and Inline Feedback

Use for:
- Successful saves.
- Failed requests.
- Inventory updates.
- Confirmation feedback.

Important errors must remain visible long enough
to be understood and acted upon.

### 2.9 Empty State

Every data-driven page must have a meaningful empty state.

An empty state should explain:
- Why there is no content.
- What the user can do next.
- Which action is relevant.

Avoid decorative empty states without guidance.

### 2.10 Loading State

Use skeletons where they improve perceived continuity.

Requirements:
- Avoid layout shifts where practical.
- Avoid indefinite loading indicators without context.
- Provide retry when an operation fails.

### 2.11 Error State

Requirements:
- Explain the problem in understandable language.
- Provide retry or a fallback where possible.
- Never expose stack traces or internal secrets.

## 3. Domain Components

### 3.1 Inventory Item Card / Row

Required information:
- Food name.
- Quantity and unit.
- Storage location where available.
- Package date where available.
- Estimated shelf-life where available.
- Priority label.
- Relevant actions.

Desktop:
- Table or structured grid.

Mobile:
- Readable card or compact list.

Long food names and quantities must not break the layout.

### 3.2 Priority Indicator

Must communicate:
- Priority label.
- Reason for prioritization.
- Supporting context.

Do not imply a definitive food-safety assessment.

Missing information must not be interpreted as low priority.

### 3.3 Date Information Block

Display separately:
- Package date.
- Package date type.
- Estimated shelf-life.
- Estimate context or source where available.

Never merge package date and estimated shelf-life
into one ambiguous date field.

### 3.4 Scan Result Field

Must display:
- Extracted candidate value.
- Whether the value is uncertain.
- User-editable content.
- Ability to remove incorrect values.

Extracted values must not be silently treated as confirmed.

### 3.5 Recommendation Card

Must show:
- Recommendation.
- Relevant inventory items.
- Short explanation.
- Available action.

Recommendations must not silently mutate inventory.

### 3.6 Analytics Metric and Chart

Must show:
- Metric name.
- Value.
- Unit.
- Date range.
- Data context.

Provide accessible text summaries for charts.

Distinguish recorded data from estimated values.

## 4. Component Quality Requirements

Every component must:
- Use shared tokens.
- Support relevant interaction states.
- Have accessible labels.
- Handle realistic content lengths.
- Work on the intended platform.
- Provide data-driven loading and error states.

Avoid creating duplicate components for the same purpose.