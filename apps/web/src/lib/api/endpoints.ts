import { apiRequest, createIdempotencyKey, setStoredSession } from './client';
import type {
  ActionMessage,
  AnalyticsPeriod,
  ApiEnvelope,
  AuthResponse,
  ConfirmScanRequest,
  ConfirmScanResult,
  ConsumptionAnalytics,
  CreateAdjustmentRequest,
  CreateConsumptionRequest,
  CreateHouseholdRequest,
  CreateInventoryItemRequest,
  CreateInvitationRequest,
  CreateScanSessionRequest,
  CreateStorageLocationRequest,
  CreateWasteRequest,
  DeleteAccountRequest,
  ExpiryEvaluation,
  FoodCategory,
  FoodProduct,
  ForgotPasswordRequest,
  GoogleAuthRequest,
  Household,
  HouseholdAnalyticsOverview,
  HouseholdExpiryPriorities,
  HouseholdInvitation,
  HouseholdMember,
  InventoryItem,
  InventoryStatus,
  InventoryTransaction,
  ListInventoryParams,
  LoginRequest,
  LogoutRequest,
  MeasurementUnit,
  Notification,
  NotificationPreferences,
  NotificationType,
  PersonalAnalyticsOverview,
  PlannerRecommendationsPayload,
  ReadAllNotificationsResult,
  RegisterRequest,
  ResetPasswordRequest,
  ScanSession,
  ScanSessionDetail,
  StockMutationResult,
  StorageLocation,
  TransferOwnershipRequest,
  TriggerEvaluationRequest,
  UnitDimension,
  UpdateHouseholdRequest,
  UpdateInventoryItemRequest,
  UpdateMemberRoleRequest,
  UpdateNotificationPreferencesRequest,
  UpdateStorageLocationRequest,
  UpdateUserProfileRequest,
  User,
  VerifyEmailRequest,
  WasteAnalytics,
  WasteReason,
  ExpiryPriority,
  InvitationStatus,
  MembershipStatus,
  HouseholdStatus,
} from './types';

function storeAuthSession(envelope: ApiEnvelope<AuthResponse>): ApiEnvelope<AuthResponse> {
  if (envelope.data?.access_token) {
    setStoredSession(
      {
        accessToken: envelope.data.access_token,
        refreshToken: envelope.data.refresh_token ?? '',
      },
      envelope.data,
    );
  }
  return envelope;
}

