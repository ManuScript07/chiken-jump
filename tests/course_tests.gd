extends SceneTree

## Above this height on the wall are the counter and the pause button.
const COUNTER_LINE := 170.0
var failures := 0
var level: ChickenLevel

func row_center(label: SculptedLabel) -> float:
	return label.position.y + label.optical_center_y()

func _check_stage_dot(hud: GameHud) -> void:
	var left := hud.stage_number.get_rect().end.x - ScoreDigits.MARGIN
	var right := hud.score_view.position.x + ScoreDigits.MARGIN
	check(is_equal_approx(hud.stage_dot.x - left, right - hud.stage_dot.x) and hud.stage_dot.x > left, "the dot stands halfway between the stage and the score")

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)

func steps(count: int) -> void:
	for i in count:
		await physics_frame

func wait_for_level(entry: GameEntry, previous: ChickenLevel = null) -> void:
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		if entry.level != null and entry.level != previous:
			return
		OS.delay_msec(1)
		await process_frame
	check(false, "selected level loads")

func wait_for_slide(entry: GameEntry, starting: bool) -> void:
	# Fixed-step headless frames can finish well before the IO thread runs.
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		if entry.front.is_sliding() == starting and not entry.preview._pending:
			return
		OS.delay_msec(1)
		await process_frame
	check(false, "carousel reaches the requested phase")

func android_back() -> void:
	# Observed on Android 16 with Godot 4.8, both callbacks precede the next frame.
	for i in 2:
		root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

func tap(action: String) -> void:
	var hit := level.hud.touch_rect(action)
	var point := hit.get_center() if action == "pause" else Vector2(hit.get_center().x, hit.end.y - 2)
	touch_at(point)

func touch_at(point: Vector2) -> void:
	send_touch(point, true)
	send_touch(point, false)

