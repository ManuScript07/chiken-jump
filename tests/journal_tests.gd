extends SceneTree

# What the journal keeps, the pace of the frames and the clock against the music.
var failures := 0
var paths: Array[String] = []
var card := CourseCard.new()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func new_path(label: String) -> String:
	paths.append("user://journal-%s-%d.cfg" % [label, OS.get_process_id()])
	return paths[-1]

func _run() -> void:
	card.course_id = "crane"
	_test_outcomes()
	_test_changed_route()
	_test_endless_mode()
	_test_damaged_file()
	_test_frame_pace()
	_test_guard()
	_test_records_in_slow_motion()
	await _test_in_the_game()
	SaveFile.finish_queue()
	for path in paths:
		for suffix: String in ["", SaveFile.BACKUP, SaveFile.TEMP, SaveFile.DAMAGED]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("RESULT: %d failures" % failures)
	quit(failures)

func begin(session: RunSession, timed := false) -> void:
	session.start(PackedVector2Array([Vector2(100, 400), Vector2(300, 400)]), timed)

func win_stage(session: RunSession, seconds: float) -> void:
	session.tick(seconds)
	for i in session.targets.size():
		session.collect(i)

func _test_outcomes() -> void:
	var path := new_path("outcomes")
	var journal := PlayJournal.new(path)
	check(journal.empty, "a new journal is empty")
	var session := RunSession.new()
	journal.follow(session, card)
	begin(session)
	win_stage(session, 12.0)
	session.next_wave(PackedVector2Array([Vector2(200, 400)]))
	session.tick(5.0)
	session.finish(RunSession.EndReason.FLOOD)
	begin(session)
	win_stage(session, 10.0)
	session.finish(RunSession.EndReason.COURSE_COMPLETE)
	begin(session)
	session.tick(3.0)
	session.pause()
	session.resume()
	session.tick(1.0)
	session.pause()
	# A restart from the pause menu. The player leaves the next attempt at once.
	begin(session)
	journal.close()
	journal.close()
	var copy := PlayJournal.new(path)
	check(copy.report() == journal.report() and not copy.empty, "the journal survives a restart of the game")
	check(journal.report().contains("crane/1: won 2 in 11.0 s, left 1, 26 s in all"), "wins, the time they took and an attempt that was given up")
	check(journal.report().contains("crane/2: flood 1, 5 s in all"), "a loss belongs to its stage and its reason")

func _test_changed_route() -> void:
	var journal := PlayJournal.new(new_path("route"))
	var changed := card.duplicate() as CourseCard
	for revision: int in [1, 2]:
		changed.revision = revision
		var session := RunSession.new()
		journal.follow(session, changed)
		begin(session)
		session.tick(4.0 * revision)
		session.finish(RunSession.EndReason.FALL)
	check(journal.report().contains("crane/1: fall 1, 8 s in all"), "a changed route starts its own count")

func _test_endless_mode() -> void:
	var journal := PlayJournal.new(new_path("endless"))
	var timed := CourseCard.new()
	timed.course_id = "timed"
	var session := RunSession.new()
	journal.follow(session, timed)
	begin(session, true)
	win_stage(session, 6.0)
	session.finish(RunSession.EndReason.BOMB)
	check(journal.report().contains("timed: bomb 1, stars 2, 6 s in all"), "an endless run is one entry with its stars")

func _test_damaged_file() -> void:
	var path := new_path("damaged")
	var file := ConfigFile.new()
	file.set_value("crane/1", "won", "many")
	file.set_value("crane/1", "revision", 1)
	file.set_value(PlayJournal.DEVICE, "clock_low", [])
	SaveFile.write(path, file)
	var journal := PlayJournal.new(path)
	journal.note_device(FramePace.new(), 0.97)
	check(journal.report().contains("0.97-0.97") and journal.report().contains("crane/1: 0 s in all"), "values of a wrong kind count as nothing")

func _test_frame_pace() -> void:
	var pace := FramePace.new()
	pace.begin(120.0)
	var now := 1
	for second in 75:
		# The phone slows down after the first minute.
		for i in (120 if second < 60 else 60):
			now += 1_000_000 / (120 if second < 60 else 60)
			pace.frame(now)
	check(pace.by_minute() == [120, 60], "frames of every minute and of the one that has begun: %s" % [pace.by_minute()])
	check(absf(pace.late_share() - 900.0 / 8100.0) < 0.01, "late frames: %.3f" % pace.late_share())
	pace.rest()
	now += 500_000
	var late := pace.late_share()
	pace.frame(now)
	check(pace.late_share() == late, "a pause is not a late frame")

