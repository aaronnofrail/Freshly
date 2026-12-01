package expiry

import (
	"fmt"
	"math"
	"sort"
	"strings"
	"time"

	"github.com/freshly/api/internal/inventory"
	"github.com/google/uuid"
)

// EvaluateDeterministic executes the pure deterministic Expiry Intelligence rule engine.
// It never guesses missing evidence or averages conflicting rules; incomplete or ambiguous
// evidence produces Priority = UNKNOWN.
func EvaluateDeterministic(in EngineInput, rules []Rule) EngineOutput {
	loc, err := time.LoadLocation(strings.TrimSpace(in.HouseholdTZ))
	if err != nil || loc == nil {
		loc = time.UTC
	}
	nowLocal := in.NowUTC.In(loc)
	today := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)

	storageCond := strings.ToUpper(strings.TrimSpace(in.StorageCondition))
	if storageCond == "" {
		storageCond = "UNKNOWN"
	}
	pkgDateType := strings.ToUpper(strings.TrimSpace(in.PackageDateType))
	if pkgDateType == "" {
		pkgDateType = "UNKNOWN"
	}
	isOpened := in.OpenedAt != nil

	snapshot := map[string]any{
		"name":              in.Name,
		"category_id":       in.CategoryID.String(),
		"category_slug":     in.CategorySlug,
		"storage_condition": storageCond,
		"package_date_type": pkgDateType,
		"is_opened":         isOpened,
		"household_tz":      loc.String(),
		"evaluated_on":      today.Format("2006-01-02"),
	}
	if in.FoodProductID != nil {
		snapshot["food_product_id"] = in.FoodProductID.String()
	}
	if in.PurchaseDate != nil {
		snapshot["purchase_date"] = in.PurchaseDate.Format("2006-01-02")
	}
	if in.PackageDate != nil {
		snapshot["package_date"] = in.PackageDate.Format("2006-01-02")
	}
	if in.OpenedAt != nil {
		snapshot["opened_at"] = in.OpenedAt.UTC().Format(time.RFC3339)
	}

	// Case 1: Printed package date exists, but its date type is UNKNOWN (ambiguous meaning).
	if in.PackageDate != nil && pkgDateType == "UNKNOWN" {
		return EngineOutput{
			EvaluationStatus:   StatusUnknown,
			Priority:           inventory.PriorityUnknown,
			DateBasis:          DateBasisNone,
			Explanation:        "A package date is recorded, but its label type (e.g. Expiration, Best Before, Use By, or Production) is UNKNOWN. Specify the package date type before prioritizing.",
			MissingInformation: []string{"package_date_type"},
			InputSnapshot:      snapshot,
		}
	}

	// Case 2: Manufacturer end-date labels (EXPIRATION, BEST_BEFORE, USE_BY).
	if in.PackageDate != nil && (pkgDateType == "EXPIRATION" || pkgDateType == "BEST_BEFORE" || pkgDateType == "USE_BY") {
		pkgDay := dateInLoc(*in.PackageDate, loc)

		// If the package is still sealed, the printed package date is the direct date basis.
		if !isOpened {
			priority, daysRemaining := classifyDaysRemaining(pkgDay, today)
			return EngineOutput{
				EvaluationStatus:   StatusCompleted,
				Priority:           priority,
				DateBasis:          DateBasisPackageDate,
				EvaluatedDate:      &pkgDay,
				Explanation:        formatPackageDateExplanation(pkgDateType, pkgDay, daysRemaining, priority),
				MissingInformation: []string{},
				InputSnapshot:      snapshot,
			}
		}

		// Package is opened: check if an opened-food rule applies and shortens the window.
		_, daysToPkg := classifyDaysRemaining(pkgDay, today)
		if storageCond == "UNKNOWN" {
			if daysToPkg <= 2 {
				return EngineOutput{
					EvaluationStatus:   StatusCompleted,
					Priority:           inventory.PriorityUrgentAttention,
					DateBasis:          DateBasisPackageDate,
					EvaluatedDate:      &pkgDay,
					Explanation:        fmt.Sprintf("Item is opened and its %s package date (%s) is within %d day(s) or past.", labelForPackageDateType(pkgDateType), pkgDay.Format("2006-01-02"), daysToPkg),
					MissingInformation: []string{"storage_condition"},
					InputSnapshot:      snapshot,
				}
			}
			return EngineOutput{
				EvaluationStatus:   StatusUnknown,
				Priority:           inventory.PriorityUnknown,
				DateBasis:          DateBasisNone,
				Explanation:        "This package has been opened, and storage condition is UNKNOWN. Specify storage conditions so opened shelf-life rules can be evaluated.",
				MissingInformation: []string{"storage_condition"},
				InputSnapshot:      snapshot,
			}
		}

		matchedRule, conflictErr := selectApplicableRule(in, storageCond, true, rules)
		if conflictErr != "" {
			return EngineOutput{
				EvaluationStatus:   StatusUnknown,
				Priority:           inventory.PriorityUnknown,
				DateBasis:          DateBasisNone,
				Explanation:        conflictErr,
				MissingInformation: []string{"rule_conflict_resolution"},
				InputSnapshot:      snapshot,
			}
		}
		if matchedRule == nil {
			if daysToPkg <= 2 {
				return EngineOutput{
					EvaluationStatus:   StatusCompleted,
					Priority:           inventory.PriorityUrgentAttention,
					DateBasis:          DateBasisPackageDate,
					EvaluatedDate:      &pkgDay,
					Explanation:        fmt.Sprintf("Item is opened and its %s package date (%s) requires urgent attention.", labelForPackageDateType(pkgDateType), pkgDay.Format("2006-01-02")),
					MissingInformation: []string{"opened_shelf_life_rule"},
					InputSnapshot:      snapshot,
				}
			}
			return EngineOutput{
				EvaluationStatus:   StatusUnknown,
				Priority:           inventory.PriorityUnknown,
				DateBasis:          DateBasisNone,
				Explanation:        fmt.Sprintf("This package was opened on %s, and no verified opened-food shelf-life rule is available for %s storage. Priority remains UNKNOWN.", in.OpenedAt.In(loc).Format("2006-01-02"), strings.ToLower(strings.ReplaceAll(storageCond, "_", " "))),
				MissingInformation: []string{"opened_shelf_life_rule"},
				InputSnapshot:      snapshot,
			}
		}

		openedLocal := in.OpenedAt.In(loc)
		openedDay := time.Date(openedLocal.Year(), openedLocal.Month(), openedLocal.Day(), 0, 0, 0, 0, loc)
		openedEnd := addRuleDuration(openedDay, *matchedRule.DurationValue, *matchedRule.DurationUnit, loc)

		if openedEnd.Before(pkgDay) {
			priority, daysRemaining := classifyDaysRemaining(openedEnd, today)
			ruleVer := matchedRule.Version
			ruleRef := matchedRule.SourceName
			return EngineOutput{
				EvaluationStatus:   StatusCompleted,
				Priority:           priority,
				DateBasis:          DateBasisOpenedAt,
				EvaluatedDate:      &openedEnd,
				Explanation:        fmt.Sprintf("Opened on %s and stored under %s conditions; estimated opened shelf-life ends %s (%d day(s) remaining) per %s v%d, which is earlier than the printed %s date (%s).", openedDay.Format("2006-01-02"), storageCond, openedEnd.Format("2006-01-02"), daysRemaining, ruleRef, ruleVer, labelForPackageDateType(pkgDateType), pkgDay.Format("2006-01-02")),
				MissingInformation: []string{},
				RuleID:             &matchedRule.ID,
				RuleReference:      &ruleRef,
				RuleVersion:        &ruleVer,
				InputSnapshot:      snapshot,
				SetEstimatedEnd:    true,
			}
		}

		priority, daysRemaining := classifyDaysRemaining(pkgDay, today)
		return EngineOutput{
			EvaluationStatus:   StatusCompleted,
			Priority:           priority,
			DateBasis:          DateBasisPackageDate,
			EvaluatedDate:      &pkgDay,
			Explanation:        formatPackageDateExplanation(pkgDateType, pkgDay, daysRemaining, priority),
			MissingInformation: []string{},
			InputSnapshot:      snapshot,
		}
	}

	// Case 3: Rule-based shelf-life calculation (PRODUCTION/PACKED_ON, OPENED_AT without package end date, or PURCHASE_DATE).
	var (
		startDay  time.Time
		dateBasis string
		hasStart  bool
	)
	if isOpened {
		openedLocal := in.OpenedAt.In(loc)
		startDay = time.Date(openedLocal.Year(), openedLocal.Month(), openedLocal.Day(), 0, 0, 0, 0, loc)
		dateBasis = DateBasisOpenedAt
		hasStart = true
	} else if in.PackageDate != nil && (pkgDateType == "PRODUCTION" || pkgDateType == "PACKED_ON") {
		startDay = dateInLoc(*in.PackageDate, loc)
		dateBasis = DateBasisProductionDate
		hasStart = true
	} else if in.PurchaseDate != nil {
		startDay = dateInLoc(*in.PurchaseDate, loc)
		dateBasis = DateBasisPurchaseDate
		hasStart = true
	}

	if !hasStart {
		missing := []string{"date_information"}
		if storageCond == "UNKNOWN" {
			missing = append(missing, "storage_condition")
		}
		return EngineOutput{
			EvaluationStatus:   StatusUnknown,
			Priority:           inventory.PriorityUnknown,
			DateBasis:          DateBasisNone,
			Explanation:        "Freshly cannot determine consumption priority because no package, opened, or purchase date is recorded.",
			MissingInformation: missing,
			InputSnapshot:      snapshot,
		}
	}

	if storageCond == "UNKNOWN" {
		return EngineOutput{
			EvaluationStatus:   StatusUnknown,
			Priority:           inventory.PriorityUnknown,
			DateBasis:          DateBasisNone,
			Explanation:        "Freshly cannot apply a shelf-life reference because storage condition is UNKNOWN. Assign a storage location or condition.",
			MissingInformation: []string{"storage_condition"},
			InputSnapshot:      snapshot,
		}
	}

	matchedRule, conflictErr := selectApplicableRule(in, storageCond, isOpened, rules)
	if conflictErr != "" {
		return EngineOutput{
			EvaluationStatus:   StatusUnknown,
			Priority:           inventory.PriorityUnknown,
			DateBasis:          DateBasisNone,
			Explanation:        conflictErr,
			MissingInformation: []string{"rule_conflict_resolution"},
			InputSnapshot:      snapshot,
		}
	}
	if matchedRule == nil || matchedRule.DurationValue == nil || matchedRule.DurationUnit == nil {
		missingKey := "shelf_life_rule"
		if isOpened {
			missingKey = "opened_shelf_life_rule"
		}
		return EngineOutput{
			EvaluationStatus:   StatusUnknown,
			Priority:           inventory.PriorityUnknown,
			DateBasis:          DateBasisNone,
			Explanation:        fmt.Sprintf("No verified shelf-life rule matched category %q under %s storage (opened=%v). Priority remains UNKNOWN.", in.CategorySlug, storageCond, isOpened),
			MissingInformation: []string{missingKey},
			InputSnapshot:      snapshot,
		}
	}

	estEnd := addRuleDuration(startDay, *matchedRule.DurationValue, *matchedRule.DurationUnit, loc)
	priority, daysRemaining := classifyDaysRemaining(estEnd, today)
	ruleVer := matchedRule.Version
	ruleRef := matchedRule.SourceName

	return EngineOutput{
		EvaluationStatus:   StatusCompleted,
		Priority:           priority,
		DateBasis:          dateBasis,
		EvaluatedDate:      &estEnd,
		Explanation:        fmt.Sprintf("Estimated shelf-life end is %s (%d day(s) remaining) from %s (%s) plus %d %s under %s storage, referencing %s (v%d).", estEnd.Format("2006-01-02"), daysRemaining, strings.ToLower(strings.ReplaceAll(dateBasis, "_", " ")), startDay.Format("2006-01-02"), *matchedRule.DurationValue, strings.ToLower(*matchedRule.DurationUnit), storageCond, ruleRef, ruleVer),
		MissingInformation: []string{},
		RuleID:             &matchedRule.ID,
		RuleReference:      &ruleRef,
		RuleVersion:        &ruleVer,
		InputSnapshot:      snapshot,
		SetEstimatedEnd:    true,
	}
}

