class_name CourseProgress
extends RefCounted

const PATH := "user://challenges.cfg"
const PROFILE := "_profile"
const CHECKPOINT_STARS := 5
## In place of a revision: the level is finished, its time is no record.
const UNTIMED := 0
const DAILY := "_daily"
## Dates with a used up task that stay in the profile.
const DAILY_MEMORY := 30
const RULES: RewardRules = preload("res://assets/reward_rules.tres")
# Historical pickup counts must not change when a published course is edited.
const LEGACY_STARS := {"light": 10, "lagoon": 13, "festival": 14, "orbit": 16, "aurora": 19}

signal daily_finished
var storage := SaveStatus.new()

var stars: int:
	get: return _read_count(PROFILE, "stars")
var coins: int:
	get: return _read_count(PROFILE, "coins")
var daily_day: int:
	get: return _read_count(DAILY, "day")
var daily_count: int:
	get: return _read_count(DAILY, "count")
var daily_done: bool:
	get: return _file.get_value(DAILY, "done", false) == true
## Today brings no task, its date is used up.
var daily_rests: bool:
	get: return _file.get_value(DAILY, "rests", false) == true
## Tests set a fixed day here.
var today := -1

var _file: ConfigFile
var _path: String
var _unsaved := 0
var _dirty := false
var _queued := 0

func _init(path: String = PATH) -> void:
	_path = path
	_file = SaveFile.read(path)

func _read_count(section: String, key: String) -> int:
	var value: Variant = _file.get_value(section, key, 0)
	return maxi(0, value) if value is int else 0

func initialize_stars(arcade_best: int) -> void:
	if _file.has_section_key(PROFILE, "stars"):
		return
	var initial := maxi(0, arcade_best)
	for id: String in LEGACY_STARS:
		if _read_count(id, "best_ms") > 0:
			initial += LEGACY_STARS[id]
	_file.set_value(PROFILE, "stars", initial)
	_dirty = true
	flush()

## Profiles from before the wallet get the coins of the levels they finished.
func initialize_wallet() -> void:
	if _file.has_section_key(PROFILE, "coins"):
		return
	_add(&"coins", finished_levels() * RULES.first_clear)
	flush()

func _add(key: StringName, amount: int) -> void:
	_file.set_value(PROFILE, key, _read_count(PROFILE, key) + amount)
	_dirty = true

## Lifetime totals for the statistics, which also move the task of the day.
func count(kind: StringName, amount: int) -> void:
	_add(kind.to_lower(), amount)
	refresh_day()
	if daily_done or daily_rests or DailyTask.kind(daily_day) != kind:
		return
	_file.set_value(DAILY, "count", daily_count + amount)
	if daily_count >= DailyTask.goal(daily_day):
		_file.set_value(DAILY, "done", true)
		_file.set_value(DAILY, "paid", _spent_days())
		_add(&"coins", DailyTask.REWARD)
		daily_finished.emit()

func total(kind: StringName) -> int:
	return _read_count(PROFILE, kind.to_lower())

## Starts the task of a new day. A single day back can be a journey and changes
## nothing. Each date pays once, in whatever order the clock shows them. While paid
## dates lie ahead, today takes the place of the last of them and brings no task.
func refresh_day() -> void:
	var day := DailyTask.today() if today < 0 else today
	if day == daily_day or day == daily_day - 1:
		return
	var spent := _spent_days()
	if not spent.has(day) and not spent.is_empty() and spent.back() > day:
		spent[-1] = day
	_file.set_value(DAILY, "paid", spent)
	_file.set_value(DAILY, "day", day)
	_file.set_value(DAILY, "count", 0)
	_file.set_value(DAILY, "done", false)
	_file.set_value(DAILY, "rests", spent.has(day))
	_dirty = true

## The dates whose task is used up, in order. Version 0.3 kept only the last one.
func _spent_days() -> Array:
	var days := _list(DAILY, "paid").filter(func(date: Variant) -> bool: return date is int)
	if daily_done and not days.has(daily_day):
		days.append(daily_day)
	days.sort()
	return days.slice(-DAILY_MEMORY)

## Coins for active time. The remainder waits for the next run.
func earn_time(seconds: float) -> int:
	var payout := RULES.active_reward(seconds, _read_count(PROFILE, "coin_ms"))
	_file.set_value(PROFILE, "coin_ms", payout.y)
	_add(&"coins", payout.x)
	return payout.x

