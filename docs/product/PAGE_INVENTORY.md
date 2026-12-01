# Page Inventory — Freshly

This document defines the purpose, content, actions,
and expected states of every major application page.

It is the primary page-level implementation reference.

---

# 1. Global Requirements

Every authenticated page must:

- Operate within an explicit active household context.
- Have a meaningful page title.
- Handle loading states.
- Handle empty states.
- Handle error states.
- Handle successful operations.
- Provide useful feedback after mutations.
- Respect accessibility requirements.
- Work on the intended platform and screen sizes.

Uncertain AI output must never be presented as confirmed data.

---

# 2. Public Pages

## 2.1 Landing Page

Route:
`/`

Purpose:

Explain Freshly and guide visitors toward registration
or login.

Content:

- Product introduction.
- Main value proposition.
- Core capabilities.
- Short product workflow.
- Food-waste prevention explanation.
- Trust and food-safety limitation note.
- Register and Login calls to action.

Primary actions:

- Register.
- Login.

States:

- Normal.
- Navigation loading where applicable.

## 2.2 Login

Route:
`/login`

Purpose:

Authenticate an existing user.

Content:

- Email.
- Password.
- Password visibility control.
- Forgot password link.
- Register link.

Actions:

- Submit login.
- Navigate to registration.
- Recover password.

States:

- Validation.
- Submitting.
- Invalid credentials.
- Network error.
- Server error.
- Success.

## 2.3 Register

Route:
`/register`

Purpose:

Create a new user account.

Content:

- Name where required by account model.
- Email.
- Password.
- Password confirmation if required.

Actions:

- Create account.
- Navigate to login.

States:

- Validation.
- Submitting.
- Duplicate email.
- Weak password.
- Server error.
- Success.

## 2.4 Forgot Password

Route:
`/forgot-password`

Purpose:

Start account recovery.

Content:

- Email input.
- Recovery instructions.

States:

- Validation.
- Submitting.
- Confirmation.
- Error.

## 2.5 Reset Password

Route:
`/reset-password`

Purpose:

Allow a user to set a new password using a valid reset token.

States:

- Token validation.
- Invalid token.
- Expired token.
- Submitting.
- Success.
- Error.

---

# 3. Onboarding

Route:
`/onboarding`

Purpose:

Prepare new users to use Freshly.

Recommended steps:

1. Profile setup.
2. Create or join household.
3. Household preferences.
4. Initial product introduction.
5. Finish onboarding.

Actions:

- Create household.
- Join household.
- Set preferences.
- Finish onboarding.

States:

- Step progress.
- Validation.
- Loading.
- Invitation invalid or expired.
- Retry.

Requirements:

- Users must be able to join an existing household.
- Users must be able to create a new household.
- Camera access must not be mandatory.
- Users should reach Dashboard after successful onboarding.

---

# 4. Dashboard

Route:
`/dashboard`

Purpose:

Answer the question:

"What needs my attention today?"

Content:

### Header
- Greeting.
- Active household.
- Notifications access.

### Inventory Summary
- Total inventory items.
- Items needing attention.
- Items approaching relevant package dates or estimated review dates.

### Priority Inventory
- Important food items.
- Priority labels.
- Reason for prioritization.
- Quick access to item detail.

### Recently Added
- Recently recorded food items.

### Planner Preview
- Consumption recommendations.
- Recipe suggestions where available.

### Quick Actions
- Add Item.
- Scan.
- Open Inventory.
- Open Planner.

Actions:

- Open item detail.
- Add food.
- Scan food.
- Open Planner.
- Open full Inventory.

States:

### First-Use Empty State
Explain that no inventory has been recorded yet.

Provide:
- Add Item.
- Scan Food.

### Loading
Use meaningful skeletons.

### Partial Data
Show available summaries without inventing missing values.

### Error
Provide retry.

### Populated
Display household information and relevant summaries.

Rules:

- Dashboard must not duplicate the complete Inventory page.
- Explain why an item is prioritized.
- Do not use color as the only priority signal.
- Do not show fabricated analytics.

---

# 5. Inventory

Route:
`/inventory`

Purpose:

Allow users to browse and manage all food items
belonging to the active household.

Content:

- Page title.
- Search.
- Category filters.
- Storage location filters.
- Priority/status filters.
- Sorting.
- Inventory item list.
- Add Item action.

Suggested filters:

- All Items.
- Categories.
- Storage Locations.
- Priority.
- Relevant date status.

Suggested sorting:

- Recently Added.
- Name.
- Quantity.
- Priority.
- Relevant Date.