func selectApplicableRule(in EngineInput, storageCond string, isOpened bool, rules []Rule) (*Rule, string) {
	now := in.NowUTC
	var tier1, tier2, tier3 []Rule

	for _, r := range rules {
		if r.EvidenceStatus != "VERIFIED" || r.DurationValue == nil || r.DurationUnit == nil {
			continue
		}
		if r.EffectiveFrom.After(now) || (r.EffectiveUntil != nil && !r.EffectiveUntil.After(now)) {
			continue
		}
		if !strings.EqualFold(r.StorageCondition, storageCond) {
			continue
		}
		if !conditionsMatch(r.ConditionRequirement, isOpened) {
			continue
		}

		if r.FoodProductID != nil && in.FoodProductID != nil && *r.FoodProductID == *in.FoodProductID {
			tier1 = append(tier1, r)
			continue
		}
		if r.FoodProductID == nil && r.FoodSubtype != nil && strings.TrimSpace(*r.FoodSubtype) != "" {
			if (r.CategoryID == nil || *r.CategoryID == in.CategoryID) && matchesSubtype(*r.FoodSubtype, in.Name, in.ProductName) {
				tier2 = append(tier2, r)
			}
			continue
		}
		if r.FoodProductID == nil && (r.FoodSubtype == nil || strings.TrimSpace(*r.FoodSubtype) == "") && r.CategoryID != nil && *r.CategoryID == in.CategoryID {
			tier3 = append(tier3, r)
		}
	}

	candidates := tier1
	if len(candidates) == 0 {
		candidates = tier2
	}
	if len(candidates) == 0 {
		candidates = tier3
	}
	if len(candidates) == 0 {
		return nil, ""
	}

	// Sort deterministically by newest version/effective_from; detect conflicting durations.
	sort.Slice(candidates, func(i, j int) bool {
		if candidates[i].Version != candidates[j].Version {
			return candidates[i].Version > candidates[j].Version
		}
		return candidates[i].EffectiveFrom.After(candidates[j].EffectiveFrom)
	})

	first := candidates[0]
	for _, other := range candidates[1:] {
		if *other.DurationValue != *first.DurationValue || !strings.EqualFold(*other.DurationUnit, *first.DurationUnit) {
			return nil, fmt.Sprintf("Conflicting shelf-life references (%d %s vs %d %s) could not be resolved reliably. Priority remains UNKNOWN.", *first.DurationValue, strings.ToLower(*first.DurationUnit), *other.DurationValue, strings.ToLower(*other.DurationUnit))
		}
	}
	return &first, ""
}

