class_name GameHud
extends Control

signal action_pressed(action: String, navigating_menu: bool)
signal final_pickup_shown
signal hint_read(key: StringName)
signal jump_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal lobby_pressed
signal back_pressed
signal next_pressed

const MENU_FADE_SECONDS := 0.22
const STAGE_NUMBER_SIZE := 29.0
## Free space between the stage and the score, with the dot in the middle.
const STAGE_GAP := 26.0

var menu_shade := ColorRect.new()
var shade_tween: Tween
var session: RunSession
var menu: RunMenu
var bomb_burst := BombBurst.new()
var burst_origin := Vector2.ZERO
var meter_view: SculptedMeter
var star_medallion: StarMedallion
var hint_key: StringName
var stage_hint := PickerLabel.new()
var hint_motion: Tween
## Pairs of a key and the values of its text. The first one is on the screen.
var _hints: Array[Array] = []
var stage_view: SculptedLabel
var stage_number := ScoreDigits.new()
var stage_dot := Vector2.ZERO
var score_view: ScoreDigits
var keys: Dictionary = {}
var layout: Dictionary = {}
var touch_actions: Dictionary = {}
var shown_ratio := 1.0
var pickup_pulse := 0.0
const FLIGHT_TIME := 0.40
const SCORE_HOLD := 0.16
const SCORE_FADE := 0.17
var finishing := false
var _score_hold := 0.0
var star_flights: Array[Dictionary] = []
var badge_x := -1.0
var badge_target_x := 0.0
var badge_phase := 0.0
var spin_remaining := 0.0
var badge_frame_time := 0.0
var meter_reveal := 0.0
var has_lobby := false
var record_at_start := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_medallion = StarMedallion.new()
	add_child(star_medallion)
	meter_view = SculptedMeter.new()
	add_child(meter_view)
	menu_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_shade.color = Color(GameArt.PALETTE.menu_shade, 0.0)
	add_child(menu_shade)
	menu_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bomb_burst)
	bomb_burst.finished.connect(_after_burst)
	score_view = ScoreDigits.new()
	add_child(score_view)
	menu = RunMenu.new()
	add_child(menu)
	menu.visibility_changed.connect(_fade_menu_shade)
	score_view.material = menu.lettering_material
	stage_view = SculptedLabel.new()
	stage_view.letter_depth = ScoreDigits.LETTER_DEPTH
	stage_view.material = score_view.material
	add_child(stage_view)
	stage_number.material = score_view.material
	add_child(stage_number)
	# Ready-made glyphs. New 3D text would stall the frame in which figures change.
	stage_hint.material = menu.lettering_material
	add_child(stage_hint)
	stage_hint.hide()
	get_viewport().size_changed.connect(_relayout)
	_relayout()

## A hint waits until the ones before it have been read, unless it is urgent.
func show_stage_hint(key: StringName, values := {}, urgent := false) -> void:
	if urgent:
		clear_stage_hint()
	if _hints.any(func(hint: Array) -> bool: return hint[0] == key):
		return
	_hints.append([key, values])
	if _hints.size() == 1:
		_play_hint()

func _play_hint() -> void:
	hint_key = _hints[0][0]
	stage_hint.show()
	_layout_hint()
	stage_hint.modulate.a = 0.0
	hint_motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	hint_motion.tween_property(stage_hint, "modulate:a", 1.0, 0.22)
	hint_motion.tween_interval(1.45)
	hint_motion.tween_property(stage_hint, "modulate:a", 0.0, 0.30)
	hint_motion.tween_callback(_finish_hint)

func _finish_hint() -> void:
	stage_hint.hide()
	_hints.pop_front()
	hint_read.emit(hint_key)
	if not _hints.is_empty():
		_play_hint()

