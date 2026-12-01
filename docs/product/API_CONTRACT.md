# API_CONTRACT.md

# Freshly API Contract

> Version: 1.0  
> Status: Technical Specification  
> Backend: Go + Chi  
> API Style: REST  
> API Version: v1  
> Base Path: `/api/v1`

---

## 1. Purpose

Dokumen ini mendefinisikan kontrak komunikasi antara:

- Flutter Android Application
- Next.js Web Application
- Go Backend API
- Python AI Service

Seluruh aplikasi client berkomunikasi dengan backend melalui REST API.

AI Service hanya diakses secara internal oleh Go Backend dan tidak diekspos langsung kepada aplikasi client.

## 2. General API Conventions

### 2.1 Base URL

Development:

`http://localhost:8080/api/v1`

Production:

`https://api.freshly.app/api/v1`

### 2.2 Request Format

- Content-Type: `application/json`
- Accept: `application/json`
- Date-only: `YYYY-MM-DD`
- Timestamp: ISO 8601 UTC
- Identifier: UUID

### 2.3 Response Format

Successful response:

```json
{
  "data": {},
  "meta": {}
}
```

Error response:

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "The request contains invalid data.",
    "details": []
  }
}
```

### 2.4 HTTP Status Codes

| Status | Meaning |
|---|---|
| 200 | Successful request |
| 201 | Resource created |
| 204 | Successful request without response body |
| 400 | Invalid request |
| 401 | Unauthenticated |
| 403 | Insufficient permission |
| 404 | Resource not found |
| 409 | Resource conflict |
| 422 | Validation failure |
| 429 | Rate limit exceeded |
| 500 | Internal server error |
| 503 | Service unavailable |

## 3. Authentication

### 3.1 Supported Methods

- Email and password
- Google Sign-In

### 3.2 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/auth/register` | Register account |
| POST | `/auth/login` | Login using email and password |
| POST | `/auth/google` | Authenticate with Google |
| POST | `/auth/refresh` | Refresh access token |
| POST | `/auth/logout` | Revoke refresh session |
| GET | `/auth/me` | Get authenticated user |

### 3.3 Authentication Response

```json
{
  "data": {
    "access_token": "ACCESS_TOKEN",
    "refresh_token": "REFRESH_TOKEN",
    "token_type": "Bearer",
    "expires_in": 900,
    "user": {
      "id": "uuid",
      "name": "Example User",
      "email": "user@example.com"
    }
  }
}
```

### 3.4 Authorization

Protected endpoints require:

`Authorization: Bearer <access_token>`

Access tokens must be validated by the backend.

Household permissions must be checked on the server for every household-scoped operation.

## 4. User Profile

| Method | Endpoint | Description |
|---|---|---|
| GET | `/users/me` | Get profile |
| PATCH | `/users/me` | Update profile |
| DELETE | `/users/me` | Request account deletion |

## 5. Household Management

A user may belong to multiple households.

### 5.1 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/households` | Create household |
| GET | `/households` | List user's households |
| GET | `/households/{id}` | Get household details |
| PATCH | `/households/{id}` | Update household |
| POST | `/households/{id}/invitations` | Invite member |
| GET | `/households/{id}/members` | List members |
| PATCH | `/households/{id}/members/{userId}` | Change member role |
| DELETE | `/households/{id}/members/{userId}` | Remove member |
| POST | `/households/{id}/transfer-ownership` | Transfer ownership |
| POST | `/households/{id}/archive` | Archive household |

### 5.2 Household Roles

- Owner
- Member

Authorization is based on household membership, not a global user role.

## 6. Inventory Management

### 6.1 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/households/{id}/inventory` | Add food item |
| GET | `/households/{id}/inventory` | List inventory |
| GET | `/inventory/{id}` | Get food item |
| PATCH | `/inventory/{id}` | Update food item |
| DELETE | `/inventory/{id}` | Archive food item |
| POST | `/inventory/{id}/restore` | Restore archived item |