func conditionsMatch(req map[string]any, isOpened bool) bool {
	if len(req) == 0 {
		return true
	}
	if rawOpened, ok := req["opened"]; ok {
		b, isBool := rawOpened.(bool)
		if !isBool || b != isOpened {
			return false
		}
	}
	return true
}

var subtypeAliases = map[string][]string{
	"milk":         {"milk", "skim milk", "whole milk", "oat milk", "almond milk"},
	"yogurt":       {"yogurt", "yoghurt", "kefir"},
	"eggs":         {"egg", "eggs"},
	"poultry":      {"poultry", "chicken", "turkey", "duck"},
	"leafy-greens": {"leafy", "spinach", "lettuce", "kale", "arugula", "greens", "cabbage"},
	"bread":        {"bread", "loaf", "toast", "baguette", "sourdough", "bun", "roll"},
}

func matchesSubtype(subtype string, itemName string, productName *string) bool {
	normSub := strings.ToLower(strings.TrimSpace(subtype))
	if normSub == "" {
		return false
	}
	haystack := strings.ToLower(itemName)
	if productName != nil {
		haystack += " " + strings.ToLower(*productName)
	}
	tokens := subtypeAliases[normSub]
	if len(tokens) == 0 {
		tokens = []string{strings.ReplaceAll(normSub, "-", " "), normSub}
	}
	for _, tok := range tokens {
		if containsWord(haystack, tok) {
			return true
		}
	}
	return false
}

