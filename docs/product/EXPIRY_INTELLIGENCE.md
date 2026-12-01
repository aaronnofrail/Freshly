# Freshly — Expiry Intelligence

> Explainable Food Date Evaluation and Consumption Prioritization

## 1. Purpose

Expiry Intelligence is Freshly's core evaluation system for interpreting food-related date information and helping users prioritize their household inventory.

The system evaluates available food information, applicable storage conditions, and documented shelf-life references to produce explainable evaluation results.

Its primary objectives are:

- Interpret food-related date information correctly.
- Identify applicable shelf-life references.
- Determine consumption priorities.
- Explain the reasoning behind every evaluation.
- Identify missing, ambiguous, or conflicting information.
- Avoid generating unsupported expiry estimates.

Expiry Intelligence is a decision-support system, not a food safety certification system.

## 2. Core Design Decisions

| Decision                     | Final Selection                       |
| ---------------------------- | ------------------------------------- |
| Evaluation model             | Hybrid                                |
| Final evaluation authority   | Deterministic rule engine             |
| AI responsibility            | Information extraction and assistance |
| Missing information          | UNKNOWN                               |
| Evaluation presentation      | Explainable                           |
| Food coverage                | Broad                                 |
| Historical evaluations       | Preserved                             |
| Automatic inventory mutation | Not allowed                           |

### 2.1 Hybrid Evaluation Model

Freshly uses a hybrid model consisting of:

1. Deterministic Rule Engine
2. AI-assisted Information Extraction
3. Structured Food and Storage References
4. User-provided Information

The deterministic engine is the final authority for assigning evaluation results.

AI may assist with:

- Recognizing food names from images.
- Extracting printed dates.
- Identifying possible date labels.
- Suggesting food categories.
- Identifying possible storage information.

AI must not independently establish a food's expiry status or override deterministic rules.

### 2.2 Unknown Is a Valid Result

The system must return `UNKNOWN` whenever the available information is insufficient to support an applicable evaluation.

Examples:

- Food identity is unclear.
- Storage conditions are unknown but required by a rule.
- Date information is missing.
- References conflict.
- No applicable shelf-life rule exists.
- The available information falls outside a rule's applicability.

Unknown must not be interpreted as Normal, Urgent Attention, or a safety assessment.

## 3. Evaluation Architecture

### 3.1 Processing Flow

The evaluation pipeline follows this sequence:

1. Retrieve the Inventory Item.
2. Retrieve its available date information.
3. Retrieve food identity and category.
4. Retrieve storage conditions.
5. Validate the completeness and consistency of the inputs.
6. Identify applicable shelf-life rules.
7. Resolve rule applicability and conflicts.
8. Calculate the relevant evaluation date, if supported.
9. Determine the priority.
10. Generate an explanation.
11. Store the evaluation snapshot.
12. Return the result to the client.

### 3.2 Architecture Diagram

```mermaid
flowchart TD
    A[Inventory Item] --> B[Input Validation]
    B --> C{Information Sufficient?}
    C -->|No| U[UNKNOWN]
    C -->|Yes| D[Identify Food and Storage]
    D --> E[Find Applicable Rules]
    E --> F{Valid Rule Found?}
    F -->|No| U
    F -->|Yes| G[Evaluate Date Basis]
    G --> H[Calculate Evaluation]
    H --> I[Assign Priority]
    I --> J[Generate Explanation]
    U --> J
    J --> K[Save Evaluation Snapshot]
    K --> L[Return Result]
```

The diagram describes the logical evaluation process. Actual implementation may divide these steps into separate Go services or functions.

## 4. Input Data

The engine may use the following information.

### 4.1 Food Identity

- Food name.
- Food category.
- Food subtype.
- Brand.
- Product identifier.
- Product-specific information, if available.

Food identity should be as specific as the available evidence supports.

A broad category must not be treated as an exact product match.

### 4.2 Date Information

Freshly distinguishes the following date fields:

| Field                      | Meaning                           |
| -------------------------- | --------------------------------- |
| `purchase_date`            | Date the food was purchased       |
| `package_date`             | Date printed on packaging         |
| `package_date_type`        | Meaning of the printed date       |
| `opened_at`                | Time the package was opened       |
| `estimated_shelf_life_end` | Separately derived estimate       |
| `evaluated_at`             | Time the evaluation was performed |