func send_touch(point: Vector2, pressed: bool, index: int = 1) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func _run() -> void:
	_test_result_times()
	_test_progress_migration()
	await _test_shared_clock()
	await _test_star_checkpoints()
	root.size = Vector2i(540,960)
	var entry := load("res://scenes/game.tscn").instantiate() as GameEntry
	var record_path := "user://arcade-test-%d.cfg" % OS.get_process_id()
	entry.record = ArcadeRecord.new(record_path)
	var progress_path := "user://progress-test-%d.cfg" % OS.get_process_id()
	entry.progress = CourseProgress.new(progress_path)
	var options_path := "user://options-test-%d.cfg" % OS.get_process_id()
	entry.options = PlayerOptions.new(options_path)
	var journal_path := "user://journal-test-%d.cfg" % OS.get_process_id()
	entry.journal = PlayJournal.new(journal_path)
	root.add_child(entry)
	check(entry.screen == GameEntry.Screen.SPLASH and not entry.music.playing, "splash opens silently")
	await steps(100)
	check(entry.screen == GameEntry.Screen.TITLE and not entry.menu.visible, "intro is displayed without menu controls")
	touch_at(Vector2(root.size) * 0.55)
	var key_rect := entry.navigation.keys[0].get_global_rect()
	await steps(10)
	check(entry.menu_reveal > 0.0 and entry.menu_reveal < 1.0 and entry.navigation.keys[0].get_global_rect() == key_rect, "the menu drops behind stationary controls")
	await steps(13)
	check(entry.screen == GameEntry.Screen.MENU and entry.menu.visible, "a touch on the title drops in the main menu")
	var haptic_pulses: Array[int] = []
	entry.ui_feedback.pulse_requested.connect(func(duration: int, _strength: float) -> void: haptic_pulses.append(duration))
	var next_button := entry.navigation.buttons[1].get_global_rect().get_center()
	var next_key := entry.navigation.keys[1]
	send_touch(next_button, true)
	check(entry.menu.selection == 1 and next_key.pressure == 1.0, "touch-down selects the next item and fully depresses the key")
	var button := entry.ui_feedback.button
	check(button.stream == GameFeedback.SELECT_SOUND and haptic_pulses == [22], "touch-down selects the navigation sound and requests one tactile click")
	if AudioServer.get_driver_name() != "Dummy":
		check(button.playing, "the navigation sound starts on touch-down")
	var outside_button := Vector2(12, 80)
	send_touch(outside_button, true, 2)
	send_touch(outside_button, false, 2)
	await steps(12)
	check(next_key.pressure == 1.0 and entry.menu.selection == 1 and haptic_pulses == [22], "holding a menu key leaves it down without repeating the action")
	send_touch(outside_button, false)
	await steps(6)
	check(next_key.pressure == 0.0 and entry.menu.selection == 1 and haptic_pulses == [22], "releasing outside the key raises it without activating it again")
	var row_step := row_center(entry.menu.words[2]) - row_center(entry.menu.words[1])
	var row_type := entry.menu.words[3].point_size
	var confirm := entry.navigation.buttons[2].get_global_rect().get_center()
	touch_at(entry.menu.words[3].get_global_rect().get_center())
	check(entry.menu.page.is_empty() and entry.menu.selection == 1, "touching text does not bypass navigation")
	touch_at(next_button)
	touch_at(next_button)
	send_touch(confirm, true)
	check(entry.menu.page == &"SETTINGS" and button.stream == GameFeedback.PRESS_SOUND, "touch-down opens settings and selects the press sound")
	send_touch(confirm, false)
	check(is_equal_approx(row_center(entry.menu.words[2]) - row_center(entry.menu.words[1]), row_step), "settings retain the main menu row spacing")
	check(is_equal_approx(entry.menu.words[1].point_size, row_type), "settings retain the main menu type size")
	check(entry.menu.page == &"SETTINGS" and not entry.front.visible, "settings suspend the 3D preview")
	for i in 3:
		touch_at(confirm)
		touch_at(next_button)
	var reloaded := PlayerOptions.new(options_path)
	check(not reloaded.enabled.values().has(true), "all three preferences persist")
	check(entry.music.voice().volume_db < -70 and not entry.ui_feedback.sounds_enabled and not entry.ui_feedback.haptics_enabled, "preferences apply immediately")
	# Past the language to the last row.
	touch_at(next_button)
	touch_at(confirm)
	check(entry.menu.page.is_empty() and not entry.front.visible and entry.menu.shade.visible, "return keeps the room suspended behind the menu backdrop")
	touch_at(next_button)
	touch_at(next_button)
	var play_row := confirm
	send_touch(play_row, true)
	check(entry.screen == GameEntry.Screen.MODES, "touch-down opens the mode picker")
	send_touch(play_row, false)
	await steps(10)
	check(entry.navigation.keys[0].get_global_rect() == key_rect, "the same controls stay fixed as the menu slides away")
	await steps(14)
	check(entry.screen == GameEntry.Screen.MODES, "play opens the mode picker")
	var old_installation := entry.front.room.installation
	var mode_click := InputEventMouseButton.new()
	mode_click.button_index = MOUSE_BUTTON_LEFT
	mode_click.position = entry.navigation.buttons[1].get_global_rect().get_center()
	mode_click.pressed = true
	root.push_input(mode_click, true)
	check(entry.mode_index == 1 and entry.modes.mode == entry.ghost_card and next_key.pressure == 1.0, "mouse-down selects the next mode and depresses the key")
	await wait_for_slide(entry, true)
	await steps(12)
	check(entry.front.is_sliding() and entry.front.room.floor_reflection.extra_plain_disk != null, "carousel slides both turntables with the reflection capture")
	check(next_key.pressure == 1.0, "the key stays down while the mouse is held")
	var mode_release := mode_click.duplicate() as InputEventMouseButton
	mode_release.pressed = false
	root.push_input(mode_release, true)
	await steps(20)
	check(next_key.pressure == 0.0, "releasing the mouse raises the key")
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await wait_for_slide(entry, false)
	check(entry.chapter == entry.campaign.chapters[0] and entry.front.room.installation != old_installation, "right selects the course preview")
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await wait_for_slide(entry, false)
	check(entry.modes.lock.visible and entry.front.room.rotor.visible, "locked chapter shows its teaser")
	touch_at(confirm)
	check(entry.screen == GameEntry.Screen.MODES and entry.modes.lock.visible and entry.modes.record_digits.visible and not entry.modes.caption.visible, "confirm leaves the star goal in the carousel")
	touch_at(confirm)
	for i in entry.campaign.chapters.size() - 1:
		touch_at(next_button)
		await wait_for_slide(entry, false)
	check(entry.modes.mode == null and not entry.front.room.rotor.visible, "back is a carousel item with an empty room")
	touch_at(entry.navigation.buttons[2].get_global_rect().get_center())
	await steps(24)
	check(entry.screen == GameEntry.Screen.MENU, "confirming the back item returns to the list")
	touch_at(confirm)
	await steps(24)
	var start_button := entry.navigation.buttons[2].get_global_rect().get_center()
	send_touch(start_button, true)
	await wait_for_level(entry)
	level = entry.level
	var confirm_key := entry.navigation.keys[2]
	check(entry.screen == GameEntry.Screen.RUN and confirm_key.pressure == 1.0 and level.hud.touch_actions.is_empty(), "touch-down on confirm starts the run without carrying the touch into gameplay")
	check(level.hud.keys["left"] == entry.navigation.keys[0], "the level uses the same navigation key instance")
	check(level.session.timed and level.session.remaining == 20.0 and not paused, "confirm starts the timed run")
	check(level.arcade != null and level.field.arcade_rig != null, "the main menu starts the dynamic arcade")
	await steps(12)
	check(confirm_key.pressure == 1.0, "holding confirm through the transition keeps the key down")
	send_touch(start_button, false)
	await steps(6)
	check(confirm_key.pressure == 0.0, "confirm rises when released in the level")
	level.session.collect(0)
	level.session.finish(RunSession.EndReason.TIME)
	check(ArcadeRecord.new(record_path).best == 1, "a finished run saves the arcade record")
	var timed_menu := level.hud.menu
	var score_y := timed_menu.earned_view.get_rect().get_center().y
	check(timed_menu.new_record and timed_menu.heading_key == &"TIME_UP" and timed_menu.heading_view.get_rect().get_center().y < score_y, "the end reason stays above the score on a record")
	check(timed_menu.record_label.visible and timed_menu.record_label.value == tr("NEW_RECORD") and timed_menu.record_label.get_rect().get_center().y > score_y, "record caption follows the timed score")
	check(timed_menu.star_center.x - timed_menu.star_radius > timed_menu.earned_view.get_rect().end.x and is_equal_approx(timed_menu.star_center.y, timed_menu.earned_view.get_rect().get_center().y), "timed record places the star beside the digits")
	timed_menu.pulse_result(1.0)
	check(timed_menu.record_label.tint == GameArt.PALETTE.reward and timed_menu.record_label.scale.x > 1.0 and timed_menu.heading_view.scale == Vector2.ONE, "only the white record caption pulses")
	tap("jump")
	level.session.collect(0)
	level.session.finish(RunSession.EndReason.TIME)
	check(not level.hud.menu.new_record, "equaling the record after restart shows the normal result")
	timed_menu.pulse_result(1.0)
	check(timed_menu.heading_view.scale == Vector2.ONE and not timed_menu.record_label.visible and timed_menu.record_label.scale == Vector2.ONE, "an ordinary result clears the previous record and pulse")
	check(entry.progress.stars == 2 and CourseProgress.new(progress_path).stars == 2, "both timed attempts contribute once")
	check(timed_menu.earned_view.visible and timed_menu.earned_view.value == "1" and not timed_menu.score_view.visible, "timed result shows only this run's score once")
	tap("right")
	check(level.hud.menu.selected_action() == RunMenu.Action.BACK, "back precedes lobby")
	send_touch(start_button, true)
	await steps(5)
	check(not paused and entry.screen == GameEntry.Screen.MODES and entry.modes.best == 1 and entry.level == null, "timed back restores record without carrying held confirm")
	send_touch(start_button, false)
	touch_at(start_button)
	await wait_for_level(entry)
	level = entry.level
	level.session.finish(RunSession.EndReason.TIME)
	tap("left")
	tap("jump")
	await steps(10)
	check(is_instance_valid(level) and entry.menu.get_index() > level.get_index() and entry.menu_reveal > 0.0 and entry.menu_reveal < 1.0, "return animates above the still visible level")
	await steps(16)
	check(not paused and entry.screen == GameEntry.Screen.MENU and entry.menu.visible, "result menu returns directly to the main list")
	touch_at(confirm)
	await steps(24)
	check(entry.modes.best == 1, "mode selector shows the record")
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await steps(6)
	check(entry.modes.mode == entry.ghost_card and entry.modes.best == 0, "the ghost mode shows its own record")
	await steps(24)
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await steps(6)
	check(entry.modes.mode == entry.courses[0] and entry.modes.modulate.a == 1.0, "mode name switches immediately at full opacity")
	await steps(24)
	touch_at(entry.navigation.buttons[2].get_global_rect().get_center())
	await steps(5)
	check(entry.modes.modulate.a == 1.0 and entry.modes.course_index == 0, "course lettering switches without a blackout")
	await steps(22)
	check(is_equal_approx(entry.modes.modulate.a, 1.0) and entry.modes.position.is_zero_approx(), "course lettering settles without drift")
	check(entry.screen == GameEntry.Screen.COURSES and entry.modes.course_index == 0, "course carousel opens on first installation")
	android_back()
	await steps(25)
	check(entry.screen == GameEntry.Screen.MODES, "duplicated Android Back exits only one carousel")
	touch_at(start_button)
	await steps(25)
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await steps(10)
	var trail := entry.modes.trail
	check(trail.index == 1 and trail.source == 0 and trail.phase > 0.0 and trail.phase < 1.0, "the selector travels between two levels")
	check(entry.modes.modulate.a == 1.0 and entry.modes.position.is_zero_approx(), "changing levels keeps text fixed and opaque")
	await steps(20)
	check(trail.phase == 1.0 and entry.modes.mode == entry.courses[1], "the carousel settles on the next course")
	touch_at(entry.navigation.buttons[0].get_global_rect().get_center())
	await steps(30)
	touch_at(entry.navigation.buttons[2].get_global_rect().get_center())
	await wait_for_level(entry)
	level = entry.level
	check(not level.session.timed and level.session.targets.size() == 3 and level.player.allow_air_jump, "course uses fixed goals, no deadline, and two jumps")
	check(is_equal_approx((level.hud.stage_view.model.mesh as TextMesh).depth, ScoreDigits.LETTER_DEPTH),"stage lettering has the same extrusion as the score")
	_check_stage_dot(level.hud)
	_test_course_data()
	await _test_air_jump()
	await _test_retry_and_transition()
	check(entry.progress.stars == 2 and CourseProgress.new(progress_path).stars == 2, "fall, timeout, pause and restart cannot bank partial stages")
	level.restart()
	check(level.session.attempt_stars == 0, "restart forgets earlier stages")
	await _walk_course()
	await steps(5)
	check(ArcadeRecord.new(record_path).best==1,"course pickups do not change the arcade record")
	check(level.hud.menu.reward.visible and level.hud.menu.unlocked_color == &"BERRY", "the first clear shows the actual new color")
	check(level.hud.menu.coins_view.visible and level.hud.menu.earned_coins == 5 and entry.progress.coins == 5, "the first clear pays five coins and shows them")
	check(level.hud.menu.options == [RunMenu.Action.NEXT, RunMenu.Action.RESTART, RunMenu.Action.BACK, RunMenu.Action.LOBBY], "winning preserves Next and adds Back before Lobby")
	var saved := CourseProgress.new(progress_path)
	check(level.hud.menu.score_view.value == CourseProgress.format_time(saved.best_ms(level.mode.card)), "finish and record use the same time format")
	var best := level.hud.menu.record_label
	check(best.visible and best.value == tr("BEST_TIME") and best.tint == GameArt.PALETTE.reward and level.hud.menu.score_view.point_size > 60, "course record highlights the larger time with a yellow caption")
	check(saved.best_ms(level.mode.card) == roundi(level.session.elapsed * 1000), "clear saves actual play time")
	check(saved.stars == 12 and entry.progress.stars == 12, "first win banks all ten pickups and keeps the two timed stars")
	var earned := level.hud.menu.earned_view
	var last_row := level.hud.menu.item_views.back() as PickerLabel
	check(earned.visible and earned.value == "10" and earned.position.y > last_row.get_rect().end.y, "win shows this trial's reward below the last action")
	check(earned.point_size <= level.hud.menu.item_views[0].point_size and earned.get_rect().end.y < level.hud.layout.controls_top, "trial reward fits between the menu and controls")
	level.hud.menu.refresh_layout()
	check(entry.progress.stars == 12, "relayout cannot re-award stars")
	tap("right")
	tap("right")
	tap("jump")
	await steps(5)
	check(entry.screen == GameEntry.Screen.COURSES and entry.modes.record_digits.visible and entry.modes.trail.badges[0], "back from victory shows the updated record and star")
	touch_at(start_button)
	await wait_for_level(entry)
	level = entry.level
	level.session.tick(100.0)
	var seconds_before := entry.progress.total(&"SECONDS")
	for stage in level.mode.stages:
		for i in stage.stars.size():
			level.session.collect(i)
		if not level.hud.finishing:
			entry.progress.flush()
			check(entry.progress.stars == 12 and CourseProgress.new(progress_path).stars == 12, "the wave boundary cannot bank an unfinished trial")
		if level.hud.finishing:
			check(CourseProgress.new(progress_path).stars == 22, "last pickup commits the trial before the result animation")
			var finish_time := level.session.elapsed
			check(CourseProgress.new(progress_path).total(&"SECONDS") == seconds_before + floori(finish_time), "trial time is durable in the same save as the stars")
			check(not level.hud.menu.visible and level.player.visible and not level.player.enabled, "last pickup freezes play without hiding the cube")
			tap("jump")
			await steps(12)
			check(not level.hud.star_flights.is_empty() and not level.hud.menu.visible, "the last star is in flight before the result menu")
			await steps(15)
			check(level.hud.star_flights.is_empty() and level.hud.score_view.visible and not level.hud.menu.visible, "the final total is readable before results")
			check(level.session.elapsed == finish_time, "the celebration does not add time to a trial")
		await steps(75)
		if level.session.end_reason == RunSession.EndReason.COURSE_COMPLETE:
			check(level.player.avatar.self_modulate.a < 0.01, "the cube clears the result time after the last flight")
	check(level.hud.menu.earned_view.value == "10" and entry.progress.stars == 22, "replay earns ten once even without a new record")
	check(entry.progress.total(&"SECONDS") == seconds_before + floori(level.session.elapsed), "opening results cannot double the elapsed time")
	check(not level.hud.menu.reward.visible, "replaying a course does not award a duplicate color")
	check(not level.hud.menu.record_label.visible and not level.hud.menu.personal_best, "a slower finish displays time without a record label")
	check(CourseProgress.new(progress_path).best_ms(level.mode.card) == saved.best_ms(level.mode.card), "a slower finish does not overwrite the record")
	tap("jump")
	await wait_for_level(entry, level)
	check(entry.level.mode.card == entry.courses[1] and not paused, "next starts the next course without returning to lobby")
	await wait_for_level(entry)
	level = entry.level
	level.session.collect(0)
	android_back()
	check(paused, "a duplicated Android Back pauses once")
	await steps(2)
	android_back()
	check(not paused, "the next Android Back resumes once")
	await steps(2)
	level.session.pause()
	check(level.hud.menu.options == [RunMenu.Action.RESUME, RunMenu.Action.RESTART, RunMenu.Action.BACK, RunMenu.Action.LOBBY], "pause exposes four actions in order")
	tap("right")
	tap("right")
	tap("jump")
	await steps(5)
	check(not paused and entry.screen == GameEntry.Screen.COURSES and entry.modes.course_index == 1 and entry.modes.trail.badges == [true, false, false, false, false], "pause back restores current level after Next and a single star on completed course")
	touch_at(start_button)
	await wait_for_level(entry)
	level = entry.level
	level.session.collect(0)
	level.session.finish(RunSession.EndReason.CRUSH)
	check(not level.hud.menu.earned_view.visible and level.hud.menu.score == 0, "failed trials show the reached stage without a reward")
	check(entry.progress.stars == 22 and CourseProgress.new(progress_path).stars == 22, "leaving a trial and losing to crush do not award stars")
	android_back()
	await steps(5)
	check(entry.level == null and entry.screen == GameEntry.Screen.COURSES and entry.modes.course_index == 1, "system Back from result restores selection")
	touch_at(start_button)
	await wait_for_level(entry)
	level = entry.level
	level.session.collect(0)
	level.session.pause()
	level.hud.lobby_pressed.emit()
	await steps(28)
	touch_at(next_button)
	touch_at(confirm)
	touch_at(confirm)
	var wardrobe := entry.menu.wardrobe
	for i in wardrobe.items.size():
		if wardrobe.item().id == "berry":
			break
		touch_at(next_button)
	touch_at(confirm)
	check(PlayerOptions.new(options_path).worn(WardrobeItem.Kind.LOOK).id == "berry", "completion unlocks a persistent second color")
	entry.menu.close_page()
	entry.menu.close_page()
	touch_at(next_button)
	touch_at(confirm)
	check(entry.menu.values[2].value.ends_with("1/%d" % entry.menu.courses.size()), "statistics count unique completions")
	check(entry.menu.values[3].value.ends_with("22") and CourseProgress.new(progress_path).stars == 22, "statistics include only timed pickups and completed trials after lobby exit")
	entry.menu.close_page()
	entry._open_modes()
	await steps(26)
	for via_lobby in [false, true]:
		touch_at(start_button)
		level = entry.level
		await steps(5)
		var before := entry.progress.stars
		level.session.collect(0)
		if via_lobby:
			level.session.remaining = 0.001
			await steps(2)
			check(level.session.hard, "lobby exit also covers hard")
		level.session.collect(1)
		tap("pause")
		check(paused and CourseProgress.new(progress_path).stars == before + 2, "pause writes two timed pickups before wave completion")
		tap("left")
		if not via_lobby:
			tap("left")
		tap("jump")
		await steps(27)
		var screen := GameEntry.Screen.MENU if via_lobby else GameEntry.Screen.MODES
		check(entry.screen == screen and entry.level == null and CourseProgress.new(progress_path).stars == before + 2, "leaving via pause preserves exactly the timed pickups")
	entry.music.stop()
	entry.queue_free()
	await process_frame
	for path: String in [options_path, progress_path, record_path, journal_path]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(path + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + copy))
	# Fixed simulation steps can finish before the audio thread mixes its
	# last buffer. Let the real driver drain before tearing down the engine.
	if AudioServer.get_driver_name() != "Dummy":
		var deadline := Time.get_ticks_msec() + 150
		while Time.get_ticks_msec() < deadline:
			await process_frame
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)