Suggested item information:

- Food name.
- Quantity and unit.
- Storage location.
- Package date.
- Estimated shelf-life where available.
- Priority label.
- Last updated information.

Actions:

- Search.
- Filter.
- Sort.
- Add item.
- Open item detail.
- Edit item.
- Record consumption.
- Record discard.

States:

- Empty household.
- No search results.
- Loading.
- Error.
- Populated.

Responsive behavior:

Desktop:
- Table or structured grid.

Mobile:
- Readable cards or compact lists.

Rules:

- Do not overload item cards.
- Preserve important date distinctions.
- Make primary actions easy to discover.

---

# 6. Add Inventory

Route:
`/inventory/new`

Purpose:

Allow users to add food through manual input
or scan-assisted input.

Entry modes:

1. Manual Entry.
2. Scan Food.

Manual form fields:

### Required
- Food name.
- Quantity.
- Unit.

### Optional
- Category.
- Storage location.
- Purchase date.
- Package date.
- Package date type.
- Notes.

Actions:

- Save.
- Cancel.
- Switch to Scan.

States:

- Validation.
- Saving.
- Duplicate or possible match warning where supported.
- Success.
- Error.

Rules:

- Manual entry must work independently of AI.
- Optional fields must not unnecessarily block saving.
- User must be able to correct all entered information.

---

# 7. Scan

Route:
`/scan`

Purpose:

Capture an image and extract candidate food or package
information.

Content:

- Camera view.
- Image upload option.
- Capture guidance.
- Permission explanation.
- Image preview.

Processing stages:

1. Image received.
2. OCR processing.
3. Food recognition where supported.
4. Candidate information generated.
5. User review.

Actions:

- Capture image.
- Upload image.
- Retake.
- Cancel.
- Continue to review.

States:

- Camera permission denied.
- Camera unavailable.
- Upload failure.
- Processing.
- No text detected.
- Recognition uncertainty.
- Successful extraction.

Rules:

- Never silently save scan output.
- Always provide manual entry fallback.
- AI output must remain a candidate until reviewed.
- Do not present recognition as food-safety verification.

---

# 8. Scan Review

Route:
`/scan/review`

Purpose:

Allow users to verify and correct extracted information
before saving.

Content:

- Image preview.
- Candidate food name.
- Extracted text.
- Candidate package date.
- Date type where identifiable.
- Confidence or uncertainty explanation where meaningful.
- Editable fields.

Actions:

- Edit candidate values.
- Remove incorrect values.
- Confirm and save.
- Retry scan.
- Switch to manual entry.

States:

- Loading.
- Low-confidence result.
- Conflicting date candidates.
- No usable result.
- Save error.
- Success.

Rules:

- Clearly identify extracted values.
- Clearly identify user-confirmed values.
- Never treat OCR output as automatically authoritative.
- Never provide a food-safety verdict.

---

# 9. Inventory Detail

Route:
`/inventory/[itemId]`

Purpose:

Show the complete information and history
for a selected inventory item.

Content:

### Item Information
- Food name.
- Category.
- Quantity.
- Unit.
- Storage location.

### Date Information
- Purchase date if available.
- Package date.
- Package date type.
- Estimated shelf-life.
- Estimate source or context where available.

### Priority Information
- Priority label.
- Explanation.
- Relevant contributing factors.

### History
- Initial addition.
- Quantity adjustments.
- Consumption events.
- Discard events.
- Other relevant changes.

Actions:

- Edit.
- Update quantity.
- Record consumption.
- Record discard.
- Delete with appropriate confirmation.

States:

- Loading.
- Not found.
- No access.
- Error.
- Populated.

Rules:

- Package date and estimated shelf-life must remain separate.
- Estimates must not be described as safety guarantees.
- Inventory history must reflect recorded transactions.

---

# 10. Planner

Route:
`/planner`

Purpose:

Help users decide what to consume or prepare using
available household inventory.

Planner is an integrated destination.

Sections:

### 10.1 Consumption Recommendations

Display food items that may deserve attention.

Each recommendation should include:
- Item name.
- Priority.
- Explanation.
- Relevant date information.
- Link to inventory detail.

### 10.2 Recipe Suggestions

Display recipes that may use available household ingredients.

Each suggestion should include:
- Recipe title.
- Short description.
- Matched ingredients.
- Missing ingredients where applicable.
- Link to recipe detail.

### 10.3 Ingredient Availability

Clearly distinguish:
- Available ingredients.
- Missing ingredients.
- Uncertain matches.

### 10.4 Meal Planning

