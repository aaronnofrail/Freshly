'use client';

import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  analyticsApi,
  catalogApi,
  expiryApi,
  householdsApi,
  inventoryApi,
  notificationsApi,
  plannerApi,
  scannerApi,
  usersApi,
} from './endpoints';
import type {
  AnalyticsPeriod,
  ConfirmScanRequest,
  CreateAdjustmentRequest,
  CreateConsumptionRequest,
  CreateHouseholdRequest,
  CreateInventoryItemRequest,
  CreateInvitationRequest,
  CreateStorageLocationRequest,
  CreateWasteRequest,
  ExpiryPriority,
  HouseholdStatus,
  InventoryStatus,
  ListInventoryParams,
  NotificationType,
  TriggerEvaluationRequest,
  UpdateHouseholdRequest,
  UpdateInventoryItemRequest,
  UpdateMemberRoleRequest,
  UpdateNotificationPreferencesRequest,
  UpdateStorageLocationRequest,
  UpdateUserProfileRequest,
} from './types';

export const queryKeys = {
  currentUser: ['current-user'] as const,
  households: (userId?: string, status: HouseholdStatus = 'ACTIVE') =>
    ['households', userId, status] as const,
  householdDetail: (householdId: string) => ['household-detail', householdId] as const,
  householdMembers: (householdId: string) => ['household-members', householdId] as const,
  householdInvitations: (householdId: string) => ['household-invitations', householdId] as const,
  categories: () => ['catalog', 'categories'] as const,
  units: () => ['catalog', 'units'] as const,
  products: (search?: string) => ['catalog', 'products', search ?? ''] as const,
  storageLocations: (householdId: string, includeArchived = false) =>
    ['storage-locations', householdId, includeArchived] as const,
  inventoryList: (householdId: string, params?: ListInventoryParams) =>
    ['inventory', 'list', householdId, params ?? {}] as const,
  inventoryItem: (itemId: string) => ['inventory', 'detail', itemId] as const,
  inventoryTransactions: (itemId: string, page = 1) =>
    ['inventory', 'transactions', itemId, page] as const,
  expiryPriorities: (householdId: string, status: InventoryStatus = 'ACTIVE', priority?: ExpiryPriority) =>
    ['expiry-priorities', householdId, status, priority ?? 'ALL'] as const,
  expiryHistory: (itemId: string) => ['inventory', 'expiry-history', itemId] as const,
  plannerRecommendations: (
    householdId: string,
    params?: { limit?: number; category_id?: string; storage_location_id?: string },
  ) => ['planner', householdId, params ?? {}] as const,
  scanSession: (sessionId: string) => ['scans', 'detail', sessionId] as const,
  analyticsOverview: (
    householdId: string,
    params: { period: AnalyticsPeriod; start_date?: string; end_date?: string },
  ) => ['analytics', 'overview', householdId, params] as const,
  analyticsConsumption: (
    householdId: string,
    params: {
      period: AnalyticsPeriod;
      start_date?: string;
      end_date?: string;
      group_by?: 'day' | 'week' | 'category' | 'member';
    },
  ) => ['analytics', 'consumption', householdId, params] as const,
  analyticsWaste: (
    householdId: string,
    params: {
      period: AnalyticsPeriod;
      start_date?: string;
      end_date?: string;
      group_by?: 'day' | 'week' | 'category' | 'reason' | 'member';
    },
  ) => ['analytics', 'waste', householdId, params] as const,
  personalAnalytics: (params: {
    period: AnalyticsPeriod;
    start_date?: string;
    end_date?: string;
    household_id?: string;
  }) => ['analytics', 'personal', params] as const,
  notifications: (params?: {
    page?: number;
    limit?: number;
    unread_only?: boolean;
    household_id?: string;
    notification_type?: NotificationType;
  }) => ['notifications', 'list', params ?? {}] as const,
  notificationPreferences: () => ['notifications', 'preferences'] as const,
};