func _test_progress_migration() -> void:
	var path := "user://legacy-progress-%d.cfg" % OS.get_process_id()
	var legacy := ConfigFile.new()
	for course in GameEntry.CATALOG.chapters[0].courses:
		legacy.set_value(course.course_id, "best_ms", 14321)
	legacy.set_value("orbit", "clean", true)
	legacy.save(path)
	var progress := CourseProgress.new(path)
	progress.initialize_stars(22)
	check(progress.stars == 94 and progress.completed(GameEntry.CATALOG.chapters[0].courses) == 5, "old records recover one clear per level plus arcade best")
	var run := RunSession.new()
	progress.track_timed(run)
	run.start(PackedVector2Array([Vector2.ZERO]))
	run.collect(0)
	run.finish(RunSession.EndReason.TIME)
	progress = CourseProgress.new(path)
	progress.initialize_stars(99)
	legacy.load(path)
	check(progress.stars == 95 and legacy.get_value("orbit", "clean", false), "migration is idempotent and preserves legacy medals")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_star_checkpoints() -> void:
	var path := "user://checkpoint-test-%d.cfg" % OS.get_process_id()
	var progress := CourseProgress.new(path)
	progress.initialize_stars(0)
	var session := RunSession.new()
	progress.track_timed(session)
	session.start(PackedVector2Array(), true, true)
	for id in 5:
		session.collect_scheduled_star(id, Vector2.ZERO)
	await process_frame
	check(CourseProgress.new(path).stars == 5, "a continuous scheduled run saves without waiting for a wave boundary")
	session.collect_scheduled_star(5, Vector2.ZERO)
	session.pause()
	check(not session.collect_scheduled_star(6, Vector2.ZERO) and CourseProgress.new(path).stars == 6, "pause saves the partial batch and rejects inactive pickups")
	session.start(PackedVector2Array([Vector2.ZERO, Vector2.ONE]))
	session.collect(0)
	session.collect(0)
	session.finish(RunSession.EndReason.FALL)
	check(CourseProgress.new(path).stars == 7, "a timed fall preserves one pickup despite duplicate contact")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _test_result_times() -> void:
	var original := TranslationServer.get_locale()
	TranslationServer.set_locale("ru")
	check(CourseProgress.format_time(7080) == "7,08 с" and CourseProgress.format_time(59999) == "59,99 с", "sub-minute results show seconds and hundredths")
	check(CourseProgress.format_time(60000) == "1:00,00" and CourseProgress.format_time(125020) == "2:05,02", "minute results include zero-padded seconds")
	TranslationServer.set_locale("en")
	check(CourseProgress.format_time(59999) == "59.99 s" and CourseProgress.format_time(60000) == "1:00.00", "English results switch at exactly one minute")
	TranslationServer.set_locale(original)