### 6.2 Create Inventory Request

```json
{
  "name": "Fresh Milk",
  "category_id": "uuid",
  "quantity": 2,
  "unit": "bottle",
  "storage_location_id": "uuid",
  "purchase_date": "2026-12-01",
  "package_date": null,
  "package_date_type": null,
  "opened_at": null,
  "notes": "Low-fat milk"
}
```

### 6.3 Inventory Response

```json
{
  "data": {
    "id": "uuid",
    "household_id": "uuid",
    "name": "Fresh Milk",
    "quantity": 2,
    "unit": "bottle",
    "priority": "UNKNOWN",
    "created_at": "2026-12-01T10:00:00Z"
  }
}
```

The priority shown in this response must come from the latest valid expiry evaluation, not an independent client-side calculation.

## 7. Food Categories and Storage Locations

| Method | Endpoint | Description |
|---|---|---|
| GET | `/food-categories` | List supported categories |
| GET | `/households/{id}/storage-locations` | List storage locations |
| POST | `/households/{id}/storage-locations` | Create storage location |
| PATCH | `/storage-locations/{id}` | Update storage location |
| DELETE | `/storage-locations/{id}` | Archive storage location |

## 8. Expiry Intelligence

### 8.1 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/inventory/{id}/expiry-evaluations` | Evaluate food dates |
| GET | `/inventory/{id}/expiry-evaluations/latest` | Get latest evaluation |
| GET | `/inventory/{id}/expiry-evaluations` | Get evaluation history |
| GET | `/households/{id}/expiry-priorities` | Get household priority list |

### 8.2 Priority Values

- `URGENT_ATTENTION`
- `CONSUME_SOON`
- `NORMAL`
- `UNKNOWN`

### 8.3 Evaluation Response

```json
{
  "data": {
    "id": "uuid",
    "inventory_item_id": "uuid",
    "evaluation_status": "UNKNOWN",
    "priority": "UNKNOWN",
    "date_basis": null,
    "evaluated_date": null,
    "explanation": "Insufficient information to determine an applicable shelf-life reference.",
    "missing_information": [
      "storage_condition"
    ],
    "evaluated_at": "2026-12-01T10:00:00Z"
  }
}
```

The backend rule engine is the final authority.

Missing, ambiguous, or conflicting references must not produce fabricated expiry estimates.

Freshly does not certify food safety.

## 9. AI Food Scanner

### 9.1 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/households/{id}/scan-sessions` | Create scan session |
| POST | `/scan-sessions/{id}/image` | Upload food image |
| POST | `/scan-sessions/{id}/analyze` | Request AI analysis |
| GET | `/scan-sessions/{id}` | Get scan result |
| POST | `/scan-sessions/{id}/confirm` | Confirm candidate |
| POST | `/scan-sessions/{id}/cancel` | Cancel scan |

### 9.2 AI Candidate Response

```json
{
  "data": {
    "scan_session_id": "uuid",
    "status": "COMPLETED",
    "candidates": [
      {
        "id": "uuid",
        "suggested_name": "Apple",
        "suggested_category": "Fruit",
        "confidence": 0.94,
        "requires_review": true
      }
    ]
  }
}
```

### 9.3 Confirmation Rules

- AI output is a suggestion, not confirmed inventory data.
- User must review the candidate.
- User may edit suggested information.
- Inventory is created only after explicit confirmation.
- Failed AI analysis must not block manual inventory entry.

## 10. Consumption and Food Waste

### 10.1 Endpoints

| Method | Endpoint | Description |
|---|---|---|
| POST | `/inventory/{id}/consumption-records` | Record consumption |
| GET | `/households/{id}/consumption-history` | View consumption history |
| POST | `/inventory/{id}/waste-records` | Record food waste |
| GET | `/households/{id}/waste-history` | View waste history |

### 10.2 Consumption Request