func _layout_hint() -> void:
	var safe: Rect2 = layout.safe
	var point := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.187)
	# Keep the instruction in the HUD band, clear of elevated route markers.
	if session != null and not session.timed and not session.has_countdown():
		var pause: Rect2 = layout.pause
		point.y = pause.get_center().y + 45.0 * layout.factor
	var hard := hint_key == &"HARD"
	var size_hint := 40.0 if hard else 26.0
	var ink := GameArt.PALETTE.danger if hard else GameArt.PALETTE.text
	MenuLettering.place(stage_hint, tr(hint_key).format(_hints[0][1]), point, size_hint * layout.factor, ink, safe.size.x * 0.85)

func _fade_menu_shade() -> void:
	if shade_tween:
		shade_tween.kill()
	var target := GameArt.PALETTE.menu_shade.a if menu.visible else 0.0
	shade_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shade_tween.tween_property(menu_shade, "color:a", target, MENU_FADE_SECONDS)

func bind(value: RunSession, navigation: NavigationKeys = null) -> void:
	for i in NavigationKeys.ACTIONS.size():
		var action: String = NavigationKeys.ACTIONS[i]
		keys[action] = navigation.keys[i] if navigation != null else _create_key(action)
	keys["pause"] = _create_key("pause")
	menu.cursor.confirm_key = keys["jump"]
	session = value
	session.state_changed.connect(_on_state_changed)
	session.changed.connect(_on_session_changed)
	_relayout()
	_on_state_changed(session.state)

func _create_key(action: String) -> SculptedKey:
	var key := SculptedKey.new()
	key.kind = action
	add_child(key)
	return key

func _relayout() -> void:
	badge_x = -1.0
	size = get_viewport_rect().size
	layout = MobileLayout.calculate(size,MobileLayout.safe_rect(get_viewport()))
	for action: String in keys:
		if keys[action].get_parent() != self:
			continue
		var rect: Rect2 = layout[action]
		keys[action].position = rect.position
		keys[action].size = rect.size
		keys[action].queue_redraw()
	var meter: Rect2 = layout.meter
	meter_view.position = meter.position
	meter_view.size = meter.size
	meter_view.factor = layout.factor
	meter_view.queue_redraw()
	menu.size = size
	menu.center = layout.menu_center
	menu.scale_factor = layout.menu_factor
	menu.refresh_layout()
	if stage_hint.visible:
		_layout_hint()
	bomb_burst.position = burst_origin * size
	bomb_burst.scale = Vector2.ONE * float(layout.factor)
	_refresh_score()
	queue_redraw()

func clear_stage_hint() -> void:
	_hide_hint()
	_hints.clear()

func _hide_hint() -> void:
	if hint_motion:
		hint_motion.kill()
		hint_motion = null
	stage_hint.hide()

func _on_state_changed(_state: int) -> void:
	clear_input()
	_hide_hint()
	match session.state:
		RunSession.State.RUNNING:
			bomb_burst.clear()
			# A pause interrupts a hint. It starts again with the game.
			if not _hints.is_empty():
				_play_hint()
		RunSession.State.FINISHED:
			clear_stage_hint()
	var has_result := session.state == RunSession.State.FINISHED
	if bomb_burst.visible:
		menu.hide()
	else:
		_show_menu()
	score_view.visible = not has_result
	keys["pause"].visible = session.state in [RunSession.State.RUNNING,RunSession.State.PAUSED]
	if session.timed:
		meter_reveal = 0.0 if session.hard else 1.0
	meter_view.visible = session.has_countdown() and not has_result
	meter_view.modulate.a = meter_reveal
	_refresh_score()
	if session.state==RunSession.State.RUNNING:
		shown_ratio = session.time_ratio()
		pickup_pulse = 0.0
	queue_redraw()

func _show_menu() -> void:
	var beat_record := record_at_start >= 0 and session.total_stars > record_at_start
	menu.show_state(session, has_lobby, beat_record)

func launch_star(point: Vector2) -> void:
	star_flights.append({"origin": point / size, "age": 0.0, "goal": session.goal})

func _after_burst() -> void:
	if session.state == RunSession.State.FINISHED:
		_show_menu()