func _test_air_jump() -> void:
	await steps(8)
	check(level.player.is_on_floor(),"first stage spawns on a safe support")
	level.player.request_jump()
	await steps(6)
	var first_y := level.player.position.y
	level.player.request_jump()
	await steps(3)
	check(level.player.position.y<first_y and not level.player.air_jump_available,"airborne press spends the additional jump")
	var previous_speed := level.player.velocity.y
	level.player.request_jump()
	await steps(3)
	check(level.player.velocity.y>previous_speed,"third press cannot reset upward speed")
	await steps(80)
	check(level.player.is_on_floor() and level.player.air_jump_available,"landing restores the air jump")

## Every angle that the disk of the stage passes. The first one is the start.
func _angle_of(stage: CourseStage, tick: int) -> float:
	var start := deg_to_rad(stage.start_angle_degrees)
	if stage.sway_degrees > 0.0:
		return start + deg_to_rad(stage.sway_degrees) * sin(tick * TAU / 36.0)
	return start + tick * TAU / 36.0

## One countdown can run through several stages, and a stage can add to it.
func _test_shared_clock() -> void:
	var mode := RunMode.new()
	for data: Array in [[30.0, false], [0.0, true], [25.0, true]]:
		var stage := (load("res://scenes/levels/slope.tres") as CourseStage).duplicate() as CourseStage
		stage.time_limit = data[0]
		stage.keeps_clock = data[1]
		mode.stages.append(stage)
	check(mode.clock_span(0) == 2 and mode.clock_span(2) == 1, "a clock knows how many stages have to fit into it")
	var run := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	run.mode = mode
	root.add_child(run)
	check(run.hud.hint_key == &"ROUTE_HINT", "the goal is explained first")
	await steps(130)
	check(run.hud.stage_hint.visible and run.hud.hint_key == &"CLOCK_STAGES", "then the clock")
	run.restart()
	check(run.hud.hint_key == &"CLOCK_STAGES" and run.hints_read.keys() == [&"ROUTE_HINT"], "a hint that was cut off comes back with the next attempt, one that was read does not")
	run.hints_read.clear()
	run.restart()
	await steps(20)
	run.session.pause()
	check(not run.hud.stage_hint.visible, "a pause hides the hint")
	run.session.resume()
	check(run.hud.stage_hint.visible and run.hud.hint_key == &"ROUTE_HINT", "the game goes on with the same hint")
	await steps(130)
	check(run.hud.stage_hint.visible and run.hud.hint_key == &"CLOCK_STAGES", "and the one that waited is not lost")
	run.session.remaining = 10.0
	for stage in 2:
		for i in run.session.targets.size():
			run.session.collect(i)
		await steps(ChickenLevel.ASSEMBLY_DURATION * 60.0 + 4)
		if stage == 0:
			check(run.session.wave_index == 1 and absf(run.session.remaining - 10.0) < 0.2 and absf(run.session.time_ratio() - 1.0 / 3.0) < 0.02, "the clock stands still between two stages and goes on in the next")
	check(run.session.wave_index == 2 and absf(run.session.remaining - 35.0) < 0.3 and run.session.time_ratio() > 0.99, "the last stage adds its seconds (%.1f)" % run.session.remaining)
	check(run.hud.hint_key == &"CLOCK_MORE" and "25" in run.hud.stage_hint.value, "the added seconds are announced")
	check(run.hud.shown_ratio < 0.5, "the bar does not jump to the new time (%.2f)" % run.hud.shown_ratio)
	await steps(75)
	check(run.hud.shown_ratio > 0.9, "it grows there (%.2f)" % run.hud.shown_ratio)
	var clock := RunSession.new()
	clock.start_stage_clock(25.0, true)
	check(clock.remaining == 25.0 and clock.stage_limit == 25.0, "a shared clock that never began starts with its own seconds")
	run.queue_free()
	await process_frame
	for card in GameEntry.CATALOG.all_courses():
		var stages := (load(card.run_path) as RunMode).stages
		for i in stages.size():
			if stages[i].keeps_clock:
				check(i > 0 and stages[i - 1].time_limit + float(stages[i - 1].keeps_clock) > 0.0 and CourseStage.Goal.LANTERNS not in [stages[i].goal, stages[i - 1].goal], "a shared clock has a beginning in %s %d" % [card.course_id, i + 1])

