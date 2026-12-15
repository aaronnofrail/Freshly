package db

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// ErrMissingUserContext is returned when WithUserTx is invoked with uuid.Nil.
var ErrMissingUserContext = errors.New("missing authenticated user context for RLS transaction")

// DBTX is the minimal query execution interface shared by *pgxpool.Pool and pgx.Tx.
type DBTX interface {
	Exec(ctx context.Context, sql string, arguments ...any) (pgconn.CommandTag, error)
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// PoolConfig configures the PostgreSQL connection pool.
type PoolConfig struct {
	DatabaseURL string
	MaxConns    int32
	MinConns    int32
}

// BuildPoolConfig parses DatabaseURL and applies connection pool and PgBouncer transaction-mode defaults.
func BuildPoolConfig(cfg PoolConfig) (*pgxpool.Config, error) {
	poolCfg, err := pgxpool.ParseConfig(cfg.DatabaseURL)
	if err != nil {
		return nil, fmt.Errorf("parse database url: %w", err)
	}
	if cfg.MaxConns > 0 {
		poolCfg.MaxConns = cfg.MaxConns
	}
	if cfg.MinConns >= 0 {
		poolCfg.MinConns = cfg.MinConns
	}
	// Avoid named prepared statement collisions when connecting through a
	// transaction-mode pooler such as Supabase's PgBouncer on port 6543.
	if poolCfg.ConnConfig.Port == 6543 &&
		!strings.Contains(strings.ToLower(cfg.DatabaseURL), "default_query_exec_mode") {
		poolCfg.ConnConfig.DefaultQueryExecMode = pgx.QueryExecModeExec
	}
	poolCfg.MaxConnLifetime = 30 * time.Minute
	poolCfg.MaxConnIdleTime = 5 * time.Minute
	poolCfg.HealthCheckPeriod = 30 * time.Second
	return poolCfg, nil
}

// NewPool creates and verifies a pgxpool.Pool connection pool.
func NewPool(ctx context.Context, cfg PoolConfig) (*pgxpool.Pool, error) {
	poolCfg, err := BuildPoolConfig(cfg)
	if err != nil {
		return nil, err
	}

	pool, err := pgxpool.NewWithConfig(ctx, poolCfg)
	if err != nil {
		return nil, fmt.Errorf("create pgx pool: %w", err)
	}

	pingCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	if err := pool.Ping(pingCtx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("ping database: %w", err)
	}

	return pool, nil
}

// Ping verifies database connectivity.
func Ping(ctx context.Context, pool *pgxpool.Pool) error {
	if pool == nil {
		return errors.New("database pool is nil")
	}
	return pool.Ping(ctx)
}

// WithTx executes fn inside an explicit database transaction.
func WithTx(ctx context.Context, pool *pgxpool.Pool, fn func(tx pgx.Tx) error) error {
	tx, err := pool.BeginTx(ctx, pgx.TxOptions{})
	if err != nil {
		return fmt.Errorf("begin tx: %w", err)
	}

	defer func() {
		if p := recover(); p != nil {
			_ = tx.Rollback(ctx)
			panic(p)
		}
	}()

	if err := fn(tx); err != nil {
		if rbErr := tx.Rollback(ctx); rbErr != nil && !errors.Is(rbErr, pgx.ErrTxClosed) {
			return fmt.Errorf("tx error (%w); rollback error (%v)", err, rbErr)
		}
		return err
	}

	if err := tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit tx: %w", err)
	}
	return nil
}

// WithUserTx executes fn inside a transaction after establishing transaction-local
// PostgreSQL Row-Level Security context (`app.current_user_id`).
func WithUserTx(ctx context.Context, pool *pgxpool.Pool, userID uuid.UUID, fn func(tx pgx.Tx) error) error {
	if userID == uuid.Nil {
		return ErrMissingUserContext
	}
	return WithTx(ctx, pool, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT set_config('app.current_user_id', $1, true)`, userID.String()); err != nil {
			return fmt.Errorf("set RLS user context: %w", err)
		}
		return fn(tx)
	})
}

// WithUserHouseholdTx executes fn inside a transaction after establishing transaction-local
// PostgreSQL Row-Level Security context (`app.current_user_id` and `app.current_household_id`).
func WithUserHouseholdTx(ctx context.Context, pool *pgxpool.Pool, userID, householdID uuid.UUID, fn func(tx pgx.Tx) error) error {
	if userID == uuid.Nil {
		return ErrMissingUserContext
	}
	return WithTx(ctx, pool, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT set_config('app.current_user_id', $1, true)`, userID.String()); err != nil {
			return fmt.Errorf("set RLS user context: %w", err)
		}
		if householdID != uuid.Nil {
			if _, err := tx.Exec(ctx, `SELECT set_config('app.current_household_id', $1, true)`, householdID.String()); err != nil {
				return fmt.Errorf("set RLS household context: %w", err)
			}
		}
		return fn(tx)
	})
}

// CheckSchemaReady verifies that core schema tables exist in the database.
func CheckSchemaReady(ctx context.Context, pool *pgxpool.Pool) error {
	requiredTables := []string{
		"users",
		"auth_identities",
		"user_sessions",
		"email_verification_tokens",
		"password_reset_tokens",
		"households",
		"household_members",
		"household_invitations",
		"activity_logs",
	}

	var count int
	err := pool.QueryRow(ctx, `
		SELECT COUNT(*)
		FROM information_schema.tables
		WHERE table_schema = 'public'
		  AND table_name = ANY($1)
	`, requiredTables).Scan(&count)
	if err != nil {
		return fmt.Errorf("check schema tables: %w", err)
	}
	if count != len(requiredTables) {
		return fmt.Errorf("database migrations incomplete: expected %d core tables, found %d", len(requiredTables), count)
	}
	return nil
}

// VerifyNonSuperuserRole ensures the connected database role does not bypass RLS.
func VerifyNonSuperuserRole(ctx context.Context, pool *pgxpool.Pool) error {
	var rolSuper, rolBypassRLS bool
	err := pool.QueryRow(ctx, `
		SELECT rolsuper, rolbypassrls
		FROM pg_roles
		WHERE rolname = current_user
	`).Scan(&rolSuper, &rolBypassRLS)
	if err != nil {
		return fmt.Errorf("query current role attributes: %w", err)
	}
	if rolSuper || rolBypassRLS {
		return fmt.Errorf("database role bypasses RLS (rolsuper=%v, rolbypassrls=%v)", rolSuper, rolBypassRLS)
	}
	return nil
}

// IsUniqueViolation reports whether err is a PostgreSQL unique_violation (23505),
// optionally matching a specific constraint name when constraintName is non-empty.
func IsUniqueViolation(err error, constraintName string) bool {
	return isPgErrorCode(err, "23505", constraintName)
}

// IsForeignKeyViolation reports whether err is a PostgreSQL foreign_key_violation (23503).
func IsForeignKeyViolation(err error, constraintName string) bool {
	return isPgErrorCode(err, "23503", constraintName)
}

// IsCheckViolation reports whether err is a PostgreSQL check_violation (23514).
func IsCheckViolation(err error, constraintName string) bool {
	return isPgErrorCode(err, "23514", constraintName)
}

func isPgErrorCode(err error, code, constraintName string) bool {
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) {
		return false
	}
	if pgErr.Code != code {
		return false
	}
	if constraintName != "" && pgErr.ConstraintName != constraintName {
		return false
	}
	return true
}
