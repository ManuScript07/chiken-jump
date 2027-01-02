extends SceneTree
## Goes through the pickers, every mode and every level again and again. Some levels are
## played to the end, all are restarted and left while the toys still change places.
## Nothing may stay behind.

const SETTLED := 130
const FLIP := 30

var failures := 0
var app: GameEntry
var _told := {}

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

## The rounds repeat, their messages do not.
func check_once(ok: bool, message: String) -> void:
	if not ok or not _told.has(message):
		_told[message] = true
		check(ok, message)

func _run() -> void:
	app = load("res://scenes/game.tscn").instantiate()
	var path := "user://endurance-%d" % OS.get_process_id()
	app.progress = CourseProgress.new(path + ".progress")
	app.record = ArcadeRecord.new(path + ".record")
	app.ghost_record = ArcadeRecord.new(path + ".ghost")
	app.options = PlayerOptions.new(path + ".options")
	app.journal = PlayJournal.new(path + ".journal")
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._show_menu()
	# The first round fills the caches.
	await _play_everything()
	var before := await _count()
	await _play_everything()
	await _play_everything()
	var after := await _count()
	check(after == before, "objects, nodes and orphans stay the same after two more rounds: %s, %s" % [before, after])
	check(app.journal.report().contains("won 3"), "the levels were really played to the end")
	app.queue_free()
	await process_frame
	for suffix: String in [".progress", ".record", ".ghost", ".options", ".journal"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(path + suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix + copy))
	print("RESULT: %d failures" % failures)
	quit(failures)

func _play_everything() -> void:
	await _browse()
	for index in app.arcades.size():
		await _play(app.arcades[index], index, 0, false)
	for chapter in app.campaign.chapters.size():
		for course in app.campaign.chapters[chapter].courses.size():
			var card := app.campaign.chapters[chapter].courses[course]
			await _play(load(card.run_path), app.arcades.size() + chapter, course, course == 0)

## Past all modes and chapters, then through the levels of the first chapter and back.
func _browse() -> void:
	await _settle()
	app._open_modes()
	await _settle()
	app.mode_index = 0
	await _flip_through(app.arcades.size() + app.campaign.chapters.size() + 1)
	var before := await _count()
	await _flip_through(app.arcades.size() + app.campaign.chapters.size() + 1)
	var after := await _count()
	check_once(after == before, "the carousel keeps one disk: %s, %s" % [before, after])
	for step in app.arcades.size():
		await _flip(1)
	await _flip(0)
	check_once(app.screen == GameEntry.Screen.COURSES, "the first chapter opens")
	app.course_index = 0
	await _flip_through(app.courses.size())
	await _flip(0)
	app.mode_index = app.arcades.size() + app.campaign.chapters.size() - 1
	await _flip(1)
	await _flip(0)
	check_once(app.screen == GameEntry.Screen.MENU, "and the way back leads to the menu")

func _flip_through(steps: int) -> void:
	for step in steps:
		await _flip(1)

func _flip(direction: int) -> void:
	app._navigate(direction)
	await _wait(FLIP)

func _settle() -> void:
	while app._transitioning():
		await process_frame

func _play(mode: RunMode, place: int, course: int, to_the_end: bool) -> void:
	await _settle()
	app.mode_index = place
	app.course_index = course
	app._start_run(mode)
	await _wait(10)
	if not mode.is_timed():
		for stage in mode.stages.size() if to_the_end else 1:
			# As a player ends it: the session stops first.
			app.level.session.awaiting_wave = true
			app.level.session.wave_completed.emit(stage)
			await _wait(SETTLED if to_the_end else 8 + 9 * course)
	app.level.restart()
	await _wait(10)
	app.level.session.pause()
	await process_frame
	app._leave_run(app.level)

func _wait(ticks: int) -> void:
	for tick in ticks:
		await physics_frame

func _count() -> Array[int]:
	await _wait(SETTLED)
	var result: Array[int] = []
	for monitor: Performance.Monitor in [Performance.OBJECT_COUNT, Performance.OBJECT_NODE_COUNT, Performance.OBJECT_ORPHAN_NODE_COUNT]:
		result.append(int(Performance.get_monitor(monitor)))
	return result