func _test_guard() -> void:
	var guard := RunGuard.new()
	check(not guard.slowed(), "nothing is known before the run")
	var music := 30.0
	var run := 0.0
	# Two physics ticks fall on five frames, as on a fast screen.
	for i in 1200:
		run += 1.0 / 60.0 if i % 2 == 0 else 0.0
		music += 1.0 / 120.0
		guard.watch(true, run, music)
	check(absf(guard.pace() - 1.0) < 0.01, "an honest run keeps step with the music: %.3f" % guard.pace())
	for i in 1200:
		music += 1.0 / 120.0
		guard.watch(false, run, music)
	check(absf(guard.pace() - 1.0) < 0.01, "a pause does not count")
	music = 0.0
	guard.watch(true, run, music)
	run += 1.0 / 60.0
	guard.watch(true, run, music + 40.0)
	check(absf(guard.pace() - 1.0) < 0.01, "a new theme and a long sleep do not count either")
	guard.reset()
	music = 0.0
	run = 0.0
	for i in 600:
		run += 0.5 / 60.0
		music += 1.0 / 60.0
		guard.watch(true, run, music)
	check(guard.slowed() and absf(guard.pace() - 0.5) < 0.01, "a game at half speed is noticed: %.2f" % guard.pace())
	guard.reset()
	for i in 600:
		run += 1.0 / 60.0
		music += 1.0 / 60.0
		guard.watch(true, run - (9.0 if i > 590 else 0.0), music)
	check(guard.slowed(), "a time that was written into the memory is noticed")

func _test_records_in_slow_motion() -> void:
	var progress := CourseProgress.new(new_path("slow"))
	check(progress.register(card, 20.0, 5, true) == CourseProgress.RULES.first_clear, "the first finish pays even in slow motion")
	check(progress.best_ms(card) > 0 and progress.record_ms(card) == 0, "the level is finished and waits for a time")
	check(progress.register(card, 30.0, 5) < CourseProgress.RULES.first_clear and progress.record_ms(card) == 30000, "the first honest time is the record, even if it is longer")
	progress.register(card, 10.0, 5, true)
	check(progress.record_ms(card) == 30000, "slow motion cannot beat it")
	progress.register(card, 25.0, 5)
	check(progress.record_ms(card) == 25000, "an honest run can")

func _test_in_the_game() -> void:
	var app := preload("res://scenes/game.tscn").instantiate() as GameEntry
	app.progress = CourseProgress.new(new_path("progress"))
	app.record = ArcadeRecord.new(new_path("record"))
	app.ghost_record = ArcadeRecord.new(new_path("ghost"))
	app.options = PlayerOptions.new(new_path("options"))
	app.journal = PlayJournal.new(new_path("game"))
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._show_menu()
	for i in 30:
		await process_frame
	app.menu.page = &"ABOUT"
	check(app.menu._rows().size() == 1, "an empty journal has no row on the page about us")
	app.menu.page = &""
	app.course_index = 0
	app.mode_index = app.arcades.size()
	app._start_run(load(app.courses[0].run_path))
	for i in 90:
		await physics_frame
	check(not app.guard.slowed() and not app.level.session.slowed, "play without a sound card is not taken for slow motion")
	app.level.session.slowed = true
	app.level.session.finish(RunSession.EndReason.CRUSH)
	await process_frame
	check(app.journal.report().contains("%s/1: crush 1, " % app.courses[0].course_id), "the game writes the loss into the journal")
	check(not app.level.hud.menu.slowed, "a lost attempt says nothing about its speed")
	app.level.restart()
	for i in 40:
		await physics_frame
	app.level.session.pause()
	app._leave_run(app.level)
	await process_frame
	check(app.journal.report().contains("crush 1, left 1, "), "leaving from the pause ends the attempt")
	app.menu.page = &"ABOUT"
	app.menu.selection = 0
	for locale: String in ["ru", "en"]:
		TranslationServer.set_locale(locale)
		check(app.menu._rows()[0] == tr(&"COPY_JOURNAL") and tr(&"COPY_JOURNAL") != "COPY_JOURNAL", "the page about us offers the journal (%s)" % locale)
	app.menu.navigate(0)
	check(app.menu._rows()[0] == tr(&"JOURNAL_COPIED") and app.menu.page == &"ABOUT", "the row confirms the copy")
	app.menu.navigate(1)
	app.menu.navigate(0)
	check(app.menu.page.is_empty(), "the way back is the next row")
	app.menu.confirm_copy(&"JOURNAL_SAVED")
	app.menu.page = &"ABOUT"
	check(app.menu._rows()[0] == tr(&"COPY_JOURNAL"), "an answer of the browser that comes too late changes nothing")
	app.queue_free()
	await process_frame
