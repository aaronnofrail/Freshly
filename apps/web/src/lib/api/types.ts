// Strictly aligned with packages/contracts/openapi/openapi.yaml

export type InventoryStatus = 'ACTIVE' | 'DEPLETED' | 'ARCHIVED';

export type TransactionType =
  | 'INITIAL_STOCK'
  | 'CONSUMED'
  | 'WASTED'
  | 'ADJUSTED'
  | 'RESTOCKED';

export type WasteReason =
  | 'EXPIRED'
  | 'QUALITY_DETERIORATION'
  | 'LEFTOVER'
  | 'DAMAGED'
  | 'OTHER'
  | 'UNKNOWN';

export type PackageDateType =
  | 'EXPIRATION'
  | 'BEST_BEFORE'
  | 'USE_BY'
  | 'PRODUCTION'
  | 'PACKED_ON'
  | 'UNKNOWN';

export type ExpiryPriority =
  | 'URGENT_ATTENTION'
  | 'CONSUME_SOON'
  | 'NORMAL'
  | 'UNKNOWN';

export type DateBasis =
  | 'PACKAGE_DATE'
  | 'OPENED_AT'
  | 'PURCHASE_DATE'
  | 'PRODUCTION_DATE'
  | 'ESTIMATED_SHELF_LIFE'
  | 'NONE';

export type HouseholdRole = 'OWNER' | 'MEMBER';
export type HouseholdStatus = 'ACTIVE' | 'ARCHIVED';
export type MembershipStatus = 'ACTIVE' | 'REMOVED' | 'LEFT';
export type InvitationStatus = 'PENDING' | 'ACCEPTED' | 'REJECTED' | 'REVOKED' | 'EXPIRED';
export type UserStatus = 'ACTIVE' | 'PENDING_VERIFICATION' | 'DEACTIVATED' | 'DELETED';

export type StorageCondition =
  | 'REFRIGERATED'
  | 'FROZEN'
  | 'ROOM_TEMPERATURE'
  | 'PANTRY'
  | 'OTHER'
  | 'UNKNOWN';

export type StorageLocationType =
  | 'REFRIGERATOR'
  | 'FREEZER'
  | 'PANTRY'
  | 'CABINET'
  | 'ROOM_TEMPERATURE'
  | 'OTHER';

export type EvaluationStatus = 'COMPLETED' | 'UNKNOWN' | 'FAILED';

export type ScanJobStatus =
  | 'QUEUED'
  | 'PROCESSING'
  | 'REVIEW_REQUIRED'
  | 'COMPLETED'
  | 'CONFIRMED'
  | 'REJECTED'
  | 'CANCELLED'
  | 'FAILED'
  | 'EXPIRED';

export type NotificationType =
  | 'INVENTORY_ATTENTION'
  | 'EXPIRY_PRIORITY_CHANGED'
  | 'HOUSEHOLD_INVITATION'
  | 'SCAN_COMPLETED'
  | 'HOUSEHOLD_ACTIVITY'
  | 'ACCOUNT'
  | 'SYSTEM';

export type UnitDimension = 'MASS' | 'VOLUME' | 'COUNT' | 'PACKAGE';
export type AnalyticsPeriod = '7d' | '30d' | '90d' | 'custom';

export interface PaginationMeta {
  page: number;
  limit: number;
  total_items: number;
  total_pages: number;
  has_next: boolean;
  has_prev: boolean;
}

export interface ResponseMeta {
  request_id?: string;
  timestamp?: string;
  pagination?: PaginationMeta | null;
}

export interface ApiEnvelope<T> {
  data: T;
  meta?: ResponseMeta;
}

export interface ErrorDetail {
  field?: string | null;
  code: string;
  message: string;
}

export interface ErrorObject {
  code: string;
  message: string;
  details: ErrorDetail[];
}

export interface ErrorResponse {
  error: ErrorObject;
}

export interface ActionMessage {
  message: string;
}

export interface User {
  id: string;
  email: string;
  display_name: string;
  avatar_url?: string | null;
  email_verified: boolean;
  status: UserStatus;
  created_at: string;
  updated_at: string;
}

export interface AuthResponse {
  access_token: string;
  refresh_token: string;
  token_type: string;
  expires_in: number;
  user: User;
}

