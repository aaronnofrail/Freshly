# Navigation Specification — Freshly

## 1. Shared Navigation Rules

- Always provide a clear active household context.
- Use descriptive navigation labels.
- Keep primary actions easy to discover.
- Preserve context when navigating between list and detail.
- Avoid duplicate navigation destinations.
- Support accessibility and keyboard navigation.
- Use appropriate navigation patterns for each platform.

## 2. Web Navigation

### 2.1 Primary Sidebar

The persistent sidebar contains:

1. Dashboard
2. Inventory
3. Planner
4. Analytics

### 2.2 Secondary Navigation

Secondary destinations:

- Notifications.
- Household.
- Profile.
- Settings.
- Help.

### 2.3 Header

Recommended header elements:

- Current page title or breadcrumb.
- Household switcher.
- Search where relevant.
- Notifications entry.
- Contextual primary action.

### 2.4 Primary Actions

The web interface should provide easy access to:

- Add Item.
- Scan Food.
- Search Inventory.

Add Item and Scan should be available from relevant
inventory and dashboard contexts.

Scan may open a dedicated page or focused capture flow.

Manual entry must always remain available.

## 3. Mobile Navigation

Use a persistent bottom navigation on primary destinations.

### Bottom Navigation

1. Home
2. Inventory
3. Scan
4. Planner
5. More

Scan should be visually prominent.

However:
- It must have an accessible text label.
- It must have an accessible semantic name.
- It must not be an icon-only ambiguous action.

### More Menu

Contains:

- Analytics.
- Notifications.
- Household.
- Profile.
- Settings.
- Help.

## 4. Navigation Behavior

### Back Navigation

- Preserve expected platform back behavior.
- Return to the previous meaningful page.
- Preserve list context where practical.

### Unsaved Changes

When a user attempts to leave a form with meaningful
unsaved changes:

- Warn before discarding.
- Offer a way to continue editing.
- Avoid unnecessary confirmation when no changes exist.

### After Adding an Item

After a successful save:

- Confirm the operation.
- Provide a route to the item detail.
- Keep the user within the active household context.

### After Switching Household

When household context changes:

- Refresh dashboard data.
- Refresh inventory.
- Refresh Planner.
- Refresh Analytics.
- Refresh household-scoped notifications.
- Invalidate stale cached household data.

Never display previous-household records as if they
belong to the newly selected household.

## 5. Responsive Web Behavior

### Wide Screens

- Persistent sidebar.
- Multi-column content.
- Tables or structured grids where useful.

### Medium Screens

- Collapsible or compact sidebar.
- Responsive content widths.

### Narrow Screens

- Use mobile-appropriate navigation.
- Convert dense tables into readable cards or lists.
- Avoid compressing desktop layouts until they become unusable.

## 6. Household Switching

The switcher must:

- List households the user belongs to.
- Identify the active household.
- Allow switching.
- Provide create-household access.
- Provide join-household access.

Switching household does not:
- Move inventory.
- Copy records.
- Merge household data.

It changes the active data context only.

## 7. Breadcrumbs and Deep Links

Use breadcrumbs on web for nested management pages
where they improve orientation.

Important detail pages should be deep-linkable:

- Inventory detail.
- Recipe detail.
- Household management pages.

Authenticated routes must validate access on the backend.

Client-side route hiding is not authorization.

## 8. Focused Full-Screen Flows

The following flows may temporarily use focused layouts:

- Camera capture.
- Scan review.
- Authentication.
- Onboarding.

Provide an obvious back or cancel action.

On mobile, bottom navigation may be hidden during
full-screen camera capture when appropriate.

## 9. Navigation Acceptance Criteria

- Every primary destination is reachable.
- Active navigation state is correct.
- Back behavior is predictable.
- Household switching refreshes data.
- Deep links enforce authorization.
- Responsive navigation remains usable.