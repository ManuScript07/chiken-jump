class_name GameEntry
extends Control

enum Screen { SPLASH, TITLE, MENU, MODES, COURSES, RUN }

const LEVEL := preload("res://scenes/main.tscn")
const CATALOG: CampaignCatalog = preload("res://assets/campaign.tres")
@export var campaign := CATALOG
@export var timed: RunMode = preload("res://assets/modes/timed.tres")
@export var arcade_profile: ArcadeRules = preload("res://assets/modes/arcade.tres")
@export var ghost_card: CourseCard = preload("res://assets/catalog/ghost.tres")
@export var ghost_rhythm: GhostRhythm = preload("res://assets/modes/ghost_rhythm.tres")

var loader := CourseLoader.new()
var preview := PickerPreview.new()
var _confirm := false
var _starting := false
var chapter: CampaignChapter:
	get:
		var index := mode_index - arcades.size()
		return campaign.chapters[index] if index >= 0 and index < campaign.chapters.size() else null
var courses: Array[CourseCard]:
	get: return chapter.courses if chapter else [] as Array[CourseCard]
var course_index := 0
var progress := CourseProgress.new()
var options := PlayerOptions.new()
var recovery := SaveRecovery.new()

const MENU_TRAVEL_TIME := 0.34

var screen := Screen.SPLASH
var music := MusicPlayer.new()
var ui_feedback := GameFeedback.new()
var record := ArcadeRecord.new()
var ghost_record := ArcadeRecord.new(ArcadeRecord.GHOST_PATH)
var journal := PlayJournal.new()
var frames := FramePace.new()
var guard := RunGuard.new()
## Endless modes stand before the chapters in the picker.
var arcades: Array[RunMode] = []
var arcade_order := ArcadeOrder.new()
var level: ChickenLevel
var front: FrontRoom
var menu := FrontMenu.new()
var modes := ModeMenu.new()
var navigation := NavigationKeys.new()
var title_layer := TitleOverlay.new()
var menu_motion: Tween
var menu_reveal := 0.0
var mode_index := 0
var _last_back_frame := -1
var _jumps := 0
var _run_seconds := 0.0
var _run_open := false
var _daily_paid := false
var _tab: BrowserTab

func _ready() -> void:
	if OS.has_feature("web"):
		_tab = BrowserTab.new()
	if arcade_profile != null:
		timed = timed.duplicate() as RunMode
		timed.arcade = arcade_profile
	# The same rules and toys, only the hero fades away.
	var ghost := timed.duplicate() as RunMode
	ghost.card = ghost_card
	ghost.vanishing = ghost_rhythm
	arcades = [timed, ghost]
	preview.failed.connect(modes.show_failure)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(music)
	add_child(ui_feedback)
	add_child(title_layer)
	add_child(modes)
	modes.hide()
	add_child(menu)
	menu.hide()
	add_child(recovery)
	recovery.watch(progress.storage, progress.flush)
	recovery.watch(record.storage, record.flush)
	recovery.watch(ghost_record.storage, ghost_record.flush)
	recovery.watch(options.storage, options.save)
	progress.initialize_stars(record.best)
	progress.initialize_wallet()
	options.reconcile(progress)
	progress.refresh_day()
	progress.daily_finished.connect(_on_daily_finished)
	menu.bind_profile(options, progress, campaign.all_courses(), record, ghost_record)
	menu.journal = journal
	menu.options_changed.connect(_apply_options)
	_apply_options()
	menu.action_requested.connect(_open_modes)
	menu.action_feedback.connect(_play_menu_sound)
	menu.item_bought.connect(ui_feedback.item_bought)
	menu.copy_requested.connect(_copy_journal)
	add_child(navigation)
	navigation.z_index = 1
	navigation.hide()
	navigation.pressed.connect(_navigate)
	menu.bind_confirm_key(navigation.keys[2])
	var splash := YapSplash.new()
	splash.prepare_reveal.connect(_prepare_title_room)
	splash.finished.connect(_show_title)
	add_child(splash)
	resized.connect(_relayout)
	_relayout()

func _apply_options() -> void:
	music.enabled = options.enabled[&"MUSIC"]
	ui_feedback.sounds_enabled = options.enabled[&"SOUNDS"]
	ui_feedback.haptics_enabled = options.enabled[&"HAPTICS"]
	if options.language not in ["", TranslationServer.get_locale()]:
		TranslationServer.set_locale(options.language)

func _copy_journal() -> void:
	if _tab:
		_tab.copy(journal.report(), menu.confirm_copy)
	else:
		DisplayServer.clipboard_set(journal.report())
		menu.confirm_copy(&"JOURNAL_COPIED")

func _on_daily_finished() -> void:
	_daily_paid = true
	menu.daily.celebrate(progress.daily_day)