export interface RegisterRequest {
  email: string;
  password: string;
  display_name: string;
}

export interface LoginRequest {
  email: string;
  password: string;
}

export interface GoogleAuthRequest {
  id_token: string;
}

export interface RefreshTokenRequest {
  refresh_token?: string;
}

export interface LogoutRequest {
  refresh_token?: string;
  revoke_all?: boolean;
}

export interface VerifyEmailRequest {
  token: string;
}

export interface ForgotPasswordRequest {
  email: string;
}

export interface ResetPasswordRequest {
  token: string;
  new_password: string;
}

export interface UpdateUserProfileRequest {
  display_name?: string;
  avatar_url?: string | null;
}

export interface DeleteAccountRequest {
  password?: string;
  reason?: string;
}

export interface Household {
  id: string;
  name: string;
  timezone: string;
  created_by: string;
  status: HouseholdStatus;
  my_role?: HouseholdRole | null;
  member_count?: number;
  created_at: string;
  updated_at: string;
  deleted_at?: string | null;
}

export interface CreateHouseholdRequest {
  name: string;
  timezone?: string;
}

export interface UpdateHouseholdRequest {
  name?: string;
  timezone?: string;
}

export interface HouseholdMember {
  id: string;
  household_id: string;
  user_id: string;
  display_name?: string;
  email?: string;
  avatar_url?: string | null;
  role: HouseholdRole;
  membership_status: MembershipStatus;
  joined_at: string;
  created_at: string;
  updated_at: string;
}

export interface UpdateMemberRoleRequest {
  role: HouseholdRole;
}

export interface TransferOwnershipRequest {
  new_owner_user_id: string;
}

export interface HouseholdInvitation {
  id: string;
  household_id: string;
  household_name?: string | null;
  invited_email: string;
  invited_by: string;
  role: HouseholdRole;
  status: InvitationStatus;
  expires_at: string;
  accepted_at?: string | null;
  created_at: string;
}

export interface CreateInvitationRequest {
  invited_email: string;
  role?: HouseholdRole;
}

export interface FoodCategory {
  id: string;
  parent_id?: string | null;
  slug: string;
  name: string;
  sort_order?: number;
}

export interface MeasurementUnit {
  code: string;
  name: string;
  dimension: UnitDimension;
}

export interface FoodProduct {
  id: string;
  category_id: string;
  name: string;
  brand?: string | null;
  description?: string | null;
  default_unit_code?: string | null;
  metadata?: Record<string, unknown>;
  status: 'ACTIVE' | 'ARCHIVED';
}

export interface StorageLocation {
  id: string;
  household_id: string;
  name: string;
  storage_type: StorageLocationType;
  created_at: string;
  updated_at: string;
  archived_at?: string | null;
}

export interface CreateStorageLocationRequest {
  name: string;
  storage_type: StorageLocationType;
}

export interface UpdateStorageLocationRequest {
  name?: string;
  storage_type?: StorageLocationType;
}

export interface ExpiryEvaluation {
  id: string;
  household_id: string;
  inventory_item_id: string;
  evaluation_status: EvaluationStatus;
  priority: ExpiryPriority;
  date_basis: DateBasis;
  evaluated_date?: string | null;
  explanation: string;
  missing_information: string[];
  shelf_life_rule_id?: string | null;
  rule_reference?: string | null;
  rule_version?: string | null;
  input_snapshot?: Record<string, unknown>;
  disclaimer?: string;
  evaluated_at: string;
}

export interface TriggerEvaluationRequest {
  force?: boolean;
  storage_condition_override?: StorageCondition | null;
}

export interface InventoryItem {
  id: string;
  household_id: string;
  food_product_id?: string | null;
  name: string;
  category_id: string;
  category_name?: string | null;
  quantity: number;
  unit: string;
  storage_location_id?: string | null;
  storage_location_name?: string | null;
  storage_condition?: StorageCondition;
  purchase_date?: string | null;
  package_date?: string | null;
  package_date_type: PackageDateType;
  opened_at?: string | null;
  estimated_shelf_life_end?: string | null;
  notes?: string | null;
  status: InventoryStatus;
  priority: ExpiryPriority;
  latest_evaluation?: ExpiryEvaluation | null;
  version: number;
  created_by: string;
  created_at: string;
  updated_at: string;
}

