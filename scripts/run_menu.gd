class_name RunMenu
extends Control

enum Action { RESUME, RESTART, BACK, LOBBY, NEXT }
const ACTION_KEYS := {
	Action.NEXT: &"NEXT_COURSE", Action.RESUME: &"RESUME", Action.RESTART: &"RESTART",
	Action.BACK: &"BACK", Action.LOBBY: &"LOBBY",
}
const END_KEYS := [&"TIME_UP", &"FALL", &"CRUSH", &"COLLISION", &"COURSE_COMPLETE", &"BOMB_HIT"]
const ROW_HEIGHT := 53.0
const TRIAL_STARS_SIZE := 37.0
const TIMED_SCORE_SIZE := 72.0
const REWARD_GAP := 76.0
const STAR_RADIUS_RATIO := 0.45
const STAR_GAP_RATIO := 0.2
const CELEBRATION_SCALE := 1.055

var lettering_material := MenuLettering.material()
var selected := 0
var options: Array[Action] = []
var heading_key := &"PAUSED"
var score := 0
var course_result_ms := -1
var personal_best := false
var time_label: SculptedLabel
var unlocked_color: StringName
var reward: SculptedLabel
var _first_row := Vector2.ZERO
var _unit := 1.0
var center := Vector2(270,400)
var scale_factor := 1.0
var heading_view: SculptedLabel
var item_views: Array[SculptedLabel] = []
var score_view: SculptedLabel
var earned_view: ScoreDigits
var star_center: Vector2
var star_radius: float
var star_phase := 0.0
var stage_count := 0
var failed_stage := 0
var marker := SelectionMarker.new()
var reveal: Tween
var show_run_score := false
var new_record := false
var celebrates_result := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_view = MenuLettering.label(self, lettering_material)
	score_view = MenuLettering.label(self, lettering_material, 0.13)
	earned_view = ScoreDigits.new()
	earned_view.material = lettering_material
	add_child(earned_view)
	time_label = MenuLettering.label(self, lettering_material, 0.17)
	reward = MenuLettering.label(self, lettering_material, 0.14)
	add_child(marker)
	hide()

func show_state(session: RunSession, has_lobby: bool = false, beat_record: bool = false) -> void:
	if reveal:
		reveal.kill()
	visible = session.state != RunSession.State.RUNNING
	if not visible:
		return
	selected = 0
	show_run_score = session.state == RunSession.State.FINISHED and session.timed
	failed_stage = 0
	new_record = show_run_score and beat_record
	options.assign([Action.RESUME, Action.RESTART] if session.state == RunSession.State.PAUSED else [Action.RESTART])
	course_result_ms = -1
	if session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.COURSE_COMPLETE:
		course_result_ms = roundi(session.elapsed * 1000.0)
		if session.has_next_course:
			options.push_front(Action.NEXT)
	elif session.state == RunSession.State.FINISHED and not session.timed:
		failed_stage = session.wave_index + 1
	if has_lobby:
		options.append(Action.BACK)
		options.append(Action.LOBBY)
	while item_views.size() < options.size():
		item_views.append(MenuLettering.label(self, lettering_material))
	heading_key = &"PAUSED" if session.state == RunSession.State.PAUSED else END_KEYS[session.end_reason]
	if new_record:
		heading_key = &"NEW_RECORD"
	celebrates_result = new_record or (session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.COURSE_COMPLETE)
	score = session.attempt_stars if show_run_score or course_result_ms >= 0 else 0
	modulate.a = 0.0
	refresh_layout(true)
	var completed := course_result_ms >= 0
	position.y = 14.0 * scale_factor if completed else 0.0
	reveal = create_tween().set_trans(Tween.TRANS_SINE)
	# Spread first-time TextMesh generation over the existing fade-in.
	# Input uses options immediately. Cancelling reveal also cancels this work.
	reveal.tween_interval(0.018)
	reveal.tween_callback(_layout_actions)
	reveal.tween_interval(0.017)
	if completed:
		reveal.tween_callback(_layout_course_time)
	reveal.tween_property(self, "modulate:a", 1.0, 0.29 if completed else 0.19)
	if completed:
		reveal.parallel().tween_property(self, "position:y", 0.0, 0.33).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func navigate(direction: int) -> void:
	if not visible or options.size() < 2:
		return
	selected = posmod(selected + direction, options.size())
	_layout_actions()

func selected_action() -> Action:
	return options[selected]