func _prepare_title_room() -> void:
	_make_room()
	front.room.set_palette(timed.card)
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		BombField.prepare_rendering(front.room.scene_viewport, front.room.camera)
		front.room.tide.prepare_rendering()

func _make_room() -> void:
	front = FrontRoom.new()
	add_child(front)
	move_child(front, 0)

func _show_title() -> void:
	screen = Screen.TITLE
	front.set_showcase(true)
	options.dress(front.pilot.player.avatar, progress)
	music.play()
	title_layer.reveal_prompt()

func _return_to_menu() -> void:
	if screen != Screen.MODES or _transitioning():
		return
	ui_feedback.button_pressed("back", false)
	_cancel_selection()
	mode_index = 0
	_show_menu()

func _show_menu() -> void:
	if screen == Screen.TITLE:
		title_layer.dismiss_prompt()
	screen = Screen.MENU
	modes.reset_motion()
	modes.hide()
	if front != null:
		front.set_showcase(false)
	navigation.show()
	menu.show()
	menu.reset_selection()
	_slide_to(1.0)

func _open_modes() -> void:
	if screen != Screen.MENU or _transitioning():
		return
	screen = Screen.MODES
	if front == null:
		_make_room()
	front.show_modes(timed.preview())
	front.room.set_palette(timed.card)
	modes.show_mode(timed.card, null, progress, record.best)
	modes.show()
	_slide_to(0.0)

func _cancel_selection() -> void:
	loader.cancel()
	preview.clear()
	_confirm = false
	_starting = false

func _show_selection(card: CourseCard, direction: int) -> void:
	_cancel_selection()
	if card:
		front.room.blend_palette(card)
	if screen == Screen.COURSES and card:
		modes.show_course(card, course_index, progress)
	else:
		modes.show_mode(card, chapter, progress, _record_of(card).best)
	var path := card.preview_path if card else ""
	if modes.locked:
		path = chapter.teaser_path
	preview.select(front, loader, path, direction)
	preview.advance(front)

func _record_of(card: CourseCard) -> ArcadeRecord:
	return ghost_record if card == ghost_card else record

func _show_mode(direction: int) -> void:
	var card: CourseCard
	if mode_index < arcades.size():
		card = arcades[mode_index].card
	elif chapter:
		card = courses[progress.selected_index(chapter)]
	_show_selection(card, direction)

func _choose_mode(direction: int) -> void:
	if screen != Screen.MODES or _transitioning():
		return
	if direction == 0 and not modes.mode:
		_return_to_menu()
		return
	if direction == 0 and modes.locked and not modes.failed:
		ui_feedback.refused()
		modes.lock.rattle()
		return
	_play_menu_sound(direction)
	if direction != 0:
		mode_index = posmod(mode_index + direction, arcades.size() + campaign.chapters.size() + 1)
		_show_mode(direction)
	elif modes.failed:
		_show_mode(1)
	elif not chapter:
		_confirm = true
		_try_start()
	else:
		screen = Screen.COURSES
		course_index = progress.selected_index(chapter)
		modes.trail.open(courses, progress)
		_show_selection(courses[course_index], 1)

func _choose_course(direction: int) -> void:
	_play_menu_sound(direction)
	if direction == 0:
		if course_index == courses.size():
			_close_courses()
		elif modes.failed:
			_show_selection(courses[course_index], 1)
		else:
			_confirm = true
			_try_start()
		return
	course_index = posmod(course_index + direction, courses.size() + 1)
	if course_index == courses.size():
		_show_selection(null, direction)
	else:
		progress.remember(chapter, course_index)
		_show_selection(courses[course_index], direction)

func _close_courses() -> void:
	progress.flush()
	screen = Screen.MODES
	_show_mode(-1)

func _try_start() -> void:
	if not _confirm or _starting or modes.failed or not preview.ready(front, modes.mode):
		return
	_confirm = false
	if screen == Screen.MODES:
		_start_run(arcades[mode_index])
	else:
		_load_course(courses[course_index])

func _load_course(card: CourseCard) -> void:
	if not chapter or not chapter.unlocked(progress.stars):
		return
	_starting = true
	loader.request(card.run_path, _course_loaded.bind(card))

func _course_loaded(resource: Resource, card: CourseCard) -> void:
	_starting = false
	var mode := resource as RunMode
	var advancing := screen == Screen.RUN
	if advancing and level.session.end_reason != RunSession.EndReason.COURSE_COMPLETE:
		return
	if not mode or mode.card != card or mode.is_timed() or mode.preview() == null or mode.preview().resource_path != card.preview_path:
		if advancing:
			_return_to_picker(level)
			course_index += 1
			_show_selection(card, 1)
		modes.show_failure()
		return
	if advancing:
		_release_level()
		course_index += 1
		progress.remember(chapter, course_index)
	elif screen != Screen.COURSES or card != modes.mode or not preview.ready(front, card):
		return
	_start_run(mode)

