# Information Architecture — Freshly

## 1. IA Principles

The application must organize information around
the user's primary household tasks.

The primary questions are:

- What needs my attention?
- What food does my household have?
- What can I consume or prepare?
- How is my household managing food waste?

### Core Principles

1. Dashboard summarizes important information.
2. Inventory is the complete source for food management.
3. Planner combines consumption recommendations and recipes.
4. Analytics explains household inventory and waste patterns.
5. Household context is explicit and switchable.
6. Scan is a high-priority action.
7. Analytics is accessible to every household member.

## 2. Public and Authentication Sitemap

/
├── /login
├── /register
├── /forgot-password
├── /reset-password
└── /onboarding
    ├── profile
    ├── create-household
    ├── join-household
    └── preferences

## 3. Authenticated Workspace Sitemap

/workspace
├── /dashboard
│
├── /inventory
│   ├── /new
│   ├── /[itemId]
│   └── /[itemId]/edit
│
├── /scan
│   └── /review
│
├── /planner
│   ├── /recommendations
│   ├── /recipes
│   └── /recipes/[recipeId]
│
├── /analytics
│
├── /notifications
│
├── /households
│   ├── /[householdId]
│   ├── /[householdId]/members
│   ├── /[householdId]/invitations
│   └── /[householdId]/settings
│
├── /profile
│
├── /settings
│
└── /help

The exact URL structure may be adapted to existing
repository conventions without changing the conceptual IA.

## 4. Primary Navigation

### Web

Primary sidebar:

1. Dashboard
2. Inventory
3. Planner
4. Analytics

Secondary destinations:

- Notifications.
- Household.
- Profile.
- Settings.
- Help.

Scan should be accessible through prominent contextual
actions such as Add Item or Scan.

### Mobile

Bottom navigation:

1. Home
2. Inventory
3. Scan
4. Planner
5. More

More contains:

- Analytics.
- Notifications.
- Household.
- Profile.
- Settings.
- Help.

## 5. Household Context

A user may belong to multiple households.

The selected household scopes:

- Inventory.
- Inventory transactions.
- Storage information.
- Planner recommendations.
- Analytics.
- Household notifications.
- Household member activity.

The active household must be visible or quickly discoverable.

Switching household changes the current data context.
It does not move or copy inventory records.

## 6. Analytics Access

Analytics is available to all household members.

All analytics views must use the currently selected household.

Future role restrictions must not silently remove
this established access decision.

## 7. Planner Structure

Planner is a single integrated destination.

It contains:

### Consumption Recommendations
Suggestions based on household inventory and priority rules.

### Recipe Suggestions
Recipes matched against available ingredients.

### Ingredient Availability
Clear identification of:
- Available ingredients.
- Missing ingredients.
- Items requiring confirmation.

### Meal Planning
A future extension for organizing meals.

Recipes must not become a separate primary navigation
destination in the MVP.

## 8. Page Responsibilities

| Page | Main Question |
|---|---|
| Dashboard | What needs my attention today? |
| Inventory | What food do I have? |
| Inventory Detail | What do I know about this item? |
| Scan | How can I add food quickly? |
| Planner | What can I consume or prepare? |
| Analytics | What are my household's food patterns? |
| Notifications | What should I know? |
| Household | Who shares this inventory? |
| Settings | How can I configure the application? |

## 9. Avoiding Page Overlap

### Dashboard vs Inventory

Dashboard:
- Summary.
- Priority items.
- Important reminders.
- Quick actions.

Inventory:
- Complete item list.
- Search.
- Filtering.
- Sorting.
- Management actions.

### Inventory vs Planner

Inventory:
- Current food records.

Planner:
- Suggested actions using current food records.

### Planner vs Analytics

Planner:
- Forward-looking recommendations.

Analytics:
- Historical and recorded information.

### Household vs Profile

Household:
- Shared household information.

Profile:
- Individual user information.

## 10. IA Acceptance Criteria

- All primary features have a clear destination.
- No unnecessary duplicate navigation entries.
- Multiple-household context is supported.
- Planner contains recipes.
- Analytics is accessible to all household members.
- Scan remains easy to access.
- Every nested page has a clear parent destination.