export interface CreateInventoryItemRequest {
  food_product_id?: string | null;
  name: string;
  category_id: string;
  quantity: number;
  unit: string;
  storage_location_id?: string | null;
  storage_condition?: StorageCondition | null;
  purchase_date?: string | null;
  package_date?: string | null;
  package_date_type?: PackageDateType | null;
  opened_at?: string | null;
  notes?: string | null;
  idempotency_key?: string | null;
}

export interface UpdateInventoryItemRequest {
  expected_version?: number;
  food_product_id?: string | null;
  name?: string;
  category_id?: string;
  storage_location_id?: string | null;
  storage_condition?: StorageCondition | null;
  purchase_date?: string | null;
  package_date?: string | null;
  package_date_type?: PackageDateType | null;
  opened_at?: string | null;
  notes?: string | null;
}

export interface InventoryTransaction {
  id: string;
  household_id: string;
  inventory_item_id: string;
  item_name?: string | null;
  transaction_type: TransactionType;
  quantity_delta: number;
  quantity_before: number;
  quantity_after: number;
  unit: string;
  reason?: WasteReason | string | null;
  notes?: string | null;
  actor_user_id: string;
  idempotency_key?: string | null;
  occurred_at?: string;
  metadata?: Record<string, unknown>;
  created_at: string;
}

export interface StockMutationResult {
  item: InventoryItem;
  transaction: InventoryTransaction;
}

export interface CreateConsumptionRequest {
  quantity: number;
  unit: string;
  consumed_at?: string | null;
  notes?: string | null;
  expected_version?: number | null;
  idempotency_key?: string | null;
}

export interface CreateWasteRequest {
  quantity: number;
  unit: string;
  wasted_at?: string | null;
  reason: WasteReason;
  notes?: string | null;
  expected_version?: number | null;
  idempotency_key?: string | null;
}

export interface CreateAdjustmentRequest {
  transaction_type: 'ADJUSTED' | 'RESTOCKED';
  quantity_delta: number;
  unit?: string | null;
  reason?: string | null;
  notes?: string | null;
  expected_version: number;
  idempotency_key?: string | null;
}

export interface HouseholdExpiryPriorities {
  household_id: string;
  summary: {
    urgent_attention: number;
    consume_soon: number;
    normal: number;
    unknown: number;
    unevaluated: number;
  };
  urgent_attention: InventoryItem[];
  consume_soon: InventoryItem[];
  normal: InventoryItem[];
  unknown: InventoryItem[];
  unevaluated: InventoryItem[];
}

export interface PlannerRecommendation {
  inventory_item_id: string;
  item_name: string;
  category_name?: string | null;
  storage_location_name?: string | null;
  available_quantity: number;
  unit: string;
  priority: ExpiryPriority;
  date_basis?: DateBasis | null;
  evaluated_date?: string | null;
  reason: string;
  recommended_action: string;
}

export interface PlannerRecommendationsPayload {
  household_id: string;
  recommendations: PlannerRecommendation[];
  disclaimer: string;
}

export interface CreateScanSessionRequest {
  content_type?: 'image/jpeg' | 'image/png' | 'image/webp';
  file_size_bytes?: number;
  filename?: string;
}

export interface ScanCandidate {
  id: string;
  suggested_name: string;
  suggested_category?: string | null;
  suggested_category_id?: string | null;
  suggested_brand?: string | null;
  suggested_quantity?: number | null;
  suggested_unit?: string | null;
  suggested_package_date?: string | null;
  suggested_package_date_type?: PackageDateType | null;
  confidence: number;
  requires_review: boolean;
  uncertain_fields?: string[];
  extracted_text?: string | null;
}

export interface ScanSession {
  scan_session_id: string;
  household_id: string;
  requested_by: string;
  status: ScanJobStatus;
  upload_url?: string | null;
  upload_expires_at?: string | null;
  image_uploaded?: boolean;
  error_code?: string | null;
  processing_started_at?: string | null;
  processing_completed_at?: string | null;
  expires_at?: string | null;
  created_at: string;
  updated_at: string;
}

export interface ScanSessionDetail extends ScanSession {
  candidates: ScanCandidate[];
  confirmed_inventory_item_id?: string | null;
}

