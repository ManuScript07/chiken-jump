class_name DailyTask
extends RefCounted
## One small goal for each calendar day. It pays by itself, nothing to claim.

const REWARD := 10
## Kind and goal. The day picks the row, so every player gets the same task.
const TASKS := [
	[&"STARS", 30], [&"LEVELS", 2], [&"JUMPS", 120], [&"SECONDS", 90],
	[&"STARS", 45], [&"JUMPS", 180], [&"LEVELS", 3], [&"SECONDS", 150],
]

static func today() -> int:
	var date := Time.get_date_dict_from_system()
	return Time.get_unix_time_from_datetime_dict(date) / 86400

static func kind(day: int) -> StringName:
	return TASKS[posmod(day, TASKS.size())][0]

static func goal(day: int) -> int:
	return TASKS[posmod(day, TASKS.size())][1]