func refresh_layout(stagger := false) -> void:
	if not visible or heading_view == null or options.is_empty():
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var factor := minf(scale_factor, safe.size.y / 900.0)
	var show_time := course_result_ms >= 0
	var title_y := -65.0
	var last_y := (options.size() - 1) * ROW_HEIGHT
	var first_y := -144.0 if show_run_score else -126.0 if failed_stage > 0 else title_y
	var first := center - Vector2(0, (first_y + last_y) * 0.5) * factor
	if show_time:
		first.y = safe.position.y + safe.size.y * 0.445
	var colors := GameArt.PALETTE
	var heading_ink := colors.accent if celebrates_result else colors.title
	var heading_width := (size.x - 32.0 * factor) / (CELEBRATION_SCALE if celebrates_result else 1.0)
	heading_view.scale = Vector2.ONE
	MenuLettering.place(heading_view, tr(heading_key), first + Vector2(0, title_y) * factor, 43.0 * factor, heading_ink, heading_width)
	_first_row = first
	_unit = factor
	if not stagger:
		_layout_actions()
	reward.visible = show_time and not unlocked_color.is_empty()
	time_label.visible = show_time
	score_view.visible = show_time or failed_stage > 0
	earned_view.visible = show_time or show_run_score
	if show_time:
		_layout_earned_stars(first + Vector2.DOWN * (last_y + REWARD_GAP) * factor, TRIAL_STARS_SIZE * factor, safe.size.x)
		if not stagger:
			_layout_course_time()
	elif show_run_score:
		_layout_earned_stars(first + Vector2.DOWN * first_y * factor, TIMED_SCORE_SIZE * factor, safe.size.x)
	elif failed_stage > 0:
		var stage := tr(&"RESULT_STAGE").format({"number": failed_stage, "total": stage_count})
		MenuLettering.place(score_view, stage, first + Vector2.UP * 126 * factor, 32 * factor, colors.text, safe.size.x * 0.85)
	queue_redraw()

func _layout_actions() -> void:
	var colors := GameArt.PALETTE
	for i in item_views.size():
		var item := item_views[i]
		item.visible = i < options.size()
		if item.visible:
			var size_factor := 37.0 if i == selected else 30.0
			var ink := colors.accent if i == selected else colors.text
			var point := _first_row + Vector2.DOWN * i * ROW_HEIGHT * _unit
			MenuLettering.place(item, tr(ACTION_KEYS[options[i]]), point, size_factor * _unit, ink, size.x - 90 * _unit)
	marker.mark(item_views[selected], _unit)

func _layout_course_time() -> void:
	var safe := MobileLayout.safe_rect(get_viewport())
	var colors := GameArt.PALETTE
	var unit := minf(_unit, safe.size.y / 960.0)
	var top := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.119)
	var caption := tr(&"BEST_TIME" if personal_best else &"FINISH_TIME")
	MenuLettering.place(time_label, caption, top, 36 * unit, colors.accent if personal_best else colors.text)
	MenuLettering.place(score_view, CourseProgress.format_time(course_result_ms), top + Vector2.DOWN * 76 * unit, 80 * unit, colors.text, safe.size.x * 0.85)
	if reward.visible:
		var message := tr(&"NEW_COLOR").format({"color": tr(unlocked_color)})
		MenuLettering.place(reward, message, top + Vector2.DOWN * 145 * unit, 27 * unit, colors.text, safe.size.x * 0.86)

func _layout_earned_stars(center_point: Vector2, font_size: float, safe_width: float) -> void:
	var digits := str(score)
	# Reserve space for the star at full width so rotation never shifts the digits.
	var width_units := digits.length() * ScoreDigits.ADVANCE + 2 * STAR_RADIUS_RATIO + STAR_GAP_RATIO
	var unit := minf(font_size, safe_width * 0.85 / width_units)
	earned_view.configure(digits, unit)
	star_radius = STAR_RADIUS_RATIO * unit
	var gap := STAR_GAP_RATIO * unit
	earned_view.position = center_point - earned_view.size * 0.5 - Vector2.RIGHT * (star_radius + gap * 0.5)
	star_center = center_point + Vector2.RIGHT * (earned_view.size.x + gap) * 0.5

func _process(delta: float) -> void:
	if visible and earned_view.visible:
		star_phase = fposmod(star_phase + delta * 2.4, TAU)
		queue_redraw()

func _draw() -> void:
	if earned_view.visible:
		GameArt.draw_star(self, star_center, star_radius, sin(star_phase))

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_layout()

func pulse_heading(accent: float) -> void:
	if visible and celebrates_result:
		heading_view.scale = Vector2.ONE * lerpf(1.0, CELEBRATION_SCALE, accent)
