class_name RewardRules
extends Resource

@export_range(1, 60000) var milliseconds_per_coin := 12000
@export_range(0, 1000) var first_clear := 5
@export_range(0, 1000) var record_bonus := 2
@export_range(0, 100) var improvement_percent := 3

func finish_bonus(best_ms: int, elapsed_ms: int) -> int:
	if best_ms == 0:
		return first_clear
	if elapsed_ms < best_ms and elapsed_ms * 100 <= best_ms * (100 - improvement_percent):
		return record_bonus
	return 0

## Whole coins and the unused milliseconds that carry over to the next attempt.
func active_reward(seconds: float, remainder: int) -> Vector2i:
	var unit := maxi(1, milliseconds_per_coin)
	var pool := clampi(remainder, 0, unit - 1) + roundi(maxf(0.0, seconds) * 1000.0)
	return Vector2i(pool / unit, pool % unit)
