package db

import (
	"testing"

	"github.com/jackc/pgx/v5"
)

func TestBuildPoolConfigUsesExecModeForTransactionPoolerPort(t *testing.T) {
	cfg, err := BuildPoolConfig(PoolConfig{
		DatabaseURL: "postgres://freshly_app:secret@aws-0-ap-southeast-1.pooler.supabase.com:6543/postgres?sslmode=require",
		MaxConns:    10,
		MinConns:    1,
	})
	if err != nil {
		t.Fatalf("BuildPoolConfig() error = %v", err)
	}
	if cfg.ConnConfig.DefaultQueryExecMode != pgx.QueryExecModeExec {
		t.Fatalf("DefaultQueryExecMode = %v, want %v", cfg.ConnConfig.DefaultQueryExecMode, pgx.QueryExecModeExec)
	}
	if cfg.MaxConns != 10 || cfg.MinConns != 1 {
		t.Fatalf("pool bounds = (%d, %d), want (1, 10)", cfg.MinConns, cfg.MaxConns)
	}
}

func TestBuildPoolConfigRespectsExplicitQueryExecMode(t *testing.T) {
	cfg, err := BuildPoolConfig(PoolConfig{
		DatabaseURL: "postgres://freshly_app:secret@aws-0-ap-southeast-1.pooler.supabase.com:6543/postgres?default_query_exec_mode=simple_protocol",
		MaxConns:    5,
		MinConns:    0,
	})
	if err != nil {
		t.Fatalf("BuildPoolConfig() error = %v", err)
	}
	if cfg.ConnConfig.DefaultQueryExecMode != pgx.QueryExecModeSimpleProtocol {
		t.Fatalf("DefaultQueryExecMode = %v, want %v", cfg.ConnConfig.DefaultQueryExecMode, pgx.QueryExecModeSimpleProtocol)
	}
}

func TestBuildPoolConfigKeepsDefaultModeForDirectPostgresPort(t *testing.T) {
	cfg, err := BuildPoolConfig(PoolConfig{
		DatabaseURL: "postgres://freshly_app:freshly_app@127.0.0.1:5432/freshly_dev?sslmode=disable",
		MaxConns:    20,
		MinConns:    2,
	})
	if err != nil {
		t.Fatalf("BuildPoolConfig() error = %v", err)
	}
	if cfg.ConnConfig.DefaultQueryExecMode != pgx.QueryExecModeCacheStatement {
		t.Fatalf("DefaultQueryExecMode = %v, want %v", cfg.ConnConfig.DefaultQueryExecMode, pgx.QueryExecModeCacheStatement)
	}
}