func containsWord(haystack, needle string) bool {
	idx := strings.Index(haystack, needle)
	for idx >= 0 {
		beforeOK := idx == 0 || !isAlphaNum(haystack[idx-1])
		end := idx + len(needle)
		afterOK := end == len(haystack) || !isAlphaNum(haystack[end])
		if beforeOK && afterOK {
			return true
		}
		next := strings.Index(haystack[idx+1:], needle)
		if next < 0 {
			break
		}
		idx = idx + 1 + next
	}
	return false
}

func isAlphaNum(b byte) bool {
	return (b >= 'a' && b <= 'z') || (b >= 'A' && b <= 'Z') || (b >= '0' && b <= '9')
}

func addRuleDuration(start time.Time, value int, unit string, loc *time.Location) time.Time {
	switch strings.ToUpper(strings.TrimSpace(unit)) {
	case "HOURS":
		days := int(math.Ceil(float64(value) / 24.0))
		return start.AddDate(0, 0, days)
	case "DAYS":
		return start.AddDate(0, 0, value)
	case "WEEKS":
		return start.AddDate(0, 0, value*7)
	case "MONTHS":
		return start.AddDate(0, value, 0)
	case "YEARS":
		return start.AddDate(value, 0, 0)
	default:
		return time.Date(start.Year(), start.Month(), start.Day(), 0, 0, 0, 0, loc)
	}
}