// ============================================================================
// Catalog & Storage Locations
// ============================================================================
export function useFoodCategories(enabled = true) {
  return useQuery({
    queryKey: queryKeys.categories(),
    queryFn: () => catalogApi.listCategories(),
    enabled,
    staleTime: 10 * 60_000,
  });
}

export function useMeasurementUnits(enabled = true) {
  return useQuery({
    queryKey: queryKeys.units(),
    queryFn: () => catalogApi.listUnits(),
    enabled,
    staleTime: 10 * 60_000,
  });
}

export function useFoodProducts(search?: string, enabled = true) {
  return useQuery({
    queryKey: queryKeys.products(search),
    queryFn: () => catalogApi.listProducts({ search: search || undefined, limit: 20 }),
    enabled,
    staleTime: 60_000,
  });
}

export function useStorageLocations(householdId: string | null, includeArchived = false) {
  return useQuery({
    queryKey: queryKeys.storageLocations(householdId ?? '', includeArchived),
    queryFn: () => catalogApi.listStorageLocations(householdId!, { include_archived: includeArchived }),
    enabled: Boolean(householdId),
    staleTime: 60_000,
  });
}

export function useCreateStorageLocation(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: CreateStorageLocationRequest) =>
      catalogApi.createStorageLocation(householdId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['storage-locations', householdId] });
    },
  });
}

export function useUpdateStorageLocation(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({
      locationId,
      payload,
    }: {
      locationId: string;
      payload: UpdateStorageLocationRequest;
    }) => catalogApi.updateStorageLocation(locationId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['storage-locations', householdId] });
    },
  });
}

export function useArchiveStorageLocation(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (locationId: string) => catalogApi.archiveStorageLocation(locationId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['storage-locations', householdId] });
    },
  });
}

// ============================================================================
// Inventory & Transactions
// ============================================================================
export function useInventoryList(householdId: string | null, params?: ListInventoryParams) {
  return useQuery({
    queryKey: queryKeys.inventoryList(householdId ?? '', params),
    queryFn: () => inventoryApi.list(householdId!, params),
    enabled: Boolean(householdId),
  });
}

export function useInventoryItem(itemId: string | null) {
  return useQuery({
    queryKey: queryKeys.inventoryItem(itemId ?? ''),
    queryFn: () => inventoryApi.get(itemId!),
    enabled: Boolean(itemId),
  });
}

export function useInventoryTransactions(itemId: string | null, page = 1) {
  return useQuery({
    queryKey: queryKeys.inventoryTransactions(itemId ?? '', page),
    queryFn: () => inventoryApi.listTransactions(itemId!, { page, limit: 20, order: 'desc' }),
    enabled: Boolean(itemId),
  });
}

export function useCreateInventoryItem(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: CreateInventoryItemRequest) => inventoryApi.create(householdId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useUpdateInventoryItem(itemId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: UpdateInventoryItemRequest) => inventoryApi.update(itemId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
    },
  });
}

export function useArchiveInventoryItem() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (itemId: string) => inventoryApi.archive(itemId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useRestoreInventoryItem() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (itemId: string) => inventoryApi.restore(itemId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useRecordConsumption() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ itemId, payload }: { itemId: string; payload: CreateConsumptionRequest }) =>
      inventoryApi.recordConsumption(itemId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useRecordWaste() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ itemId, payload }: { itemId: string; payload: CreateWasteRequest }) =>
      inventoryApi.recordWaste(itemId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useAdjustStock() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ itemId, payload }: { itemId: string; payload: CreateAdjustmentRequest }) =>
      inventoryApi.adjustStock(itemId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

// ============================================================================
// Expiry Intelligence & Planner
// ============================================================================
export function useHouseholdExpiryPriorities(
  householdId: string | null,
  status: InventoryStatus = 'ACTIVE',
) {
  return useQuery({
    queryKey: queryKeys.expiryPriorities(householdId ?? '', status),
    queryFn: () => expiryApi.getHouseholdPriorities(householdId!, { status }),
    enabled: Boolean(householdId),
  });
}

export function useExpiryHistory(itemId: string | null) {
  return useQuery({
    queryKey: queryKeys.expiryHistory(itemId ?? ''),
    queryFn: () => expiryApi.listHistory(itemId!, { page: 1, limit: 10 }),
    enabled: Boolean(itemId),
  });
}

export function useEvaluateExpiry(itemId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload?: TriggerEvaluationRequest) => expiryApi.evaluate(itemId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
    },
  });
}