func _test_course_data() -> void:
	var room := Rect2(Vector2.ZERO,Vector2(level.diorama.scene_viewport.size))
	var texture := Rect2(Vector2.ZERO,Vector2(level.diorama.wall_viewport.size))
	var jump_height := SquarePlayer.JUMP_SPEED*SquarePlayer.JUMP_SPEED/SquarePlayer.GRAVITY
	var starts_clear := true
	var top_visible := true
	var counter_free := true
	var all_stages: Array[CourseStage] = []
	for card in GameEntry.CATALOG.all_courses():
		var course := load(card.run_path) as RunMode
		all_stages.append_array(course.stages)
	for stage in all_stages:
		var stage_visible := true
		var ceiling := INF
		var turns := stage.rotation_degrees_per_second != 0.0 or stage.sway_degrees > 0.0
		var scene := stage.installation.instantiate() as Node3D
		var pieces := LevelDesign.describe_installation(scene)
		var nodes: Array[MeshInstance3D] = []
		nodes.assign(PrimitivePiece.collect(scene))
		var motion := InstallationMotion.bind_scene(scene, nodes)
		if motion:
			var seen := {}
			for seat in motion.seats:
				var valid := seat.number > 0 and seat.number <= stage.stars.size()
				if seat.number == 0:
					valid = stage.goal == CourseStage.Goal.EGGS
				elif seat.number == StarSeat.LAMP:
					valid = stage.goal in [CourseStage.Goal.BEAM, CourseStage.Goal.LANTERNS]
				check(valid and not seen.has(seat.number), "unique target attachment %d in %s" % [seat.number, stage.resource_path])
				seen[seat.number] = true
		var half := SquarePlayer.BODY_SIZE*0.5
		var p := stage.start
		var bounds := PackedVector2Array([p-half,p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)])
		for tick in 36:
			if motion != null:
				motion.sample(tick * 0.35, true)
			var turn := Basis(Vector3.UP, _angle_of(stage, tick))
			for i in pieces.size():
				var solid: bool = pieces[i].solid
				var points: PackedVector3Array = motion.vertices[i] if motion != null and motion.vertices.has(i) else LevelDesign.vertices(pieces[i])
				if solid and tick == 0 and not Geometry2D.intersect_polygons(bounds, LevelDesign.project_vertices(points, turn, Vector3.ZERO)).is_empty():
					printerr("FAIL: spawn ", stage.resource_path, " ", pieces[i].id)
					starts_clear = false
				for phase: float in [0.25, 0.75]:
					var offset := stage.disk_offset_at(phase * stage.disk_period)
					var span := LevelDesign.polygon_bounds(LevelDesign.project_vertices(points, turn, offset))
					if turns or tick == 0:
						ceiling = minf(ceiling, span.position.y)
					if not solid:
						continue
					var apex := span.position.y-half.y-jump_height
					level.diorama.camera.position.y = level.diorama.camera_height_for(apex)
					for x in [span.position.x-22.0,span.end.x+22.0]:
						var point := Vector2(x,apex-22.0)
						var screen := level.diorama.camera.unproject_position(LevelDesign.canvas_to_wall(point))
						if not room.has_point(screen) or not texture.has_point(point + level.diorama.projection_canvas.position):
							if stage_visible:
								printerr("FAIL: camera ", stage.resource_path, " ", pieces[i].id, " ", point, " ", screen)
							stage_visible = false
							top_visible = false
		scene.free()
		if ceiling < COUNTER_LINE:
			printerr("FAIL: counter ", stage.resource_path, " ", ceiling)
			counter_free = false
	level.diorama.camera.position.y = DiskDiorama.CAMERA_REST_Y
	check(starts_clear,"all stage start positions are clear of projected pieces")
	check(top_visible,"double jumps above tall silhouettes fit the wall texture and camera")
	check(counter_free, "no shadow, dark or pale, reaches the counter and the pause button")