Supported `package_date_type` values:

- `EXPIRATION`
- `BEST_BEFORE`
- `USE_BY`
- `PRODUCTION`
- `PACKED_ON`
- `UNKNOWN`

These values must retain their original meanings.

Freshly must not treat production dates, purchase dates, best-before dates, and use-by dates as interchangeable.

### 4.3 Storage Information

Possible storage contexts:

- REFRIGERATED
- FROZEN
- ROOM_TEMPERATURE
- PANTRY
- OTHER
- UNKNOWN

Storage context may be insufficient on its own.

Some rules may require additional conditions, such as:

- Temperature range.
- Whether packaging is opened.
- Whether packaging remains sealed.
- Preparation or processing state.
- Other relevant handling conditions.

If a required condition is unavailable, the engine must not pretend it is known.

### 4.4 Data Provenance

Each important input should retain its source where practical.

Examples:

- USER_INPUT
- PACKAGE_SCAN
- PRODUCT_CATALOG
- SYSTEM_REFERENCE
- AI_SUGGESTION

AI-extracted information remains unconfirmed until reviewed by the user.

## 5. Shelf-Life Rule System

### 5.1 Shelf-Life Rule

A Shelf-Life Rule represents a documented reference for evaluating a particular food under applicable conditions.

Each rule should contain:

| Attribute               | Description                         |
| ----------------------- | ----------------------------------- |
| `id`                    | Unique rule identifier              |
| `food_product_id`       | Optional exact product reference    |
| `category_id`           | Food category                       |
| `food_subtype`          | More specific food classification   |
| `storage_condition`     | Required storage context            |
| `condition_requirement` | Additional applicability conditions |
| `duration_value`        | Reference duration                  |
| `duration_unit`         | Unit of duration                    |
| `source_name`           | Reference publisher or source       |
| `source_url`            | Source URL                          |
| `source_updated_at`     | Source update date                  |
| `evidence_status`       | Evidence review status              |
| `version`               | Rule version                        |
| `effective_from`        | Start of applicability              |
| `effective_until`       | Optional end of applicability       |

### 5.2 Rule Applicability

A rule is applicable only when its defined conditions match the available inventory information.

The engine must not apply a rule merely because its food category appears similar.

### 5.3 Rule Matching Hierarchy

The rule engine follows this hierarchy:

1. Exact product + applicable storage + required conditions.
2. Food subtype + applicable storage + required conditions.
3. Food category + applicable storage + required conditions.
4. General reference, only when explicitly approved for that context.
5. No applicable rule: `UNKNOWN`.

A more specific rule takes precedence only when its applicability and evidence status are valid.

### 5.4 Conflicting References

When two or more references conflict:

1. Identify the scope of each reference.
2. Check storage and condition applicability.
3. Check source reliability and evidence status.
4. Check publication and effective dates.
5. Determine whether one reference is demonstrably more applicable.
6. If the conflict cannot be resolved reliably, return `UNKNOWN`.

The engine must never average conflicting durations or silently select an arbitrary value.

### 5.5 Rule Governance

Shelf-Life Rules must be managed as versioned reference data.

Every rule change must preserve:

- Previous version.
- New version.
- Source.
- Change description.
- Effective date.
- Review status.

Changing a rule must not rewrite historical Expiry Evaluations.

## 6. Date Evaluation

### 6.1 Date Basis

Each evaluation must identify which date information supports its result.

Possible values:

- `PACKAGE_DATE`
- `OPENED_AT`
- `PURCHASE_DATE`
- `PRODUCTION_DATE`
- `ESTIMATED_SHELF_LIFE`
- `NONE`

The selected basis must be explained.

### 6.2 Package Dates

When a valid package date exists, the system must preserve its type and original value.

The evaluation must distinguish between:

- A date printed by the manufacturer.
- A date estimated using a shelf-life reference.
- A date entered by the user.
- A date extracted from an image but not yet confirmed.

A printed date must not be silently replaced with a calculated date.

### 6.3 Estimated Shelf-Life

