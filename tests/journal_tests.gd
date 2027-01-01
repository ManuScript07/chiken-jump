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
	_test_longest_session()
	_test_frame_pace()
	_test_guard()
	_test_music_clock()
	_test_records_in_slow_motion()
	_test_background()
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
	check(journal.report().contains("crane/1 r1: won 2 in 11.0 s, left 1, 26 s in all"), "wins, the time they took and an attempt that was given up")
	check(journal.report().contains("crane/2 r1: flood 1, 5 s in all"), "a loss belongs to its stage and its reason")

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
	check(journal.report().contains("crane/1 r2: fall 1, 8 s in all"), "a changed route starts its own count, and the report names the route")

func _test_endless_mode() -> void:
	var journal := PlayJournal.new(new_path("endless"))
	var timed := CourseCard.new()
	timed.course_id = "timed"
	var session := RunSession.new()
	journal.follow(session, timed)
	begin(session, true)
	win_stage(session, 6.0)
	session.finish(RunSession.EndReason.BOMB)
	check(journal.report().contains("timed r1: bomb 1, stars 2, 6 s in all"), "an endless run is one entry with its stars")

func _test_damaged_file() -> void:
	var path := new_path("damaged")
	var file := ConfigFile.new()
	file.set_value("crane/1", "won", "many")
	file.set_value("crane/1", "revision", 1)
	file.set_value(PlayJournal.DEVICE, "version", ProjectSettings.get_setting("application/config/version"))
	file.set_value(PlayJournal.DEVICE, "frames", 60)
	file.set_value(PlayJournal.DEVICE, "clock_low", [])
	SaveFile.write(path, file)
	var journal := PlayJournal.new(path)
	journal.note_device(FramePace.new(), 0.97)
	check(journal.report().contains("0.97-0.97") and journal.report().contains("crane/1 r1: 0 s in all"), "values of a wrong kind count as nothing")

## Frames at a steady rate, as the screen would show them.
func _session(seconds: int, rate: int) -> FramePace:
	var pace := FramePace.new()
	pace.begin(60.0)
	for i in seconds * rate + 1:
		pace.frame(1 + i * 1_000_000 / rate)
	return pace

func _test_longest_session() -> void:
	var path := new_path("sessions")
	PlayJournal.new(path).note_device(FramePace.new(), 1.0)
	var journal := PlayJournal.new(path)
	journal.note_device(_session(135, 60), 0.99)
	check(journal.report().contains("by minute: [60, 60, 60], late 0.0 %"), "the journal keeps the frames of a session")
	journal.note_device(_session(20, 30), 0.98)
	check(journal.report().contains("by minute: [60, 60, 60], late 0.0 %") and journal.report().contains("0.98-0.99"), "a short session after a restart does not replace a long one")
	journal.note_device(_session(185, 30), 0.99)
	check(journal.report().contains("by minute: [30, 30, 30]"), "a longer session does")
	journal._file.set_value(PlayJournal.DEVICE, "version", "0.0.1")
	journal.note_device(_session(20, 60), 1.0)
	check(journal.report().contains("by minute: [60], ") and journal.report().contains("1.00-1.00"), "numbers of another version are dropped")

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

func _test_music_clock() -> void:
	var music := MusicPlayer.new()
	check(music.heard_time() == 0.0, "nothing is heard before the music")
	music.theme = MusicPlayer.MAIN
	music.loop_count = 2
	music.track_time = 3.5
	check(absf(music.heard_time() - 2.0 * music.theme.stream.get_length() - 3.5) < 0.001, "the music counts its rounds and the time in the present one")
	music.free()

func _test_records_in_slow_motion() -> void:
	var progress := CourseProgress.new(new_path("slow"))
	check(progress.register(card, 20.0, 5, true) == CourseProgress.RULES.first_clear, "the first finish pays even in slow motion")
	check(progress.best_ms(card) > 0 and progress.record_ms(card) == 0, "the level is finished and waits for a time")
	check(progress.register(card, 30.0, 5) < CourseProgress.RULES.first_clear and progress.record_ms(card) == 30000, "the first honest time is the record, even if it is longer")
	progress.register(card, 10.0, 5, true)
	check(progress.record_ms(card) == 30000, "slow motion cannot beat it")
	progress.register(card, 25.0, 5)
	check(progress.record_ms(card) == 25000, "an honest run can")

## The system may close a game that waits in the background, without a word.
func _test_background() -> void:
	var path := new_path("background")
	var journal := PlayJournal.new(path)
	var session := RunSession.new()
	journal.follow(session, card)
	begin(session)
	journal.suspend()
	check(PlayJournal.new(path).empty, "an attempt that has not begun is no attempt")
	session.tick(7.0)
	session.pause()
	journal.suspend()
	journal.suspend()
	check(PlayJournal.new(path).report().ends_with("crane/1 r1: left 1, 7 s in all"), "a game that was closed in the background leaves its attempt in the journal")
	session.resume()
	session.tick(2.0)
	session.finish(RunSession.EndReason.FALL)
	check(PlayJournal.new(path).report().ends_with("crane/1 r1: fall 1, 9 s in all"), "a game that came back counts the attempt once, with its real end")
	journal.suspend()
	check(PlayJournal.new(path).report().ends_with("crane/1 r1: fall 1, 9 s in all"), "a result in the background changes nothing")