func classifyDaysRemaining(targetDay, today time.Time) (string, int) {
	days := int(math.Round(targetDay.Sub(today).Hours() / 24.0))
	switch {
	case days <= 2:
		return inventory.PriorityUrgentAttention, days
	case days <= 7:
		return inventory.PriorityConsumeSoon, days
	default:
		return inventory.PriorityNormal, days
	}
}

func dateInLoc(d time.Time, loc *time.Location) time.Time {
	return time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, loc)
}

func labelForPackageDateType(pdt string) string {
	switch pdt {
	case "EXPIRATION":
		return "Expiration"
	case "BEST_BEFORE":
		return "Best Before"
	case "USE_BY":
		return "Use By"
	default:
		return pdt
	}
}

func formatPackageDateExplanation(pkgDateType string, pkgDay time.Time, daysRemaining int, priority string) string {
	label := labelForPackageDateType(pkgDateType)
	dateStr := pkgDay.Format("2006-01-02")
	switch {
	case daysRemaining < 0:
		return fmt.Sprintf("Printed %s date (%s) passed %d day(s) ago. Marked %s for immediate consumption review.", label, dateStr, -daysRemaining, priority)
	case daysRemaining == 0:
		return fmt.Sprintf("Printed %s date is today (%s). Marked %s for immediate attention.", label, dateStr, priority)
	case daysRemaining <= 2:
		return fmt.Sprintf("Printed %s date (%s) is %d day(s) away. Marked %s.", label, dateStr, daysRemaining, priority)
	case daysRemaining <= 7:
		return fmt.Sprintf("Printed %s date (%s) is %d day(s) away. Prioritized as %s.", label, dateStr, daysRemaining, priority)
	default:
		return fmt.Sprintf("Printed %s date (%s) is %d day(s) away. No higher-urgency threshold reached.", label, dateStr, daysRemaining)
	}
}

// Helper used by tests or callers needing a deterministic UUID check.
var _ = uuid.Nil