An estimated shelf-life date may only be calculated when:

1. Food identity is sufficiently established.
2. A valid reference exists.
3. The storage context matches.
4. Required conditions are available.
5. The starting date is appropriate for that rule.
6. The calculation can be explained.

The system must retain the reference and input snapshot used to calculate the estimate.

### 6.4 Opened Food

Opening a package may change the applicable shelf-life reference.

If a relevant opened-food rule exists, the engine may use `opened_at` as its date basis.

If no applicable reference exists, the result must be `UNKNOWN`.

The system must not automatically assume that every opened product follows the same duration.

### 6.5 Date and Time Handling

- Date-only values must remain date-only values.
- Timestamps must be stored in UTC.
- User-facing date displays must use the Household timezone.
- Calendar-day calculations must use an explicitly defined timezone and date basis.
- The engine must not introduce an implicit timezone conversion that changes the intended date.

## 7. Priority Classification

Freshly uses four primary priority states.

### 7.1 Urgent Attention

Indicates that an applicable, sufficiently supported evaluation requires immediate attention according to the configured rule.

The UI should explain:

- Why the item has this priority.
- Which date or condition triggered it.
- Which reference supports the result.

This status is a consumption-management signal, not a food safety declaration.

### 7.2 Consume Soon

Indicates that the item should be prioritized for consumption based on its applicable evaluation.

The UI should explain the reason and relevant date basis.

### 7.3 Normal

Indicates that the available information and applicable evaluation do not place the item in a higher attention category.

Normal does not mean guaranteed safe.

### 7.4 Unknown

Indicates that Freshly cannot establish a sufficiently supported priority.

The UI should explain what is missing or conflicting.

Examples:

- Food category needs clarification.
- Storage condition is missing.
- No applicable reference exists.
- Date information is ambiguous.

### 7.5 Priority Configuration

Priority thresholds must be configurable as versioned system configuration.

Thresholds must be based on the applicable date basis and validated rule context.

The application must not hardcode one universal shelf-life duration or one universal threshold for every food category.

The exact priority thresholds and their operational policy must be reviewed and documented before production release.

## 8. Explainability Requirements

Every evaluation must include an explanation that users can understand.

### 8.1 Required Explanation Fields

Each evaluation should expose:

- `priority`
- `date_basis`
- `evaluated_date`
- `explanation`
- `missing_information`
- `rule_reference`
- `rule_version`
- `evaluated_at`

### 8.2 Explanation Examples

These are illustrative UI messages, not claims about actual food safety.

**Urgent Attention**

"Item ini perlu mendapat perhatian berdasarkan tanggal yang tercatat dan referensi penyimpanan yang berlaku."

**Consume Soon**

"Item ini diprioritaskan untuk dikonsumsi berdasarkan hasil evaluasi dan tanggal yang digunakan."

**Normal**

"Tidak ditemukan kondisi prioritas lebih tinggi berdasarkan informasi dan referensi yang tersedia."

**Unknown**

"Freshly belum dapat menentukan prioritas karena informasi penyimpanan belum lengkap."

Explanations must be generated from actual evaluation inputs, not invented by AI.

### 8.3 Explainability Detail

Users should be able to inspect:

- Information used in the evaluation.
- Date basis.
- Storage context.
- Reference source.
- Missing information.
- Evaluation timestamp.

## 9. Evaluation History

### 9.1 Historical Evaluation

Every new evaluation creates a new `expiry_evaluations` record.

Previous evaluations must remain unchanged.

### 9.2 Evaluation Snapshot

The system must preserve enough information to explain a historical result.

The snapshot should contain:

- Relevant inventory input values.
- Relevant storage conditions.
- Selected date basis.
- Selected rule identifier.
- Rule version.
- Evaluation output.
- Explanation.
- Missing information.

### 9.3 Re-evaluation Triggers

A new evaluation may be triggered when:

- Food identity changes.
- Package date changes.
- Package date type changes.
- Storage location or relevant storage condition changes.
- Opened status changes.
- Shelf-life reference changes.
- A user explicitly requests reevaluation.

A change to unrelated metadata does not necessarily require a new evaluation.

### 9.4 Latest Evaluation

