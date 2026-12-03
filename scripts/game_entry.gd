class_name GameEntry
extends Control

enum Screen { SPLASH, TITLE, MENU, MODES, RUN }

const LEVEL := preload("res://scenes/main.tscn")
@export var mode_catalog: Array[RunMode] = [preload("res://assets/modes/timed.tres"), preload("res://assets/modes/course.tres")]

const MENU_TRAVEL_TIME := 0.34

var screen := Screen.SPLASH
var music := MusicPlayer.new()
var ui_feedback := GameFeedback.new()
var record := ArcadeRecord.new()
var level: ChickenLevel
var front: FrontRoom
var menu := FrontMenu.new()
var modes := ModeMenu.new()
var navigation := NavigationKeys.new()
var title_layer := TitleOverlay.new()
var menu_motion: Tween
var menu_reveal := 0.0
var mode_index := 0

func _ready() -> void:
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

func _prepare_title_room() -> void:
	_make_room()
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		BombField.prepare_rendering(front.room.scene_viewport, front.room.camera)

func _make_room() -> void:
	front = FrontRoom.new()
	add_child(front)
	move_child(front, 0)

func _show_title() -> void:
	screen = Screen.TITLE
	front.set_showcase(true)
	music.restart_track()
	title_layer.reveal_prompt()

func _return_to_menu() -> void:
	if screen != Screen.MODES or _transitioning():
		return
	ui_feedback.button_pressed("back", false)
	mode_index = 0
	_show_menu()

func _show_menu() -> void:
	if screen == Screen.TITLE:
		title_layer.dismiss_prompt()
	screen = Screen.MENU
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
			_start_run()
		return
	_play_menu_sound(direction)
	mode_index = posmod(mode_index + direction, mode_catalog.size() + 1)
	var mode := _selected_mode()
	front.switch_installation(mode.preview() if mode != null else null, direction)
	modes.show_mode(mode, record.best)

func _selected_mode() -> RunMode:
	return mode_catalog[mode_index] if mode_index < mode_catalog.size() else null

func _start_run() -> void:
	navigation.set_menu_input(false)
	screen = Screen.RUN
	modes.hide()
	front.hide()
	front.queue_free()
	front = null
	level = LEVEL.instantiate() as ChickenLevel
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	level.mode = _selected_mode()
	level.record = record
	level.feedback = ui_feedback
	level.navigation = navigation
	level.has_exit = true
	level.exit_requested.connect(_leave_run.bind(level), CONNECT_DEFERRED)
	add_child(level)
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
			level.hide()
			level.queue_free()
			level = null
			get_tree().paused = false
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
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_relayout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and screen == Screen.MODES:
		_return_to_menu()

func _process(delta: float) -> void:
	match screen:
		Screen.TITLE:
			var beats := music.beats_elapsed()
			front.advance_intro(beats, MusicPlayer.CUES.beats_per_phrase)
			title_layer.pulse(beats, music.accent())
		Screen.MODES:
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
	elif screen in [Screen.MENU, Screen.MODES]:
		if screen == Screen.MODES and key == KEY_ESCAPE:
			_return_to_menu()
			return
		var direction := -1 if key in [KEY_LEFT, KEY_A, KEY_UP] else 1 if key in [KEY_RIGHT, KEY_D, KEY_DOWN] else 0
		if direction != 0 or confirm:
			navigation.activate(direction)