```json
{
  "quantity": 1,
  "unit": "bottle",
  "consumed_at": "2026-12-01T10:00:00Z",
  "notes": "Used for breakfast"
}
```

### 10.3 Waste Request

```json
{
  "quantity": 1,
  "unit": "bottle",
  "wasted_at": "2026-12-01T10:00:00Z",
  "reason": "SPOILED",
  "notes": "Recorded by household member"
}
```

The backend validates that the recorded quantity does not exceed the available quantity.

Inventory quantity changes and corresponding records must be committed atomically.

## 11. Analytics

| Method | Endpoint | Description |
|---|---|---|
| GET | `/households/{id}/analytics/overview` | Household overview |
| GET | `/households/{id}/analytics/consumption` | Consumption statistics |
| GET | `/households/{id}/analytics/waste` | Food waste statistics |
| GET | `/users/me/analytics/overview` | Personal overview |

Analytics may be filtered by date range.

Personal and household analytics must respect data access permissions.

## 12. Notifications

| Method | Endpoint | Description |
|---|---|---|
| GET | `/notifications` | List notifications |
| PATCH | `/notifications/{id}/read` | Mark as read |
| POST | `/notifications/read-all` | Mark all as read |
| GET | `/notification-preferences` | Get preferences |
| PATCH | `/notification-preferences` | Update preferences |
| POST | `/devices` | Register push device |
| DELETE | `/devices/{id}` | Remove push device |

Supported delivery channels:

- In-app notifications
- Android push notifications

## 13. Recipe Planner

Recipe Planner is included in the product architecture but deferred from the initial MVP implementation.

Future endpoints:

| Method | Endpoint | Description |
|---|---|---|
| GET | `/households/{id}/recipes/suggestions` | Get suggestions |
| GET | `/recipes/{id}` | Get recipe details |
| POST | `/recipes/{id}/cooking-sessions` | Start cooking session |

These routes are reserved for a later Recipe Planner phase and MUST NOT be implemented as MVP endpoints. Recipe suggestions must never silently decrease inventory quantities.

Inventory changes occur only after an explicit consumption record.

## 14. Pagination and Filtering

List endpoints should support:

- `page`
- `limit`
- `sort`
- `order`
- `search`

Example:

`GET /households/{id}/inventory?page=1&limit=20&sort=created_at&order=desc`

Default pagination:

- Page: 1
- Limit: 20
- Maximum limit: 100

## 15. Offline Synchronization

Android supports offline reading and queued writes.

The client should:

1. Store necessary data locally.
2. Queue supported write operations.
3. Assign a unique idempotency key to each queued operation.
4. Synchronize when connectivity returns.
5. Handle conflicts explicitly.
6. Refresh server-authoritative data after synchronization.

The server must support idempotency for operations that may be retried.

Offline data must never bypass household authorization.

## 16. Security Requirements

- Authentication required for protected endpoints.
- Household access validated server-side.
- Passwords stored using secure password hashing.
- Refresh tokens handled securely.
- Input validation on every write endpoint.
- Rate limiting for sensitive endpoints.
- Private image storage.
- No public access to internal AI Service.
- Sensitive information excluded from application logs.
- Authorization failures must not disclose private household data.

## 17. API Documentation

The API contract must be represented in OpenAPI.

Expected file:

`packages/contracts/openapi/openapi.yaml`

OpenAPI is the shared reference for:

- Backend implementation
- Web client integration
- Flutter client integration
- API testing

## 18. Implementation Rules

1. Business rules belong in the Go backend.
2. Client applications must not independently calculate expiry priority.
3. AI Service must not directly modify inventory.
4. All household-scoped data must be authorized.
5. Inventory changes must preserve transaction consistency.
6. API request and response structures must follow the OpenAPI contract.
7. Errors must use consistent response structures.
8. Recipe Planner remains deferred until the core inventory features are stable.

---

**Document Status:** Initial API Contract Specification  
**Next Document:** `TECHNICAL_ARCHITECTURE.md` and `AGENT_EXECUTION.md`