export interface ConfirmScanRequest {
  candidate_id?: string | null;
  food_product_id?: string | null;
  name: string;
  category_id: string;
  quantity: number;
  unit: string;
  storage_location_id?: string | null;
  storage_condition?: StorageCondition | null;
  purchase_date?: string | null;
  package_date?: string | null;
  package_date_type?: PackageDateType | null;
  opened_at?: string | null;
  notes?: string | null;
  idempotency_key?: string | null;
}

export interface ConfirmScanResult {
  scan_session: ScanSession;
  inventory_item: InventoryItem;
  initial_transaction: InventoryTransaction;
}

export interface UnitQuantityTotal {
  unit: string;
  dimension: UnitDimension;
  total_quantity: number;
  transaction_count?: number;
}

export interface DataCompletenessInfo {
  is_complete: boolean;
  has_recorded_activity: boolean;
  notice?: string | null;
}

export interface HouseholdAnalyticsOverview {
  household_id: string;
  timezone: string;
  period: AnalyticsPeriod;
  start_date: string;
  end_date: string;
  active_item_count: number;
  depleted_item_count: number;
  priority_distribution: {
    urgent_attention: number;
    consume_soon: number;
    normal: number;
    unknown: number;
    unevaluated: number;
  };
  consumption_totals: UnitQuantityTotal[];
  waste_totals: UnitQuantityTotal[];
  member_participation: Array<{
    user_id: string;
    display_name: string;
    transaction_count: number;
  }>;
  data_completeness: DataCompletenessInfo;
}

export interface AnalyticsTrendBucket {
  bucket_key: string;
  label: string;
  totals: UnitQuantityTotal[];
}

export interface ConsumptionAnalytics {
  household_id: string;
  timezone: string;
  period: AnalyticsPeriod;
  start_date: string;
  end_date: string;
  totals: UnitQuantityTotal[];
  series: AnalyticsTrendBucket[];
  data_completeness: DataCompletenessInfo;
}

export interface WasteReasonBreakdown {
  reason: WasteReason;
  transaction_count: number;
  totals: UnitQuantityTotal[];
}

export interface WasteAnalytics {
  household_id: string;
  timezone: string;
  period: AnalyticsPeriod;
  start_date: string;
  end_date: string;
  totals: UnitQuantityTotal[];
  by_reason: WasteReasonBreakdown[];
  series: AnalyticsTrendBucket[];
  data_completeness: DataCompletenessInfo;
}

export interface PersonalAnalyticsOverview {
  user_id: string;
  household_id?: string | null;
  period: AnalyticsPeriod;
  start_date: string;
  end_date: string;
  items_created_count: number;
  consumption_totals: UnitQuantityTotal[];
  waste_totals: UnitQuantityTotal[];
  data_completeness: DataCompletenessInfo;
}

export interface Notification {
  id: string;
  user_id: string;
  household_id?: string | null;
  notification_type: NotificationType;
  title: string;
  message: string;
  reference_type?: string | null;
  reference_id?: string | null;
  read_at?: string | null;
  created_at: string;
}

export interface ReadAllNotificationsResult {
  updated_count: number;
}

export interface NotificationPreferences {
  user_id: string;
  push_enabled: boolean;
  in_app_enabled: boolean;
  expiry_attention_enabled: boolean;
  household_activity_enabled: boolean;
  scan_completed_enabled: boolean;
  reminder_lead_days: number;
  quiet_hours_start?: string | null;
  quiet_hours_end?: string | null;
  updated_at: string;
}

export interface UpdateNotificationPreferencesRequest {
  push_enabled?: boolean;
  in_app_enabled?: boolean;
  expiry_attention_enabled?: boolean;
  household_activity_enabled?: boolean;
  scan_completed_enabled?: boolean;
  reminder_lead_days?: number;
  quiet_hours_start?: string | null;
  quiet_hours_end?: string | null;
}

export interface ListInventoryParams {
  page?: number;
  limit?: number;
  search?: string;
  category_id?: string;
  storage_location_id?: string;
  priority?: ExpiryPriority;
  status?: InventoryStatus;
  sort?: 'created_at' | 'updated_at' | 'name' | 'quantity' | 'package_date' | 'evaluated_date' | 'priority';
  order?: 'asc' | 'desc';
}