export function usePlannerRecommendations(
  householdId: string | null,
  params?: { limit?: number; category_id?: string; storage_location_id?: string },
) {
  return useQuery({
    queryKey: queryKeys.plannerRecommendations(householdId ?? '', params),
    queryFn: () => plannerApi.getRecommendations(householdId!, params),
    enabled: Boolean(householdId),
  });
}

// ============================================================================
// AI Scanner
// ============================================================================
export function useScanSession(sessionId: string | null) {
  return useQuery({
    queryKey: queryKeys.scanSession(sessionId ?? ''),
    queryFn: () => scannerApi.getSession(sessionId!),
    enabled: Boolean(sessionId),
    refetchInterval: (query) => {
      const status = query.state.data?.data?.status;
      if (status === 'QUEUED' || status === 'PROCESSING') {
        return 2000;
      }
      return false;
    },
  });
}

export function useConfirmScanSession(sessionId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: ConfirmScanRequest) => scannerApi.confirm(sessionId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['scans', 'detail', sessionId] });
      void qc.invalidateQueries({ queryKey: ['inventory'] });
      void qc.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void qc.invalidateQueries({ queryKey: ['planner'] });
      void qc.invalidateQueries({ queryKey: ['analytics'] });
    },
  });
}

export function useCancelScanSession(sessionId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: () => scannerApi.cancel(sessionId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['scans', 'detail', sessionId] });
    },
  });
}

// ============================================================================
// Analytics
// ============================================================================
export function useHouseholdAnalyticsOverview(
  householdId: string | null,
  params: { period: AnalyticsPeriod; start_date?: string; end_date?: string },
) {
  const customReady =
    params.period !== 'custom' || Boolean(params.start_date && params.end_date);
  return useQuery({
    queryKey: queryKeys.analyticsOverview(householdId ?? '', params),
    queryFn: () => analyticsApi.getHouseholdOverview(householdId!, params),
    enabled: Boolean(householdId) && customReady,
  });
}

export function useHouseholdConsumptionAnalytics(
  householdId: string | null,
  params: {
    period: AnalyticsPeriod;
    start_date?: string;
    end_date?: string;
    group_by?: 'day' | 'week' | 'category' | 'member';
  },
) {
  const customReady =
    params.period !== 'custom' || Boolean(params.start_date && params.end_date);
  return useQuery({
    queryKey: queryKeys.analyticsConsumption(householdId ?? '', params),
    queryFn: () => analyticsApi.getHouseholdConsumption(householdId!, params),
    enabled: Boolean(householdId) && customReady,
  });
}

export function useHouseholdWasteAnalytics(
  householdId: string | null,
  params: {
    period: AnalyticsPeriod;
    start_date?: string;
    end_date?: string;
    group_by?: 'day' | 'week' | 'category' | 'reason' | 'member';
  },
) {
  const customReady =
    params.period !== 'custom' || Boolean(params.start_date && params.end_date);
  return useQuery({
    queryKey: queryKeys.analyticsWaste(householdId ?? '', params),
    queryFn: () => analyticsApi.getHouseholdWaste(householdId!, params),
    enabled: Boolean(householdId) && customReady,
  });
}

export function usePersonalAnalyticsOverview(
  params: {
    period: AnalyticsPeriod;
    start_date?: string;
    end_date?: string;
    household_id?: string;
  },
  enabled = true,
) {
  const customReady =
    params.period !== 'custom' || Boolean(params.start_date && params.end_date);
  return useQuery({
    queryKey: queryKeys.personalAnalytics(params),
    queryFn: () => analyticsApi.getPersonalOverview(params),
    enabled: enabled && customReady,
  });
}