func play_bomb_burst(point: Vector2) -> void:
	burst_origin = point / size
	bomb_burst.play(point, layout.factor)

func celebrate_last_pickup() -> void:
	finishing = true
	_score_hold = 0.0
	keys["pause"].hide()
	clear_input()

func _advance_finish(delta: float) -> void:
	if not star_flights.is_empty():
		return
	_score_hold += delta
	var fade := 1.0 - smoothstep(SCORE_HOLD, SCORE_HOLD + SCORE_FADE, _score_hold)
	score_view.modulate.a = fade
	stage_view.modulate.a = fade
	stage_number.modulate.a = fade
	meter_view.modulate.a = fade * meter_reveal
	if _score_hold >= SCORE_HOLD + SCORE_FADE:
		finishing = false
		final_pickup_shown.emit()

func clear_star_flights() -> void:
	finishing = false
	score_view.modulate.a = 1.0
	stage_view.modulate.a = 1.0
	stage_number.modulate.a = 1.0
	meter_view.modulate.a = meter_reveal
	badge_x = -1.0
	spin_remaining = 0.0
	star_flights.clear()
	pickup_pulse = 0.0

func _on_session_changed() -> void:
	if not session.timed:
		meter_view.visible = session.has_countdown() and session.state != RunSession.State.FINISHED
		_refresh_score()

func clear_input() -> void:
	touch_actions.clear()
	for key: SculptedKey in keys.values():
		key.held = false

func horizontal_input() -> float:
	if session==null or session.state!=RunSession.State.RUNNING:
		return 0.0
	# Physical keys keep A and D working on Cyrillic and other layouts.
	var keyboard := int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var touch := int(touch_actions.find_key("right") != null) - int(touch_actions.find_key("left") != null)
	return clampf(keyboard + touch, -1.0, 1.0)

func action_rect(action: String) -> Rect2:
	return layout.get(action,Rect2())

func touch_rect(action: String) -> Rect2:
	var hits: Dictionary = layout.get("hits",{})
	return hits.get(action,Rect2())

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_input()
		if (OS.has_feature("mobile") or OS.has_feature("web")) and session!=null and not finishing:
			pause_pressed.emit()
	elif what==NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_score()

func go_back() -> void:
	if session == null or finishing or bomb_burst.visible or not can_process():
		return
	if session.state != RunSession.State.FINISHED:
		_activate("pause")
	elif has_lobby and menu.visible:
		action_pressed.emit("back", false)
		back_pressed.emit()