func _test_retry_and_transition() -> void:
	level.session.collect(0)
	level.player.position = Vector2(-100,700)
	await steps(2)
	check(paused and level.session.end_reason == RunSession.EndReason.FALL and level.hud.menu.failed_stage == 1, "fall shows first stage defeat")
	tap("jump")
	await steps(1)
	check(not paused and level.session.total_stars == 0 and not level.session.collected.has(true), "restart clears pickups")
	check(level.player.position.distance_to(level.active_stage.start)<3.0 and absf(level.field.angle)<0.04,"retry restores the player and the disc phase")
	for i in level.session.targets.size():
		level.session.collect(i)
	var installation := level.diorama.installation
	check(level.session.awaiting_wave and not level.player.enabled and not level.field.running,"transition locks movement, rotation and pickups")
	tap("pause")
	await steps(70)
	check(level.diorama.installation==installation and level.session.wave_index==0,"pausing freezes the rebuild animation")
	tap("jump")
	await steps(65)
	check(level.session.wave_index==1 and level.session.total_stars==0 and level.diorama.installation!=installation,"finishing the rebuild installs the next stage and its starting state")
	level.session.collect(0)
	level.player.position = Vector2(-100,700)
	await steps(2)
	check(paused and level.hud.menu.failed_stage == 2 and level.hud.menu.selected_action() == RunMenu.Action.RESTART, "fall on second stage waits for restart")
	tap("jump")
	check(level.session.wave_index == 0 and level.session.waves_completed == 0 and level.session.elapsed == 0.0, "restart resets entire course")
	for i in level.session.targets.size():
		level.session.collect(i)
	await steps(65)
	await steps(50)
	var moving := level.session.targets[1]
	check(moving!=level.active_stage.stars[1] and moving.is_equal_approx(level.active_stage.star_position(1,level.field.motion_time)),"bridge star advances along its authored path")
	tap("pause")
	await steps(30)
	check(level.session.targets[1]==moving,"pausing freezes the moving star")
	tap("jump")
	level.field.angular_velocity = 0.21
	level.field.target_angular_velocity = -0.5
	level._hint_direction_change()
	check(level.hud.stage_hint.visible and level.hud.hint_key == &"TURN_HINT", "the first real slowdown before a reversal is explained")
	var warning := level.hud.hint_motion
	level._hint_direction_change()
	check(level.hud.hint_motion == warning, "successive braking frames do not restart the warning")
	for i in level.session.targets.size():
		level.session.collect(i)
	await steps(65)
	check(level.session.wave_index==2 and level.session.has_countdown() and level.hud.meter_view.visible,"the tower starts its own countdown after assembly")
	var time_before := level.session.remaining
	level.session.collect(0)
	check(level.session.remaining==time_before,"course pickups award no time")
	await steps(54)
	var previous_offset := level.field.offset_x
	await steps(1)
	var offset := level.field.offset_x
	var visual_offset := level.diorama.rotor.position.x - LevelDesign.RIG_CENTER.x
	var first := level.diorama.piece_nodes[0] as PrimitivePiece
	var visual_tracks_motion := is_equal_approx(visual_offset, clampf(visual_offset, minf(previous_offset, offset), maxf(previous_offset, offset)))
	var projection_matches := level.field.polygons[0]==LevelDesign.projected_polygon(first.definition(level.diorama.installation),level.field.angle,offset)
	var base_matches := level.field.base_polygon==LevelDesign.projected_disk_polygon(level.field.angle,offset)
	check(absf(offset)>0.02 and projection_matches and base_matches,"tower colliders use the current physics pose")
	check(visual_tracks_motion,"the visible tower follows the latest two disk positions")
	level.session.remaining = 0.001
	await steps(2)
	check(paused and level.session.end_reason == RunSession.EndReason.TIME and level.hud.menu.failed_stage == 3, "last-stage timeout shows defeat")
	tap("jump")
	check(not paused and level.session.wave_index == 0 and not level.session.has_countdown() and absf(level.field.offset_x) < 0.01, "timeout restart resets stage, clock and disc")