func _next_course(previous: ChickenLevel) -> void:
	if previous != level or screen != Screen.RUN or _starting or course_index + 1 >= courses.size():
		return
	_load_course(courses[course_index + 1])

func _release_level() -> void:
	recovery.playing = false
	_close_run()
	journal.close()
	level.hud.clear_input()
	level.hud.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(level)
	level.queue_free()
	level = null
	get_tree().paused = false

func _start_run(mode: RunMode) -> void:
	_cancel_selection()
	progress.flush()
	navigation.set_menu_input(false)
	screen = Screen.RUN
	modes.reset_motion()
	modes.hide()
	if front != null:
		front.hide()
		front.queue_free()
		front = null
	level = LEVEL.instantiate() as ChickenLevel
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	level.mode = mode
	# Before the progress and the result menu hear about the same change.
	level.session.state_changed.connect(_count_run)
	journal.follow(level.session, mode.card)
	frames.begin()
	if mode.is_timed():
		level.arcade_order = arcade_order
		progress.track_timed(level.session)
	else:
		level.session.has_next_course = course_index + 1 < courses.size()
		level.course_cleared.connect(_save_course)
		level.next_requested.connect(_next_course.bind(level), CONNECT_DEFERRED)
	level.record = _record_of(mode.card)
	level.feedback = ui_feedback
	level.navigation = navigation
	level.has_exit = true
	level.exit_requested.connect(_leave_run.bind(level), CONNECT_DEFERRED)
	level.back_requested.connect(_return_to_picker.bind(level), CONNECT_DEFERRED)
	add_child(level)
	options.dress(level.player.avatar, progress)
	level.player.jumped.connect(func(_in_air: bool) -> void: _jumps += 1)
	level.course_cleared.connect(ui_feedback.level_won.unbind(3))
	music.play()
	level.session.hard_started.connect(music.set_hard.bind(true))

## Totals and coins of an attempt. Leaving from the pause gives no coins.
func _count_run(state: int) -> void:
	recovery.playing = state == RunSession.State.RUNNING
	var result := level.hud.menu
	music.set_quiet(state != RunSession.State.RUNNING)
	if state != RunSession.State.RUNNING:
		_run_seconds = level.session.elapsed
		journal.note_device(frames, guard.pace())
	elif level.session.elapsed == 0.0:
		# The attempt before this one can still complete the task of the day.
		_daily_paid = false
		_close_run()
		guard.reset()
		_run_open = true
		if level.is_node_ready() and options.has_random():
			options.dress(level.player.avatar, progress)
		result.earned_coins = 0
		music.set_hard(false)
	if state == RunSession.State.FINISHED and _run_open:
		if level.session.timed:
			result.earned_coins = progress.earn_time(_run_seconds)
			if level.hud.record_at_start > 0 and level.session.total_stars > level.hud.record_at_start and not level.session.slowed:
				ui_feedback.level_won()
		_close_run()
		result.daily_paid = _daily_paid

func _close_run() -> void:
	if not _run_open:
		return
	_tally_run()
	progress.flush()

func _tally_run() -> void:
	_run_open = false
	progress.count(&"JUMPS", _jumps)
	progress.count(&"SECONDS", floori(_run_seconds))
	_jumps = 0
	_run_seconds = 0.0

func _save_course(course: RunMode, elapsed: float, stars: int) -> void:
	if not _run_open:
		return
	# The final pickup freezes the clock. Commit stats and rewards together
	# before the flight, even if the app closes before the score appears.
	_run_seconds = elapsed
	_tally_run()
	var first_finish := progress.best_ms(course.card) == 0
	var previous := progress.record_ms(course.card)
	var result := level.hud.menu
	result.earned_coins = progress.register(course.card, elapsed, stars, level.session.slowed)
	result.daily_paid = _daily_paid
	result.personal_best = not level.session.slowed and (previous == 0 or progress.record_ms(course.card) < previous)
	var gift := PlayerOptions.WARDROBE.gift_for(progress.finished_levels()) if first_finish else null
	result.unlocked_color = gift.title_key if gift != null else &""

func _return_to_picker(exiting: ChickenLevel) -> void:
	if exiting != level or screen != Screen.RUN:
		return
	_cancel_selection()
	var mode := level.mode
	_release_level()
	_make_room()
	front.show_modes(load(mode.card.preview_path) as PackedScene)
	front.room.set_palette(mode.card)
	if mode.is_timed():
		screen = Screen.MODES
		modes.show_mode(mode.card, null, progress, _record_of(mode.card).best)
	else:
		screen = Screen.COURSES
		modes.trail.open(courses, progress)
		modes.show_course(mode.card, course_index, progress)
	modes.show()
	navigation.set_menu_input(true)
	_calm_music()