func owns(item: WardrobeItem) -> bool:
	if item.price > 0:
		return _list(PROFILE, "owned").has(item.id)
	return finished_levels() >= item.levels

func finished_levels() -> int:
	var cleared := 0
	for section in _file.get_sections():
		cleared += int(not section.begins_with("_") and _read_count(section, "best_ms") > 0)
	return cleared

func _list(section: String, key: String) -> Array:
	var value: Variant = _file.get_value(section, key, [])
	return value if value is Array else []

## The coins and the item change in the same write.
func buy(item: WardrobeItem) -> bool:
	if owns(item) or item.price <= 0 or coins < item.price:
		return false
	var was_dirty := _dirty
	var balance := coins
	var wardrobe := _list(PROFILE, "owned")
	_add(&"coins", -item.price)
	_file.set_value(PROFILE, "owned", wardrobe + [item.id])
	if flush():
		return true
	# Keep unrelated, unsaved progress. Never equip an item on a failed write.
	_file.set_value(PROFILE, "coins", balance)
	_file.set_value(PROFILE, "owned", wardrobe)
	_dirty = was_dirty
	if not _dirty:
		storage.set_failed(false)
	return false

func track_timed(session: RunSession) -> void:
	session.star_collected.connect(_collect_timed_star.unbind(2))
	session.wave_completed.connect(checkpoint.unbind(1), CONNECT_DEFERRED)
	session.state_changed.connect(flush.unbind(1))

func _collect_timed_star() -> void:
	count(&"STARS", 1)
	_unsaved += 1
	# A browser can discard the tab without sending a pause or exit event.
	if OS.has_feature("web") or _unsaved % CHECKPOINT_STARS == 0:
		checkpoint.call_deferred()

func best_ms(course: CourseCard) -> int:
	return _read_count(course.course_id, "best_ms")

## The time to beat. A level whose route has changed stays finished, but waits for a
## new time. So does a level that was first finished in slow motion.
func record_ms(course: CourseCard) -> int:
	var revision: Variant = _file.get_value(course.course_id, "revision", 1)
	return best_ms(course) if revision is int and revision == course.revision else 0

func completed(courses: Array[CourseCard]) -> int:
	var count := 0
	for course in courses:
		if best_ms(course) > 0:
			count += 1
	return count

func selected_index(chapter: CampaignChapter) -> int:
	var id := str(_file.get_value("_selection", chapter.id, ""))
	for i in chapter.courses.size():
		if chapter.courses[i].course_id == id:
			return i
	return 0

func remember(chapter: CampaignChapter, index: int) -> void:
	var id := chapter.courses[index].course_id
	if str(_file.get_value("_selection", chapter.id, "")) != id:
		_file.set_value("_selection", chapter.id, id)
		_dirty = true

## Returns the coins for this finish. A run in slow motion counts, but its time does not.
func register(course: CourseCard, elapsed: float, earned_stars: int, slowed := false) -> int:
	# A complete trial earns every stage's pickups, even on a slower replay.
	count(&"STARS", earned_stars)
	count(&"LEVELS", 1)
	var duration := maxi(1, roundi(elapsed * 1000.0))
	var finished := best_ms(course) > 0
	var record := record_ms(course)
	if not finished or not slowed and (record == 0 or duration < record):
		_file.set_value(course.course_id, "best_ms", duration)
		_file.set_value(course.course_id, "revision", UNTIMED if slowed else course.revision)
	# The first time on a changed route is neither a first finish nor an improvement.
	var reward := 0 if finished and (slowed or record == 0) else RULES.finish_bonus(record, duration)
	_add(&"coins", reward)
	if finished:
		reward += earn_time(elapsed)
	flush()
	return reward

## During play. The state change that ends the run repeats it with flush().
func checkpoint() -> void:
	if _dirty and _unsaved != _queued:
		_queued = _unsaved
		SaveFile.write_later(_path, _file)

func flush() -> bool:
	if not _dirty:
		return true
	if not storage.write(_path, _file):
		return false
	_dirty = false
	_unsaved = 0
	_queued = 0
	return true

static func format_time(ms: int) -> String:
	var seconds := ms / 1000
	var hundredths := ms / 10 % 100
	if seconds < 60:
		return String(TranslationServer.translate(&"DURATION_SECONDS")) % [seconds, hundredths]
	return String(TranslationServer.translate(&"DURATION_MINUTES")) % [seconds / 60, seconds % 60, hundredths]