// ============================================================================
// Auth & Users
// ============================================================================
export const authApi = {
  async register(payload: RegisterRequest): Promise<ApiEnvelope<AuthResponse>> {
    const res = await apiRequest<AuthResponse>('/auth/register', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
    return storeAuthSession(res);
  },

  async login(payload: LoginRequest): Promise<ApiEnvelope<AuthResponse>> {
    const res = await apiRequest<AuthResponse>('/auth/login', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
    return storeAuthSession(res);
  },

  async loginWithGoogle(payload: GoogleAuthRequest): Promise<ApiEnvelope<AuthResponse>> {
    const res = await apiRequest<AuthResponse>('/auth/google', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
    return storeAuthSession(res);
  },

  async logout(payload?: LogoutRequest): Promise<void> {
    try {
      await apiRequest<void>('/auth/logout', {
        method: 'POST',
        body: payload ?? {},
      });
    } finally {
      setStoredSession(null);
    }
  },

  getAuthMe(): Promise<ApiEnvelope<User>> {
    return apiRequest<User>('/auth/me');
  },

  verifyEmail(payload: VerifyEmailRequest): Promise<ApiEnvelope<ActionMessage>> {
    return apiRequest<ActionMessage>('/auth/verify-email', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
  },

  forgotPassword(payload: ForgotPasswordRequest): Promise<ApiEnvelope<ActionMessage>> {
    return apiRequest<ActionMessage>('/auth/forgot-password', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
  },

  resetPassword(payload: ResetPasswordRequest): Promise<ApiEnvelope<ActionMessage>> {
    return apiRequest<ActionMessage>('/auth/reset-password', {
      method: 'POST',
      body: payload,
      skipAuth: true,
    });
  },
};

export const usersApi = {
  getCurrentUser(): Promise<ApiEnvelope<User>> {
    return apiRequest<User>('/users/me');
  },
  updateCurrentUser(payload: UpdateUserProfileRequest): Promise<ApiEnvelope<User>> {
    return apiRequest<User>('/users/me', { method: 'PATCH', body: payload });
  },
  deleteCurrentUser(payload?: DeleteAccountRequest): Promise<ApiEnvelope<void>> {
    return apiRequest<void>('/users/me', { method: 'DELETE', body: payload });
  },
};

// ============================================================================
// Households & Invitations
// ============================================================================
export const householdsApi = {
  list(params?: { page?: number; limit?: number; status?: HouseholdStatus }): Promise<ApiEnvelope<Household[]>> {
    return apiRequest<Household[]>('/households', { query: params });
  },
  create(payload: CreateHouseholdRequest): Promise<ApiEnvelope<Household>> {
    return apiRequest<Household>('/households', { method: 'POST', body: payload });
  },
  get(householdId: string): Promise<ApiEnvelope<Household>> {
    return apiRequest<Household>(`/households/${householdId}`);
  },
  update(householdId: string, payload: UpdateHouseholdRequest): Promise<ApiEnvelope<Household>> {
    return apiRequest<Household>(`/households/${householdId}`, { method: 'PATCH', body: payload });
  },
  archive(householdId: string): Promise<ApiEnvelope<Household>> {
    return apiRequest<Household>(`/households/${householdId}/archive`, { method: 'POST' });
  },
  listMembers(
    householdId: string,
    params?: { page?: number; limit?: number; status?: MembershipStatus },
  ): Promise<ApiEnvelope<HouseholdMember[]>> {
    return apiRequest<HouseholdMember[]>(`/households/${householdId}/members`, { query: params });
  },
  updateMemberRole(
    householdId: string,
    userId: string,
    payload: UpdateMemberRoleRequest,
  ): Promise<ApiEnvelope<HouseholdMember>> {
    return apiRequest<HouseholdMember>(`/households/${householdId}/members/${userId}`, {
      method: 'PATCH',
      body: payload,
    });
  },
  removeMember(householdId: string, userId: string): Promise<ApiEnvelope<void>> {
    return apiRequest<void>(`/households/${householdId}/members/${userId}`, { method: 'DELETE' });
  },
  transferOwnership(
    householdId: string,
    payload: TransferOwnershipRequest,
  ): Promise<ApiEnvelope<Household>> {
    return apiRequest<Household>(`/households/${householdId}/transfer-ownership`, {
      method: 'POST',
      body: payload,
    });
  },
  listInvitations(
    householdId: string,
    params?: { page?: number; limit?: number; status?: InvitationStatus },
  ): Promise<ApiEnvelope<HouseholdInvitation[]>> {
    return apiRequest<HouseholdInvitation[]>(`/households/${householdId}/invitations`, { query: params });
  },
  createInvitation(
    householdId: string,
    payload: CreateInvitationRequest,
  ): Promise<ApiEnvelope<HouseholdInvitation>> {
    return apiRequest<HouseholdInvitation>(`/households/${householdId}/invitations`, {
      method: 'POST',
      body: payload,
    });
  },
  revokeInvitation(householdId: string, invitationId: string): Promise<ApiEnvelope<void>> {
    return apiRequest<void>(`/households/${householdId}/invitations/${invitationId}`, {
      method: 'DELETE',
    });
  },
  acceptInvitation(token: string): Promise<ApiEnvelope<HouseholdMember>> {
    return apiRequest<HouseholdMember>(`/invitations/${encodeURIComponent(token)}/accept`, {
      method: 'POST',
    });
  },
  rejectInvitation(token: string): Promise<ApiEnvelope<HouseholdInvitation>> {
    return apiRequest<HouseholdInvitation>(`/invitations/${encodeURIComponent(token)}/reject`, {
      method: 'POST',
    });
  },
};

// ============================================================================
// Catalog & Storage Locations
// ============================================================================
export const catalogApi = {
  listCategories(params?: { search?: string; parent_id?: string }): Promise<ApiEnvelope<FoodCategory[]>> {
    return apiRequest<FoodCategory[]>('/food-categories', { query: params });
  },
  listUnits(params?: { dimension?: UnitDimension }): Promise<ApiEnvelope<MeasurementUnit[]>> {
    return apiRequest<MeasurementUnit[]>('/measurement-units', { query: params });
  },
  listProducts(params?: {
    page?: number;
    limit?: number;
    search?: string;
    category_id?: string;
  }): Promise<ApiEnvelope<FoodProduct[]>> {
    return apiRequest<FoodProduct[]>('/food-products', { query: params });
  },
  listStorageLocations(
    householdId: string,
    params?: { include_archived?: boolean },
  ): Promise<ApiEnvelope<StorageLocation[]>> {
    return apiRequest<StorageLocation[]>(`/households/${householdId}/storage-locations`, {
      query: params,
    });
  },
  createStorageLocation(
    householdId: string,
    payload: CreateStorageLocationRequest,
  ): Promise<ApiEnvelope<StorageLocation>> {
    return apiRequest<StorageLocation>(`/households/${householdId}/storage-locations`, {
      method: 'POST',
      body: payload,
    });
  },
  updateStorageLocation(
    locationId: string,
    payload: UpdateStorageLocationRequest,
  ): Promise<ApiEnvelope<StorageLocation>> {
    return apiRequest<StorageLocation>(`/storage-locations/${locationId}`, {
      method: 'PATCH',
      body: payload,
    });
  },
  archiveStorageLocation(locationId: string): Promise<ApiEnvelope<void>> {
    return apiRequest<void>(`/storage-locations/${locationId}`, { method: 'DELETE' });
  },
};

// ============================================================================
// Inventory & Transactions
// ============================================================================
export const inventoryApi = {
  list(householdId: string, params?: ListInventoryParams): Promise<ApiEnvelope<InventoryItem[]>> {
    return apiRequest<InventoryItem[]>(`/households/${householdId}/inventory`, {
      query: params as Record<string, string | number | boolean | undefined | null>,
    });
  },
  create(
    householdId: string,
    payload: CreateInventoryItemRequest,
  ): Promise<ApiEnvelope<InventoryItem>> {
    const idempotencyKey = payload.idempotency_key ?? createIdempotencyKey();
    return apiRequest<InventoryItem>(`/households/${householdId}/inventory`, {
      method: 'POST',
      body: { ...payload, idempotency_key: idempotencyKey },
      idempotencyKey,
    });
  },
  get(itemId: string): Promise<ApiEnvelope<InventoryItem>> {
    return apiRequest<InventoryItem>(`/inventory/${itemId}`);
  },
  update(itemId: string, payload: UpdateInventoryItemRequest): Promise<ApiEnvelope<InventoryItem>> {
    return apiRequest<InventoryItem>(`/inventory/${itemId}`, { method: 'PATCH', body: payload });
  },
  archive(itemId: string): Promise<ApiEnvelope<void>> {
    return apiRequest<void>(`/inventory/${itemId}`, { method: 'DELETE' });
  },
  restore(itemId: string): Promise<ApiEnvelope<InventoryItem>> {
    return apiRequest<InventoryItem>(`/inventory/${itemId}/restore`, { method: 'POST' });
  },
  recordConsumption(
    itemId: string,
    payload: CreateConsumptionRequest,
  ): Promise<ApiEnvelope<StockMutationResult>> {
    const idempotencyKey = payload.idempotency_key ?? createIdempotencyKey();
    return apiRequest<StockMutationResult>(`/inventory/${itemId}/consumption-records`, {
      method: 'POST',
      body: { ...payload, idempotency_key: idempotencyKey },
      idempotencyKey,
    });
  },
  recordWaste(
    itemId: string,
    payload: CreateWasteRequest,
  ): Promise<ApiEnvelope<StockMutationResult>> {
    const idempotencyKey = payload.idempotency_key ?? createIdempotencyKey();
    return apiRequest<StockMutationResult>(`/inventory/${itemId}/waste-records`, {
      method: 'POST',
      body: { ...payload, idempotency_key: idempotencyKey },
      idempotencyKey,
    });
  },
  adjustStock(
    itemId: string,
    payload: CreateAdjustmentRequest,
  ): Promise<ApiEnvelope<StockMutationResult>> {
    const idempotencyKey = payload.idempotency_key ?? createIdempotencyKey();
    return apiRequest<StockMutationResult>(`/inventory/${itemId}/adjustments`, {
      method: 'POST',
      body: { ...payload, idempotency_key: idempotencyKey },
      idempotencyKey,
    });
  },
  listTransactions(
    itemId: string,
    params?: { page?: number; limit?: number; transaction_type?: string; order?: 'asc' | 'desc' },
  ): Promise<ApiEnvelope<InventoryTransaction[]>> {
    return apiRequest<InventoryTransaction[]>(`/inventory/${itemId}/transactions`, { query: params });
  },
  listConsumptionHistory(
    householdId: string,
    params?: { page?: number; limit?: number; start_date?: string; end_date?: string },
  ): Promise<ApiEnvelope<InventoryTransaction[]>> {
    return apiRequest<InventoryTransaction[]>(`/households/${householdId}/consumption-history`, {
      query: params,
    });
  },
  listWasteHistory(
    householdId: string,
    params?: {
      page?: number;
      limit?: number;
      start_date?: string;
      end_date?: string;
      reason?: WasteReason;
    },
  ): Promise<ApiEnvelope<InventoryTransaction[]>> {
    return apiRequest<InventoryTransaction[]>(`/households/${householdId}/waste-history`, {
      query: params,
    });
  },
};

// ============================================================================
// Expiry Intelligence & Planner
// ============================================================================
export const expiryApi = {
  evaluate(itemId: string, payload?: TriggerEvaluationRequest): Promise<ApiEnvelope<ExpiryEvaluation>> {
    return apiRequest<ExpiryEvaluation>(`/inventory/${itemId}/expiry-evaluations`, {
      method: 'POST',
      body: payload ?? { force: true },
    });
  },
  getLatest(itemId: string): Promise<ApiEnvelope<ExpiryEvaluation>> {
    return apiRequest<ExpiryEvaluation>(`/inventory/${itemId}/expiry-evaluations/latest`);
  },
  listHistory(
    itemId: string,
    params?: { page?: number; limit?: number },
  ): Promise<ApiEnvelope<ExpiryEvaluation[]>> {
    return apiRequest<ExpiryEvaluation[]>(`/inventory/${itemId}/expiry-evaluations`, { query: params });
  },
  getHouseholdPriorities(
    householdId: string,
    params?: { status?: InventoryStatus; priority?: ExpiryPriority },
  ): Promise<ApiEnvelope<HouseholdExpiryPriorities>> {
    return apiRequest<HouseholdExpiryPriorities>(`/households/${householdId}/expiry-priorities`, {
      query: params,
    });
  },
};

export const plannerApi = {
  getRecommendations(
    householdId: string,
    params?: { limit?: number; category_id?: string; storage_location_id?: string },
  ): Promise<ApiEnvelope<PlannerRecommendationsPayload>> {
    return apiRequest<PlannerRecommendationsPayload>(
      `/households/${householdId}/planner/recommendations`,
      { query: params },
    );
  },
};

// ============================================================================
// AI Scanner
// ============================================================================
export const scannerApi = {
  createSession(
    householdId: string,
    payload?: CreateScanSessionRequest,
  ): Promise<ApiEnvelope<ScanSession>> {
    return apiRequest<ScanSession>(`/households/${householdId}/scan-sessions`, {
      method: 'POST',
      body: payload ?? {},
    });
  },
  uploadImage(sessionId: string, file: File): Promise<ApiEnvelope<ScanSession>> {
    const formData = new FormData();
    formData.append('image', file);
    return apiRequest<ScanSession>(`/scan-sessions/${sessionId}/image`, {
      method: 'POST',
      body: formData,
    });
  },
  analyze(sessionId: string): Promise<ApiEnvelope<ScanSession>> {
    return apiRequest<ScanSession>(`/scan-sessions/${sessionId}/analyze`, {
      method: 'POST',
    });
  },
  getSession(sessionId: string): Promise<ApiEnvelope<ScanSessionDetail>> {
    return apiRequest<ScanSessionDetail>(`/scan-sessions/${sessionId}`);
  },
  confirm(sessionId: string, payload: ConfirmScanRequest): Promise<ApiEnvelope<ConfirmScanResult>> {
    const idempotencyKey = payload.idempotency_key ?? createIdempotencyKey();
    return apiRequest<ConfirmScanResult>(`/scan-sessions/${sessionId}/confirm`, {
      method: 'POST',
      body: { ...payload, idempotency_key: idempotencyKey },
      idempotencyKey,
    });
  },
  cancel(sessionId: string): Promise<ApiEnvelope<ScanSession>> {
    return apiRequest<ScanSession>(`/scan-sessions/${sessionId}/cancel`, {
      method: 'POST',
    });
  },
};

// ============================================================================
// Analytics & Notifications
// ============================================================================
export const analyticsApi = {
  getHouseholdOverview(
    householdId: string,
    params?: { period?: AnalyticsPeriod; start_date?: string; end_date?: string },
  ): Promise<ApiEnvelope<HouseholdAnalyticsOverview>> {
    return apiRequest<HouseholdAnalyticsOverview>(
      `/households/${householdId}/analytics/overview`,
      { query: params },
    );
  },
  getHouseholdConsumption(
    householdId: string,
    params?: {
      period?: AnalyticsPeriod;
      start_date?: string;
      end_date?: string;
      group_by?: 'day' | 'week' | 'category' | 'member';
    },
  ): Promise<ApiEnvelope<ConsumptionAnalytics>> {
    return apiRequest<ConsumptionAnalytics>(
      `/households/${householdId}/analytics/consumption`,
      { query: params },
    );
  },
  getHouseholdWaste(
    householdId: string,
    params?: {
      period?: AnalyticsPeriod;
      start_date?: string;
      end_date?: string;
      group_by?: 'day' | 'week' | 'category' | 'reason' | 'member';
    },
  ): Promise<ApiEnvelope<WasteAnalytics>> {
    return apiRequest<WasteAnalytics>(`/households/${householdId}/analytics/waste`, {
      query: params,
    });
  },
  getPersonalOverview(params?: {
    period?: AnalyticsPeriod;
    start_date?: string;
    end_date?: string;
    household_id?: string;
  }): Promise<ApiEnvelope<PersonalAnalyticsOverview>> {
    return apiRequest<PersonalAnalyticsOverview>('/users/me/analytics/overview', { query: params });
  },
};

export const notificationsApi = {
  list(params?: {
    page?: number;
    limit?: number;
    unread_only?: boolean;
    household_id?: string;
    notification_type?: NotificationType;
  }): Promise<ApiEnvelope<Notification[]>> {
    return apiRequest<Notification[]>('/notifications', { query: params });
  },
  markRead(notificationId: string): Promise<ApiEnvelope<Notification>> {
    return apiRequest<Notification>(`/notifications/${notificationId}/read`, { method: 'PATCH' });
  },
  markAllRead(householdId?: string): Promise<ApiEnvelope<ReadAllNotificationsResult>> {
    return apiRequest<ReadAllNotificationsResult>('/notifications/read-all', {
      method: 'POST',
      body: householdId ? { household_id: householdId } : {},
    });
  },
  getPreferences(): Promise<ApiEnvelope<NotificationPreferences>> {
    return apiRequest<NotificationPreferences>('/notification-preferences');
  },
  updatePreferences(
    payload: UpdateNotificationPreferencesRequest,
  ): Promise<ApiEnvelope<NotificationPreferences>> {
    return apiRequest<NotificationPreferences>('/notification-preferences', {
      method: 'PATCH',
      body: payload,
    });
  },
};
