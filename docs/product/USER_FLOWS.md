# User Flows — Freshly

This document defines the primary end-to-end user journeys.

The implementation must support complete workflows,
not merely disconnected UI screens.

---

# Flow 1. First-Time User Onboarding

## Journey

1. Visitor opens Landing Page.
2. Selects Register.
3. Creates an account.
4. Completes authentication.
5. Enters Onboarding.
6. Chooses one of:
   - Create a household.
   - Join an existing household.
7. Completes household preferences where applicable.
8. Finishes onboarding.
9. Reaches Dashboard.

## Acceptance Criteria

- Registration works.
- Authentication state is maintained appropriately.
- User can create a household.
- User can join an existing household.
- User can use the application without granting camera access.
- Active household is clear after onboarding.
- Empty inventory provides a useful next action.

---

# Flow 2. Add Food Manually

## Journey

1. User opens Inventory or Dashboard.
2. Selects Add Item.
3. Chooses Manual Entry.
4. Enters food name.
5. Enters quantity and unit.
6. Optionally enters:
   - Category.
   - Storage location.
   - Purchase date.
   - Package date.
   - Package date type.
   - Notes.
7. Reviews the information.
8. Selects Save.
9. Application persists the item.
10. Application shows confirmation.
11. User can open Inventory Detail.

## Acceptance Criteria

- Required fields are validated.
- Optional fields do not unnecessarily block saving.
- Item belongs to the active household.
- User receives success or error feedback.
- Duplicate submissions are handled appropriately.
- The item appears in Inventory after successful persistence.

---

# Flow 3. Add Food with Camera Assistance

## Journey

1. User opens Scan.
2. Application explains camera access where necessary.
3. User grants permission or chooses image upload.
4. User captures or selects an image.
5. Application processes the image.
6. OCR extracts candidate text.
7. Recognition service may suggest candidate food information.
8. Application displays candidate results.
9. User reviews and corrects the information.
10. User confirms the result.
11. Application saves the item.
12. User can open Inventory Detail.

## Acceptance Criteria

- Camera permission denial does not block manual entry.
- Image upload is available where supported.
- Scan output is not saved without user confirmation.
- Uncertain values are clearly identified.
- Incorrect values can be edited or removed.
- Package date and estimated shelf-life remain separate.
- No food-safety guarantee is generated.

---

# Flow 4. Review and Update Inventory

## Journey

1. User opens Inventory.
2. Searches, filters, or sorts the item list.
3. Selects an inventory item.
4. Opens Inventory Detail.
5. Reviews:
   - Food information.
   - Quantity.
   - Storage location.
   - Date information.
   - Priority explanation.
   - Transaction history.
6. Selects an action:
   - Edit.
   - Update quantity.
   - Record consumption.
   - Record discard.
7. Confirms the operation where necessary.
8. Application records the transaction.
9. Inventory state is updated.

## Acceptance Criteria

- Search and filters work.
- Item details belong to the active household.
- Quantity changes are recorded.
- Consumption events are recorded.
- Discard events can be used by Analytics.
- Duplicate submissions are handled.
- Unauthorized access is rejected.

---

# Flow 5. Use Planner

## Journey

1. User opens Planner.
2. Application loads active household inventory.
3. Application displays consumption recommendations.
4. Application displays relevant recipe suggestions.
5. User opens a recommendation or recipe.
6. Application explains why it is relevant.
7. User reviews available ingredients.
8. User decides what to prepare or consume.
9. User may record consumption afterward.
10. Inventory updates only after explicit confirmation.

## Acceptance Criteria

- Recommendations use the active household inventory.
- Recipe suggestions identify matched ingredients.
- Missing ingredients are clearly distinguished.
- Recommendation rationale is understandable.
- Planner does not silently change inventory.
- Empty inventory has a useful state.

---

# Flow 6. Review Household Analytics

## Journey

1. User opens Analytics.
2. Application loads active household analytics.
3. User views inventory and food-waste summaries.
4. User selects a date range where supported.
5. User filters by category where supported.
6. User inspects a relevant trend.
7. Application identifies whether information is recorded
   or estimated.

## Acceptance Criteria

- Every household member can access Analytics.
- Analytics is scoped to the active household.
- No records are fabricated.
- Estimated savings show their calculation assumptions.
- Insufficient data is communicated clearly.

---

# Flow 7. Switch Household

## Journey

1. User opens household switcher.
2. Application displays households the user belongs to.
3. User selects another household.
4. Application changes the active household context.
5. Application refreshes household-scoped data.
6. User sees the selected household's Dashboard.

## Acceptance Criteria

- Household list is accurate.
- Only authorized households are available.
- Switching does not move or copy inventory.
- Previous household data is not shown as belonging
  to the newly selected household.
- Inventory, Planner, Analytics, and Notifications
  use the new context.
- Server-side membership validation is enforced.

---

# Flow 8. Invite a Household Member

## Journey

1. User opens Household.
2. User selects Invite Member.
3. Application validates permission.
4. User enters invitation information.
5. Application creates an invitation.
6. Invitee receives or accesses the invitation.
7. Invitee authenticates if necessary.
8. Invitee accepts the invitation.
9. Application adds the user to the household.
10. Household membership is updated.

## Acceptance Criteria

- Invitation permission is validated.
- Invitation state is tracked.
- Invalid or expired invitations are rejected.
- Membership is created only after valid acceptance.
- Household data remains isolated.

Exact invitation channels and role permissions
remain subject to product decisions.

---

# General Flow Requirements

Every flow must:
- Have predictable navigation.
- Provide loading feedback.
- Handle network errors.
- Prevent accidental duplicate mutations.
- Preserve user input where reasonable.
- Respect household context.
- Enforce backend authorization.
- Provide clear success and failure feedback.

A flow is complete only when its end-to-end behavior works.