// ============================================================================
// Notifications
// ============================================================================
export function useNotificationsList(params?: {
  page?: number;
  limit?: number;
  unread_only?: boolean;
  household_id?: string;
  notification_type?: NotificationType;
}) {
  return useQuery({
    queryKey: queryKeys.notifications(params),
    queryFn: () => notificationsApi.list(params),
  });
}

export function useMarkNotificationRead() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (notificationId: string) => notificationsApi.markRead(notificationId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['notifications'] });
    },
  });
}

export function useMarkAllNotificationsRead() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (householdId?: string) => notificationsApi.markAllRead(householdId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['notifications'] });
    },
  });
}

export function useNotificationPreferences() {
  return useQuery({
    queryKey: queryKeys.notificationPreferences(),
    queryFn: () => notificationsApi.getPreferences(),
  });
}

export function useUpdateNotificationPreferences() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: UpdateNotificationPreferencesRequest) =>
      notificationsApi.updatePreferences(payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: queryKeys.notificationPreferences() });
    },
  });
}

// ============================================================================
// Households & User Profile
// ============================================================================
export function useHouseholdDetail(householdId: string | null) {
  return useQuery({
    queryKey: queryKeys.householdDetail(householdId ?? ''),
    queryFn: () => householdsApi.get(householdId!),
    enabled: Boolean(householdId),
  });
}

export function useHouseholdMembers(householdId: string | null) {
  return useQuery({
    queryKey: queryKeys.householdMembers(householdId ?? ''),
    queryFn: () => householdsApi.listMembers(householdId!, { status: 'ACTIVE', limit: 50 }),
    enabled: Boolean(householdId),
  });
}

export function useHouseholdInvitations(householdId: string | null, enabled = true) {
  return useQuery({
    queryKey: queryKeys.householdInvitations(householdId ?? ''),
    queryFn: () => householdsApi.listInvitations(householdId!, { limit: 50 }),
    enabled: Boolean(householdId) && enabled,
  });
}

export function useCreateHousehold() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: CreateHouseholdRequest) => householdsApi.create(payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['households'] });
    },
  });
}

export function useUpdateHousehold(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: UpdateHouseholdRequest) => householdsApi.update(householdId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['households'] });
      void qc.invalidateQueries({ queryKey: ['household-detail', householdId] });
    },
  });
}

export function useCreateInvitation(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: CreateInvitationRequest) =>
      householdsApi.createInvitation(householdId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['household-invitations', householdId] });
    },
  });
}

export function useRevokeInvitation(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (invitationId: string) =>
      householdsApi.revokeInvitation(householdId, invitationId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['household-invitations', householdId] });
    },
  });
}

export function useUpdateMemberRole(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ userId, payload }: { userId: string; payload: UpdateMemberRoleRequest }) =>
      householdsApi.updateMemberRole(householdId, userId, payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['household-members', householdId] });
    },
  });
}

export function useRemoveMember(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (userId: string) => householdsApi.removeMember(householdId, userId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['household-members', householdId] });
      void qc.invalidateQueries({ queryKey: ['households'] });
    },
  });
}

export function useTransferOwnership(householdId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (newOwnerUserId: string) =>
      householdsApi.transferOwnership(householdId, { new_owner_user_id: newOwnerUserId }),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['households'] });
      void qc.invalidateQueries({ queryKey: ['household-detail', householdId] });
      void qc.invalidateQueries({ queryKey: ['household-members', householdId] });
    },
  });
}

export function useArchiveHousehold() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (householdId: string) => householdsApi.archive(householdId),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['households'] });
    },
  });
}

export function useUpdateUserProfile() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (payload: UpdateUserProfileRequest) => usersApi.updateCurrentUser(payload),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: queryKeys.currentUser });
    },
  });
}