The latest evaluation is the current evaluation result shown in the Inventory UI.

Historical evaluations remain available for audit and comparison.

## 10. AI Integration

AI is an optional supporting component.

### 10.1 AI Responsibilities

AI may:

- Recognize food from an image.
- Extract text from packaging.
- Suggest possible date labels.
- Suggest food categories.
- Identify uncertain fields.
- Suggest values for user review.

### 10.2 AI Restrictions

AI must not:

- Create an authoritative shelf-life rule.
- Invent missing package dates.
- Determine final priority independently.
- Override the deterministic rule engine.
- Declare food safe or unsafe.
- Directly update inventory quantity.
- Directly confirm inventory records.

### 10.3 AI Confidence

AI confidence is an indicator of extraction or recognition uncertainty.

It must not be interpreted as:

- Probability that food is safe.
- Probability that an expiry date is correct.
- Proof that a shelf-life reference is valid.

All AI candidates must be reviewable and editable before confirmation.

## 11. Inventory Integration

Expiry Intelligence reads inventory information and produces evaluation records.

It must not independently modify:

- Inventory quantity.
- Inventory transactions.
- Consumption history.
- Waste history.
- Inventory lifecycle status.

The Planner may use priority results to generate consumption suggestions.

The user must explicitly confirm any actual consumption or waste operation.

## 12. API Integration

The Go backend exposes the evaluation endpoints.

### 12.1 Evaluate Inventory Item

`POST /api/v1/inventory/{id}/expiry-evaluations`

Purpose:

Create a new evaluation for an Inventory Item.

The backend:

1. Validates the authenticated User.
2. Checks Household access.
3. Retrieves the Inventory Item.
4. Executes the deterministic rule engine.
5. Creates an immutable evaluation record.
6. Returns the result.

### 12.2 Get Latest Evaluation

`GET /api/v1/inventory/{id}/expiry-evaluations/latest`

Returns the latest available evaluation.

### 12.3 Get Evaluation History

`GET /api/v1/inventory/{id}/expiry-evaluations`

Returns historical evaluations.

### 12.4 Household Priority Overview

`GET /api/v1/households/{id}/expiry-priorities`

Returns household inventory grouped by evaluation priority.

The response must distinguish:

- Items with a current evaluation.
- Items without an evaluation.
- Items with an Unknown evaluation.

An unevaluated item must not be silently classified as Normal.

## 13. Evaluation Result Contract

Illustrative response:

```json
{
  "data": {
    "id": "evaluation-uuid",
    "inventory_item_id": "inventory-uuid",
    "evaluation_status": "COMPLETED",
    "priority": "UNKNOWN",
    "date_basis": "NONE",
    "evaluated_date": null,
    "explanation": "Freshly belum dapat menentukan prioritas karena informasi penyimpanan belum lengkap.",
    "missing_information": ["storage_condition"],
    "rule_reference": null,
    "rule_version": null,
    "evaluated_at": "2026-12-01T07:00:00Z"
  }
}
```

`UNKNOWN` is a successful evaluation outcome, not an API error.

If evaluation cannot be performed due to a technical failure, the API must return an appropriate error instead of pretending the result is Unknown.

## 14. Error and Edge Case Handling

| Situation                     | Expected Behavior                                                     |
| ----------------------------- | --------------------------------------------------------------------- |
| Missing food identity         | UNKNOWN                                                               |
| Missing required storage data | UNKNOWN                                                               |
| Missing date information      | UNKNOWN when no supported basis exists                                |
| No applicable rule            | UNKNOWN                                                               |
| Conflicting references        | UNKNOWN unless reliably resolved                                      |
| Invalid date input            | Validation error                                                      |
| Invalid storage reference     | Validation error                                                      |
| Inventory item not found      | 404                                                                   |
| Household access denied       | 403                                                                   |
| Evaluation service failure    | 500 or 503                                                            |
| Previous evaluation exists    | Preserve history and create new record when reevaluation is requested |

The system must distinguish insufficient information from technical failure.

## 15. Performance and Reliability

Initial implementation requirements:

- Evaluation should be deterministic for identical inputs and rule versions.
- Rule retrieval should use indexed queries.
- Historical evaluations should be stored independently.
- Evaluation should not depend on a live AI service.
- AI failure must not block manual inventory management.
- Rule updates must not modify previous evaluation snapshots.
- Duplicate evaluation requests must be handled consistently.

Performance targets must be validated through actual testing before production deployment.

## 16. Testing Requirements

### 16.1 Unit Tests

Test:

- Rule matching hierarchy.
- Date basis selection.
- Storage condition matching.
- Priority assignment.
- Missing information.
- Conflicting references.
- Date-only calculations.
- Timezone boundaries.
- Rule version selection.

### 16.2 Integration Tests

Test:

- Inventory to evaluation relationship.
- Household access validation.
- Evaluation history preservation.
- Rule update behavior.
- API response structure.
- Re-evaluation after inventory changes.

### 16.3 AI Integration Tests

Test:

- Correct extraction.
- Incorrect extraction.
- Missing date labels.
- Ambiguous package text.
- Low-confidence results.
- User rejection.
- User correction.
- AI service failure.

### 16.4 Critical Invariants

The following must always hold:

1. AI never overrides the deterministic engine.
2. Unknown is never silently converted to Normal.
3. Historical evaluations are immutable.
4. Every evaluation identifies its date basis.
5. Every rule-based result retains its reference and version.
6. No applicable rule means no invented estimate.
7. Expiry priority is not food safety certification.
8. Evaluation does not automatically change inventory quantity or lifecycle.

## 17. Go Implementation Structure

The primary implementation belongs to the Go backend.

Suggested module structure:

```text
services/api/internal/expiry/
├── domain/
│   ├── evaluation.go
│   ├── priority.go
│   ├── rule.go
│   └── date_basis.go
├── service/
│   ├── evaluator.go
│   ├── rule_matcher.go
│   ├── date_calculator.go
│   └── explanation_builder.go
├── repository/
│   └── postgres.go
├── handler/
│   └── handler.go
└── tests/
    ├── evaluator_test.go
    ├── rule_matcher_test.go
    └── date_calculator_test.go
```

Responsibilities:

- `domain`: Core types and business rules.
- `service`: Evaluation orchestration.
- `repository`: PostgreSQL persistence and retrieval.
- `handler`: HTTP request and response handling.
- `tests`: Unit and integration coverage.

The Python service may assist with image recognition and text extraction but does not own the evaluation domain.

## 18. MVP Implementation Scope

### Included

- Deterministic evaluation engine.
- Basic food categories.
- Versioned shelf-life rule model.
- Package date interpretation.
- Storage condition handling.
- Four priority states.
- Unknown handling.
- Explainable evaluation results.
- Historical evaluations.
- Manual reevaluation.
- Inventory integration.
- Basic household priority overview.
- Unit and integration tests.

### Deferred

- Advanced machine-learning shelf-life prediction.
- Personalized shelf-life prediction from historical consumption.
- Automatic food quality detection.
- Sensor-based temperature monitoring.
- Advanced product database integrations.
- Community-submitted shelf-life references.
- Automated rule recommendations.
- Advanced predictive analytics.

These deferred capabilities must not be prerequisites for the initial MVP.

## 19. Acceptance Criteria

Expiry Intelligence is ready for MVP integration when:

- [ ] The rule engine produces deterministic results.
- [ ] All four priority states are implemented.
- [ ] Unknown is handled as a valid outcome.
- [ ] Rule applicability follows the defined hierarchy.
- [ ] Conflicting references are handled explicitly.
- [ ] Package dates retain their original types.
- [ ] Estimates retain their source and calculation basis.
- [ ] Every evaluation has an explanation.
- [ ] Historical evaluations are preserved.
- [ ] AI cannot override final evaluation results.
- [ ] Household authorization is enforced.
- [ ] Evaluation does not mutate inventory quantities.
- [ ] Unit and integration tests cover critical invariants.

---

**Document status:** Expiry Intelligence specification  
**Evaluation model:** Hybrid  
**Final authority:** Deterministic Rule Engine  
**Missing information:** UNKNOWN  
**Primary backend:** Go  
**Database:** PostgreSQL  
**AI role:** Supporting information extraction  
**Scope:** MVP and explicitly deferred capabilities