func _calm_music() -> void:
	music.set_hard(false)
	music.set_quiet(false)

func _leave_run(exiting: ChickenLevel) -> void:
	if exiting != level or screen != Screen.RUN:
		return
	_cancel_selection()
	level.hud.clear_input()
	level.hud.process_mode = Node.PROCESS_MODE_DISABLED
	move_child(menu, get_child_count() - 1)
	mode_index = 0
	# The lobby shows the task of the day, so count the run first.
	_close_run()
	journal.close()
	_show_menu()
	_calm_music()

func _navigate(direction: int) -> void:
	if _transitioning():
		return
	if screen == Screen.MENU:
		menu.navigate(direction)
	elif screen == Screen.MODES:
		_choose_mode(direction)
	elif screen == Screen.COURSES:
		_choose_course(direction)

func _play_menu_sound(direction: int) -> void:
	ui_feedback.button_pressed("left" if direction < 0 else "right", direction != 0)

func _transitioning() -> bool:
	return menu_motion != null and menu_motion.is_running()

func _slide_to(target: float) -> void:
	navigation.set_menu_input(false)
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	if menu_motion:
		menu_motion.kill()
	menu_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	menu_motion.tween_method(_set_reveal, menu_reveal, target, MENU_TRAVEL_TIME)
	menu_motion.tween_callback(_finish_slide.bind(target))

func _set_reveal(value: float) -> void:
	menu_reveal = value
	menu.position.y = -size.y * (1.0 - value)

func _finish_slide(target: float) -> void:
	navigation.set_menu_input(true)
	if target > 0.0:
		title_layer.hide()
		if front != null:
			if front.is_sliding():
				front.queue_free()
				front = null
			else:
				front.set_covered(true)
		if level != null:
			_release_level()
		menu.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		menu.hide()

func _relayout() -> void:
	recovery.relayout()
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	navigation.layout(layout)
	title_layer.size = size
	title_layer.layout(safe, layout.factor)
	menu.size = size
	menu.relayout()
	modes.size = size
	modes.relayout()
	_set_reveal(menu_reveal)

func _exit_tree() -> void:
	loader.shutdown()
	if _tab:
		_tab.close()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		progress.flush()
		record.flush()
		ghost_record.flush()
		if options.storage.failed:
			options.save()
		journal.suspend()
		SaveFile.finish_queue()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_relayout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back(true)

## Only the system Back button leaves the app. Escape stops at the main menu.
func _go_back(from_system := false) -> void:
	# Android can deliver two window notifications for a single Back in one frame.
	var frame := Engine.get_process_frames()
	if _last_back_frame == frame or _transitioning():
		return
	_last_back_frame = frame
	match screen:
		Screen.TITLE:
			if from_system:
				get_tree().quit()
		Screen.MENU:
			if from_system and menu.page.is_empty():
				get_tree().quit()
			else:
				menu.close_page()
		Screen.COURSES:
			_close_courses()
		Screen.MODES:
			_return_to_menu()
		Screen.RUN:
			level.hud.go_back()

func _process(delta: float) -> void:
	loader.poll()
	match screen:
		Screen.TITLE:
			var beats := music.beats_elapsed()
			front.advance_intro(beats, music.theme.beats_per_phrase)
			title_layer.pulse(beats, music.accent())
		Screen.MODES, Screen.COURSES:
			front.advance_preview(delta)
			preview.advance(front, delta)
			_try_start()
		Screen.RUN:
			_watch_run()
			if level.hud.menu.visible and level.hud.menu.celebrates_result:
				level.hud.menu.pulse_result(music.accent())

## The sound card and the frames of the screen are the only clocks besides the game.
func _watch_run() -> void:
	var session := level.session
	var running := session.state == RunSession.State.RUNNING
	if running:
		frames.frame(Time.get_ticks_usec())
	else:
		frames.rest()
	guard.watch(running and (session.timed or not session.awaiting_wave), session.elapsed, music.heard_time())
	session.slowed = guard.slowed()

func _input(event: InputEvent) -> void:
	if screen != Screen.TITLE:
		return
	if event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_show_menu()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or _transitioning():
		return
	var key := (event as InputEventKey).physical_keycode
	if key == 0:
		key = (event as InputEventKey).keycode
	var confirm := key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_W, KEY_UP]
	if screen == Screen.TITLE and confirm:
		_show_menu()
	elif screen in [Screen.MENU, Screen.MODES, Screen.COURSES]:
		if key == KEY_ESCAPE:
			_go_back()
			return
		var direction := -1 if key in [KEY_LEFT, KEY_A] else 1 if key in [KEY_RIGHT, KEY_D, KEY_DOWN] else 0
		if direction != 0 or confirm:
			navigation.activate(direction)