func _input(event: InputEvent) -> void:
	if session==null or bomb_burst.visible or finishing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if code==KEY_ESCAPE:
			go_back()
		elif menu.visible:
			if code in [KEY_LEFT,KEY_A]:
				_activate("left")
			elif code in [KEY_RIGHT,KEY_D]:
				_activate("right")
			elif code in [KEY_UP,KEY_W,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
				_activate("jump")
		elif code in [KEY_UP,KEY_W,KEY_SPACE]:
			_activate("jump")
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.is_pressed():
			_press(event.index,event.position)
		else:
			touch_actions.erase(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index,event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			_press(TapTarget.MOUSE_POINTER,event.position)
		else:
			touch_actions.erase(TapTarget.MOUSE_POINTER)
	elif event is InputEventMouseMotion and touch_actions.has(TapTarget.MOUSE_POINTER):
		_drag(TapTarget.MOUSE_POINTER,event.position)

func _action_at(point: Vector2) -> String:
	for action: String in keys:
		if keys[action].visible and touch_rect(action).has_point(point):
			return action
	return ""

func _press(index: int, point: Vector2) -> void:
	var action := _action_at(point)
	if action.is_empty():
		return
	touch_actions[index] = action
	keys[action].hold_pointer(index)
	_activate(action, false)

func _drag(index: int, point: Vector2) -> void:
	if not touch_actions.has(index):
		return
	var previous: String = touch_actions[index]
	var next := _action_at(point)
	if next == previous:
		return
	if not previous.is_empty():
		keys[previous].release_pointer(index)
	touch_actions[index] = next
	if not next.is_empty():
		keys[next].hold_pointer(index)
		_activate(next, false)

func _activate(action: String, flash_key: bool = true) -> void:
	if finishing or bomb_burst.visible or not keys.has(action) or not keys[action].visible:
		return
	if flash_key:
		keys[action].press()
	action_pressed.emit(action, menu.visible and action in ["left", "right"])
	if action=="pause":
		if session.state==RunSession.State.RUNNING:
			pause_pressed.emit()
		elif session.state==RunSession.State.PAUSED:
			resume_pressed.emit()
	elif menu.visible:
		if action=="left" or action=="right":
			menu.navigate(-1 if action=="left" else 1)
		elif action=="jump":
			match menu.selected_action():
				RunMenu.Action.RESUME: resume_pressed.emit()
				RunMenu.Action.NEXT: next_pressed.emit()
				RunMenu.Action.LOBBY: lobby_pressed.emit()
				RunMenu.Action.BACK: back_pressed.emit()
				RunMenu.Action.RESTART: restart_pressed.emit()
	elif action=="jump":
		jump_pressed.emit()

func _process(delta: float) -> void:
	if session==null:
		return
	var keyboard_left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var keyboard_right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var keyboard_jump := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
	for action: String in keys:
		keys[action].held = (action=="left" and keyboard_left) or (action=="right" and keyboard_right) or (action=="jump" and keyboard_jump)
	shown_ratio = move_toward(shown_ratio,session.time_ratio(),delta*0.6)
	pickup_pulse = move_toward(pickup_pulse,0.0,delta*2.6)
	if session.state != RunSession.State.PAUSED:
		for i in range(star_flights.size() - 1, -1, -1):
			star_flights[i].age += delta
			if session.timed and float(star_flights[i].age) > FLIGHT_TIME * 0.42:
				var shown := session.total_stars - star_flights.size()
				if str(shown + 1).length() > score_view.value.length():
					badge_target_x = score_view.get_rect().end.x + 16.0 * layout.factor + ScoreDigits.ADVANCE * score_view.point_size
			if star_flights[i].age >= FLIGHT_TIME:
				star_flights.remove_at(i)
				pickup_pulse = 1.0
				spin_remaining = fmod(spin_remaining, TAU) + TAU
				_refresh_score()
	badge_x = lerpf(badge_x, badge_target_x, 1.0 - exp(-delta * 14.0))
	if score_view.visible and session.state != RunSession.State.PAUSED:
		badge_phase = fposmod(badge_phase + delta * 2.1, TAU)
		spin_remaining = maxf(0.0, spin_remaining - delta * (5.0 + 2.5 * spin_remaining))
		badge_frame_time += delta
		var interval := 1.0 / 60.0 if spin_remaining > 0 else 1.0 / 30.0
		if badge_frame_time >= interval and _counts_stars():
			badge_frame_time = fmod(badge_frame_time, interval)
			star_medallion.model.rotation.y = sin(badge_phase) * 0.80 - spin_remaining
			star_medallion.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var target_reveal := 1.0 if meter_view.visible and not session.hard else 0.0
	if meter_reveal != target_reveal:
		meter_reveal = move_toward(meter_reveal, target_reveal, delta / 0.32)
		meter_view.modulate.a = smoothstep(0.0, 1.0, meter_reveal)
		_position_score()
		if session.hard and meter_reveal == 0.0:
			meter_view.hide()
	meter_view.ratio = shown_ratio
	var colors := GameArt.PALETTE
	var color := colors.meter_warning.lerp(colors.meter_fill, smoothstep(0.18, 0.36, shown_ratio))
	meter_view.fill_color = color.lerp(colors.meter_pickup, pickup_pulse * 0.65)
	if finishing and session.state == RunSession.State.RUNNING:
		_advance_finish(delta)
	if meter_view.visible:
		meter_view.queue_redraw()
	queue_redraw()

## Eggs and bulbs have a picture of their own, so the star need not be rendered.
func _counts_stars() -> bool:
	return session.goal not in [CourseStage.Goal.EGGS, CourseStage.Goal.LANTERNS]

func _draw() -> void:
	if session==null or layout.is_empty() or not score_view.visible:
		return
	var factor: float = layout.factor
	var center := Vector2(badge_x, score_view.get_rect().get_center().y)
	var badge_size := Vector2.ONE * (45.0 + 6.0 * pickup_pulse) * factor
	if _counts_stars():
		draw_texture_rect(star_medallion.texture, Rect2(center - badge_size * 0.5, badge_size), false, score_view.modulate)
	else:
		var scale_factor := 0.30 if session.goal == CourseStage.Goal.EGGS else 0.29
		GameArt.draw_prize(self, session.goal, center, badge_size.x * scale_factor, badge_phase - spin_remaining, score_view.modulate.a)
	if stage_view.visible:
		var fade := stage_view.modulate.a
		draw_circle(stage_dot, 4.6 * factor, Color(GameArt.PALETTE.letter_outline, fade), true, -1.0, true)
		draw_circle(stage_dot, 3.2 * factor, Color(GameArt.PALETTE.text, fade), true, -1.0, true)
	for flight in star_flights:
		var progress := smoothstep(0.0, 1.0, float(flight.age) / FLIGHT_TIME)
		var start: Vector2 = flight.origin * size
		var bend := Vector2(start.x, lerpf(start.y, center.y, 0.70))
		var point := start.bezier_interpolate(bend, center + Vector2.RIGHT * 35.0 * factor, center, progress)
		GameArt.draw_prize(self, flight.goal, point, lerpf(16.0, 12.5, progress) * factor, progress * TAU)

func _refresh_score() -> void:
	if session==null or layout.is_empty():
		return
	var factor: float = layout.factor
	var count := maxi(0, session.total_stars - star_flights.size())
	stage_view.visible = not session.timed and score_view.visible
	stage_number.visible = stage_view.visible
	if stage_view.visible:
		stage_view.configure(tr(&"STAGE"), 29.0 * factor, GameArt.PALETTE.text)
		stage_number.configure(str(session.wave_index + 1), STAGE_NUMBER_SIZE * factor)
	var value := str(count) if session.timed else tr(&"COURSE_SCORE").format({"count": count, "total": session.goal_stars})
	score_view.configure(value, (37.0 if session.timed else 32.0) * factor)
	_position_score()

func _position_score() -> void:
	var factor: float = layout.factor
	var meter: Rect2 = layout.meter
	var reveal := smoothstep(0.0, 1.0, meter_reveal)
	var travel := meter.size.y + 17.0 * factor
	meter_view.position.y = meter.position.y - travel * (1.0 - reveal)
	var pause_button: Rect2 = layout.pause
	var center_y := lerpf(pause_button.get_center().y, meter.end.y + 31.0 * factor, reveal)
	stage_view.position = Vector2(meter.position.x, center_y - stage_view.size.y * 0.5)
	var score_x := meter.position.x
	if stage_view.visible:
		stage_number.position = Vector2(stage_view.get_rect().end.x + 1.0 * factor, center_y - stage_number.size.y * 0.5)
		# The digits have an even advance, so the dot stays halfway between them.
		var number_end := stage_number.get_rect().end.x - ScoreDigits.MARGIN
		stage_dot = Vector2(number_end + STAGE_GAP * 0.5 * factor, center_y)
		score_x = number_end + STAGE_GAP * factor - ScoreDigits.MARGIN
	score_view.position = Vector2(score_x, center_y - score_view.size.y * 0.5)
	badge_target_x = score_view.get_rect().end.x + 16.0 * factor
	if badge_x < 0.0:
		badge_x = badge_target_x
