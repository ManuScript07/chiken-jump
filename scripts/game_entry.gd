class_name GameEntry
extends Control

enum Screen { SPLASH, TITLE, MENU, MODES, COURSES, RUN }

const LEVEL := preload("res://scenes/main.tscn")
@export var mode_catalog: Array[RunMode] = [preload("res://assets/modes/timed.tres"), preload("res://assets/modes/course.tres")]
@export var arcade_profile: ArcadeRules = preload("res://assets/modes/arcade.tres")

const DEFAULT_COURSES: Array[RunMode] = [
	preload("res://assets/modes/course.tres"),
	preload("res://assets/modes/lagoon.tres"),
	preload("res://assets/modes/festival.tres"),
	preload("res://assets/modes/orbit.tres"),
	preload("res://assets/modes/aurora.tres"),
]
@export var courses: Array[RunMode] = DEFAULT_COURSES.duplicate()
var course_index := 0
var progress := CourseProgress.new()
var options := PlayerOptions.new()

const MENU_TRAVEL_TIME := 0.34

var screen := Screen.SPLASH
var music := MusicPlayer.new()
var ui_feedback := GameFeedback.new()
var record := ArcadeRecord.new()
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

func _ready() -> void:
	if arcade_profile != null:
		var timed := mode_catalog[0].duplicate() as RunMode
		timed.arcade = arcade_profile
		mode_catalog[0] = timed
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
	progress.initialize_stars(record.best)
	menu.bind_profile(options, progress, courses, record)
	menu.options_changed.connect(_apply_options)
	_apply_options()
	menu.action_requested.connect(_open_modes)
	menu.action_feedback.connect(_play_menu_sound)
	add_child(navigation)
	navigation.z_index = 1
	navigation.hide()
	navigation.pressed.connect(_navigate)
	var splash := YapSplash.new()
	splash.prepare_reveal.connect(_prepare_title_room)
	splash.finished.connect(_show_title)
	add_child(splash)
	resized.connect(_relayout)
	_relayout()

func _apply_options() -> void:
	music.volume_db = -10.0 if options.enabled[&"MUSIC"] else -80.0
	ui_feedback.sounds_enabled = options.enabled[&"SOUNDS"]
	ui_feedback.haptics_enabled = options.enabled[&"HAPTICS"]

func _prepare_title_room() -> void:
	_make_room()
	front.room.set_palette(mode_catalog[0])
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		BombField.prepare_rendering(front.room.scene_viewport, front.room.camera)

func _make_room() -> void:
	front = FrontRoom.new()
	add_child(front)
	move_child(front, 0)

func _show_title() -> void:
	screen = Screen.TITLE
	front.set_showcase(true)
	front.pilot.player.avatar.face = PlayerOptions.COLORS[options.skin]
	music.restart_track()
	title_layer.reveal_prompt()

func _return_to_menu() -> void:
	if screen != Screen.MODES or _transitioning() or front.is_sliding():
		return
	ui_feedback.button_pressed("back", false)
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
	var mode := _selected_mode()
	front.show_modes(mode.preview())
	front.room.set_palette(mode)
	modes.show_mode(mode, record.best)
	modes.show()
	_slide_to(0.0)

func _choose_mode(direction: int) -> void:
	if screen != Screen.MODES or _transitioning() or front.is_sliding():
		return
	if direction == 0:
		if _selected_mode() == null:
			_return_to_menu()
		else:
			_play_menu_sound(0)
			if _selected_mode().is_timed():
				_start_run(_selected_mode())
			else:
				screen = Screen.COURSES
				_show_course_selection(1)
		return
	_play_menu_sound(direction)
	mode_index = posmod(mode_index + direction, mode_catalog.size() + 1)
	var mode := _selected_mode()
	if mode != null:
		front.room.blend_palette(mode)
	front.switch_installation(mode.preview() if mode != null else null, direction)
	modes.show_mode(mode, record.best)

func _selected_mode() -> RunMode:
	return mode_catalog[mode_index] if mode_index < mode_catalog.size() else null

func _show_course_selection(direction: int) -> void:
	var course := courses[course_index]
	if not front.room.rotor.visible or front.room.installation.scene_file_path != course.preview().resource_path:
		front.switch_installation(course.preview(), direction)
	front.room.blend_palette(course)
	modes.show_course(courses, course_index, progress)

func _choose_course(direction: int) -> void:
	if front.is_sliding():
		return
	_play_menu_sound(direction)
	if direction == 0:
		if course_index == courses.size():
			_close_courses()
		else:
			_start_run(courses[course_index])
		return
	course_index = posmod(course_index + direction, courses.size() + 1)
	if course_index == courses.size():
		front.switch_installation(null, direction)
		modes.show_mode(null, record.best)
	else:
		_show_course_selection(direction)