func _walk_course() -> void:
	# Drive normal player inputs and let the live controller award every pickup.
	for frame in 4000:
		await physics_frame
		if level.session.state==RunSession.State.FINISHED:
			check(level.session.end_reason==RunSession.EndReason.COURSE_COMPLETE and level.session.waves_completed==3,"all three courses are reachable through normal physics")
			var menu := level.hud.menu
			menu.pulse_result(1.0)
			check(menu.heading_key == &"COURSE_COMPLETE" and menu.heading_view.tint == GameArt.PALETTE.title and menu.heading_view.scale.x > 1.0, "course completion uses the orange victory heading and pulse")
			return
		if level.session.awaiting_wave:
			continue
		var index := level.session.collected.find(false)
		var goal := level.session.targets[index]
		var offset := goal-level.player.position
		level.hud.touch_actions.erase(21)
		if absf(offset.x)>8.0:
			level.hud.touch_actions[21] = "right" if offset.x>0.0 else "left"
		if level.player.is_on_floor() and (absf(offset.x)<105.0 or level.player.is_on_wall()) and frame%52<40:
			level.player.request_jump()
		elif level.player.air_jump_available and not level.player.is_on_floor() and level.player.velocity.y>=-70.0 and offset.y<-16.0 and absf(offset.x)<110.0:
			level.player.request_jump()
	check(false,"normal movement collects every star and completes the course")