## Plays the part of the sound card, while the game runs at a share of its speed.
class SoundCard extends MusicPlayer:
	var app: GameEntry
	var speed := 1.0
	var _heard := 0.0
	var _seen := 0.0

	func heard_time() -> float:
		var now := app.level.session.elapsed
		_heard += maxf(0.0, now - _seen) / speed
		_seen = now
		return _heard

func _test_in_the_game() -> void:
	var app := preload("res://scenes/game.tscn").instantiate() as GameEntry
	app.progress = CourseProgress.new(new_path("progress"))
	app.record = ArcadeRecord.new(new_path("record"))
	app.ghost_record = ArcadeRecord.new(new_path("ghost"))
	app.options = PlayerOptions.new(new_path("options"))
	var journal_path := new_path("game")
	app.journal = PlayJournal.new(journal_path)
	var sound := SoundCard.new()
	sound.app = app
	app.music.free()
	app.music = sound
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
	app.level.session.finish(RunSession.EndReason.CRUSH)
	await process_frame
	var place := "%s/1 r%d: crush 1, " % [app.courses[0].course_id, app.courses[0].revision]
	check(PlayJournal.new(journal_path).report().contains(place), "the game writes the loss into the journal")
	app.level.restart()
	for i in 40:
		await physics_frame
	app.level.session.pause()
	app._return_to_picker(app.level)
	check(app.journal.report().contains(place + "left 1, "), "going back from the pause ends the attempt")
	await _test_slow_trial(app, sound)
	await _test_slow_arcade(app, sound)
	app.mode_index = app.arcades.size()
	app._start_run(load(app.courses[0].run_path))
	for i in 40:
		await physics_frame
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(PlayJournal.new(journal_path).report().contains(place + "left 2, "), "the attempt is safe before the system closes the game")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._leave_run(app.level)
	check(app.journal.report().contains(place + "left 2, "), "and counts once if the game goes on")
	for i in 30:
		await process_frame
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

func _play(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await physics_frame
	await process_frame

## A trial of one stage at half speed, then at full speed.
func _test_slow_trial(app: GameEntry, sound: SoundCard) -> void:
	var trial := (load(app.courses[1].run_path) as RunMode).duplicate() as RunMode
	trial.stages = trial.stages.slice(0, 1)
	for speed: float in [0.5, 1.0]:
		sound.speed = speed
		app._start_run(trial)
		await _play(2.5)
		var session := app.level.session
		for i in session.targets.size():
			session.collect(i)
		for i in 300:
			if session.state == RunSession.State.FINISHED:
				break
			await physics_frame
		# The result writes its lines one after another.
		for i in 20:
			await process_frame
		var result := app.level.hud.menu
		var honest := speed == 1.0
		check(app.progress.best_ms(trial.card) > 0 and (app.progress.record_ms(trial.card) > 0) == honest, "a trial at speed %.1f is finished, its time %s" % [speed, "counts" if honest else "does not count"])
		check(result.slowed != honest and result.record_label.visible and result.record_label.value == tr(&"BEST_TIME" if honest else &"NO_RECORD"), "and the result says so")
		app._return_to_picker(app.level)
		await process_frame

## Two halves of a run, each with its speed and its stars. Only the end tells whether they count.
func _test_slow_arcade(app: GameEntry, sound: SoundCard) -> void:
	for run: Array in [
		[0.5, 1, 0.5, 1, false, "a slow run sets no record"],
		[1.0, 1, 1.0, 1, true, "an honest run sets one"],
		[1.0, 3, 0.2, 1, false, "a run that slows down takes its stars back"],
		[0.5, 3, 8.0, 0, true, "a run that was only slow at first counts in full"],
	]:
		app._start_run(app.arcades[0])
		var session := app.level.session
		# The hero stands still, and nothing may end the run before its time.
		app.level.player.set_physics_process(false)
		app.level.bombs.process_mode = Node.PROCESS_MODE_DISABLED
		var record := app.record.best
		var stars := 0
		for half in 2:
			sound.speed = run[2 * half]
			await _play(2.5)
			stars += run[2 * half + 1]
			while session.total_stars < stars:
				session.collect(session.collected.find(false))
		session.finish(RunSession.EndReason.CRUSH)
		await process_frame
		var honest: bool = run[4]
		if honest:
			record = stars
		check(app.record.best == record and ArcadeRecord.new(app.record.file_path).best == record, "%s: %d" % [run[5], app.record.best])
		check(app.level.hud.menu.slowed != honest and app.level.hud.menu.new_record == honest, "and the result agrees")
		app._return_to_picker(app.level)
		await process_frame
	app.record.retract(0)
	app._start_run(app.arcades[0])
	sound.speed = 0.5
	await _play(2.5)
	app.level.session.collect(0)
	app.level.session.pause()
	app._return_to_picker(app.level)
	check(app.record.best == 0, "a slow run that was given up sets no record either")
	await process_frame