func _close_courses() -> void:
	if front.is_sliding():
		return
	screen = Screen.MODES
	course_index = mini(course_index, courses.size() - 1)
	var mode := _selected_mode()
	if not front.room.rotor.visible or front.room.installation.scene_file_path != mode.preview().resource_path:
		front.switch_installation(mode.preview(), -1)
	front.room.blend_palette(mode)
	modes.show_mode(mode, record.best)

func _next_course(previous: ChickenLevel) -> void:
	if previous != level or screen != Screen.RUN or course_index + 1 >= courses.size():
		return
	_release_level()
	course_index += 1
	_start_run(courses[course_index])

func _release_level() -> void:
	level.hud.clear_input()
	level.hud.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(level)
	level.queue_free()
	level = null
	get_tree().paused = false

func _start_run(mode: RunMode) -> void:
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
	if mode.is_timed():
		level.arcade_order = arcade_order
		progress.track_timed(level.session)
	else:
		level.session.has_next_course = course_index + 1 < courses.size()
		level.course_cleared.connect(_save_course)
		level.next_requested.connect(_next_course.bind(level), CONNECT_DEFERRED)
	level.record = record
	level.feedback = ui_feedback
	level.navigation = navigation
	level.has_exit = true
	level.exit_requested.connect(_leave_run.bind(level), CONNECT_DEFERRED)
	level.back_requested.connect(_return_to_picker.bind(level), CONNECT_DEFERRED)
	add_child(level)
	level.player.avatar.face = PlayerOptions.COLORS[options.skin]
	music.restart_track()

func _save_course(course: RunMode, elapsed: float, stars: int) -> void:
	var previous := progress.best_ms(course)
	progress.register(course, elapsed, stars)
	var result := level.hud.menu
	result.personal_best = previous == 0 or progress.best_ms(course) < previous
	var color := progress.completed(courses)
	result.unlocked_color = PlayerOptions.SKINS[color] if previous == 0 and color > 0 and color < PlayerOptions.SKINS.size() else &""

func _return_to_picker(exiting: ChickenLevel) -> void:
	if exiting != level or screen != Screen.RUN:
		return
	var mode := level.mode
	_release_level()
	_make_room()
	front.show_modes(mode.preview())
	front.room.set_palette(mode)
	if mode.is_timed():
		screen = Screen.MODES
		modes.show_mode(mode, record.best)
	else:
		screen = Screen.COURSES
		modes.show_course(courses, course_index, progress)
	modes.show()
	navigation.set_menu_input(true)
	music.restart_track()

func _leave_run(exiting: ChickenLevel) -> void:
	if exiting != level or screen != Screen.RUN:
		return
	level.hud.clear_input()
	level.hud.process_mode = Node.PROCESS_MODE_DISABLED
	move_child(menu, get_child_count() - 1)
	mode_index = 0
	_show_menu()
	music.restart_track()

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
			front.set_covered(true)
		if level != null:
			_release_level()
		menu.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		menu.hide()

func _relayout() -> void:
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

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		progress.flush()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_relayout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()

func _go_back() -> void:
	# Android can deliver two window notifications for a single Back in one frame.
	var frame := Engine.get_process_frames()
	if _last_back_frame == frame or _transitioning():
		return
	_last_back_frame = frame
	match screen:
		Screen.MENU:
			menu.close_page()
		Screen.COURSES:
			_close_courses()
		Screen.MODES:
			_return_to_menu()
		Screen.RUN:
			level.hud.go_back()

func _process(delta: float) -> void:
	match screen:
		Screen.TITLE:
			var beats := music.beats_elapsed()
			front.advance_intro(beats, MusicPlayer.CUES.beats_per_phrase)
			title_layer.pulse(beats, music.accent())
		Screen.MODES, Screen.COURSES:
			front.advance_preview(delta)
		Screen.RUN:
			if level.hud.menu.visible and level.hud.menu.celebrates_result:
				level.hud.menu.pulse_heading(music.accent())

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
	var confirm := key in [KEY_ENTER, KEY_SPACE, KEY_W, KEY_UP]
	if screen == Screen.TITLE and confirm:
		_show_menu()
	elif screen in [Screen.MENU, Screen.MODES, Screen.COURSES]:
		if key == KEY_ESCAPE:
			_go_back()
			return
		var direction := -1 if key in [KEY_LEFT, KEY_A] else 1 if key in [KEY_RIGHT, KEY_D, KEY_DOWN] else 0
		if direction != 0 or confirm:
			navigation.activate(direction)
