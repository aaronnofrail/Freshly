package expiry

import (
	"testing"
	"time"

	"github.com/google/uuid"
)

func TestEvaluateDeterministicReturnsUnknownWithoutDates(t *testing.T) {
	output := EvaluateDeterministic(EngineInput{
		ItemID:           uuid.New(),
		HouseholdID:      uuid.New(),
		HouseholdTZ:      "UTC",
		Name:             "Mystery Food",
		CategoryID:       uuid.New(),
		CategorySlug:     "other",
		StorageCondition: "UNKNOWN",
		PackageDateType:  "UNKNOWN",
		NowUTC:           time.Date(2026, 12, 2, 12, 0, 0, 0, time.UTC),
	}, nil)

	if output.Priority != "UNKNOWN" {
		t.Fatalf("priority = %q, want UNKNOWN", output.Priority)
	}
	if output.EvaluationStatus != StatusUnknown {
		t.Fatalf("status = %q, want %s", output.EvaluationStatus, StatusUnknown)
	}
	if len(output.MissingInformation) == 0 {
		t.Fatal("missing_information must not be empty")
	}
}

func TestEvaluateDeterministicUsesSealedPackageDate(t *testing.T) {
	packageDate := time.Date(2026, 12, 10, 0, 0, 0, 0, time.UTC)
	output := EvaluateDeterministic(EngineInput{
		ItemID:           uuid.New(),
		HouseholdID:      uuid.New(),
		HouseholdTZ:      "UTC",
		Name:             "Milk",
		CategoryID:       uuid.New(),
		CategorySlug:     "dairy",
		StorageCondition: "REFRIGERATED",
		PackageDate:      &packageDate,
		PackageDateType:  "EXPIRATION",
		NowUTC:           time.Date(2026, 12, 2, 12, 0, 0, 0, time.UTC),
	}, nil)

	if output.Priority != "NORMAL" {
		t.Fatalf("priority = %q, want NORMAL", output.Priority)
	}
	if output.DateBasis != DateBasisPackageDate {
		t.Fatalf("date_basis = %q, want %s", output.DateBasis, DateBasisPackageDate)
	}
}
