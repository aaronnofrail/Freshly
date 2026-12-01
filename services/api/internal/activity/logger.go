package activity

import (
	"context"
	"encoding/json"
	"fmt"

	"github.com/freshly/api/internal/db"
	"github.com/google/uuid"
)

// RecordTx inserts an immutable household activity log entry inside an active transaction.
func RecordTx(
	ctx context.Context,
	exec db.DBTX,
	householdID uuid.UUID,
	actorUserID uuid.UUID,
	activityType string,
	entityType string,
	entityID uuid.UUID,
	metadata map[string]any,
) error {
	if metadata == nil {
		metadata = map[string]any{}
	}
	rawMeta, err := json.Marshal(metadata)
	if err != nil {
		return fmt.Errorf("marshal activity metadata: %w", err)
	}
	if _, err := exec.Exec(ctx, `
		INSERT INTO activity_logs (household_id, actor_user_id, activity_type, entity_type, entity_id, metadata)
		VALUES ($1, $2, $3, $4, $5, $6::jsonb)
	`, householdID, actorUserID, activityType, entityType, entityID, string(rawMeta)); err != nil {
		return fmt.Errorf("insert activity log: %w", err)
	}
	return nil
}