A future extension for organizing meals.

Actions:

- Open recommendation.
- View recipe.
- Open matched inventory items.
- Mark as planned where supported.
- Record consumption after the action occurs.

States:

- No inventory.
- No recommendations.
- Loading.
- Recommendation error.
- Populated.

Rules:

- Explain why a suggestion is relevant.
- Do not silently deduct inventory.
- Inventory changes require explicit user action.
- Do not claim an ingredient is available without a valid inventory match.

---

# 11. Recipe Detail

Route:
`/planner/recipes/[recipeId]`

Purpose:

Show a recipe suggestion and explain how it relates
to available household inventory.

Content:

- Recipe title.
- Description.
- Ingredients.
- Ingredient availability.
- Matched household items.
- Missing ingredients.
- Preparation steps.
- Recipe source where applicable.

Actions:

- Return to Planner.
- Open matched inventory items.
- Mark as planned where supported.

States:

- Loading.
- Recipe unavailable.
- Missing data.
- Error.
- Populated.

Rules:

- Respect recipe content licensing.
- Clearly distinguish matched and missing ingredients.
- Do not imply an ingredient exists in inventory unless confirmed.

---

# 12. Analytics

Route:
`/analytics`

Purpose:

Help household members understand inventory
and food-waste patterns.

Access:

All household members.

Content:

### Inventory Overview
- Current inventory summary.
- Inventory changes over time where data exists.

### Consumption
- Recorded consumption events.
- Consumption trends.

### Food Waste
- Recorded discarded items.
- Waste categories.
- Frequently discarded items.
- Waste trends.

### Estimated Savings
Only show when the calculation method and assumptions
are explicitly defined.

Actions:

- Select date range.
- Filter by category.
- Inspect relevant details where supported.

States:

- No recorded history.
- Insufficient data.
- Loading.
- Error.
- Populated.

Rules:

- Analytics is household-scoped.
- All household members can access it.
- Distinguish recorded values from estimates.
- Do not fabricate historical values.
- Do not imply causal impact without evidence.

---

# 13. Notifications

Route:
`/notifications`

Purpose:

Show relevant reminders and household updates.

Content:

- Expiry-related reminders.
- Inventory alerts.
- Household invitations.
- Recommendation updates.
- Read/unread status.

Actions:

- Open related item.
- Mark as read.
- Mark all as read.
- Manage notification preferences.

States:

- Empty.
- Loading.
- Error.
- Populated.

Rules:

Notifications are prompts, not food-safety verdicts.

---

# 14. Household

Route:
`/households/[householdId]`

Purpose:

Manage a household and its members.

Content:

- Household name.
- Household information.
- Member list.
- Member roles.
- Invitations.
- Active household indicator.

Actions:

- Switch household.
- Create household.
- Join household.
- Invite member.
- Update household details.
- Manage roles according to permissions.

States:

- No household.
- Loading.
- Invalid invitation.
- Permission denied.
- Populated.

Rules:

- A user can belong to multiple households.
- Every household operation must be authorized server-side.
- Household data must remain isolated.

---

# 15. Profile

Route:
`/profile`

Purpose:

Manage personal account information.

Content:

- Basic profile information.
- Account identity.
- Relevant personal preferences.

Actions:

- Edit profile.
- Navigate to security settings.

States:

- Loading.
- Validation.
- Save success.
- Error.

---

# 16. Settings

Route:
`/settings`

Purpose:

Configure personal and household experiences.

Sections:

### Personal Settings
- Notification preferences.
- Account preferences.
- Privacy and security.

### Household Settings
- Household preferences.
- Storage preferences.
- Relevant household configuration.

### Account Management
- Sign out.
- Account management actions where supported.

Actions:

- Update preferences.
- Save changes.
- Sign out.

States:

- Loading.
- Saving.
- Validation.
- Success.
- Error.

Clearly distinguish personal settings from household settings.

---

# 17. Help

Route:
`/help`

Purpose:

Explain how to use Freshly.

Content:

- Adding food.
- Scanning packages.
- Understanding package dates.
- Understanding estimated shelf-life.
- Using Planner.
- Managing households.
- Understanding analytics.
- Known product limitations.

Important:

Clearly explain that Freshly does not certify food safety.

---

# 18. Page Completion Checklist

A page is not complete merely because its main layout renders.

Verify:

- Correct page purpose.
- Correct content hierarchy.
- Correct primary actions.
- Loading state.
- Empty state.
- Error state.
- Success feedback.
- Responsive behavior.
- Accessibility.
- Household data scope.
- Correct handling of uncertain information.