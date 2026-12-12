class_name RunMenu
extends Control

enum Action { RESUME, RESTART, LOBBY, NEXT }
const ACTION_KEYS := {Action.NEXT: &"NEXT_COURSE", Action.RESUME: &"RESUME", Action.RESTART: &"RESTART", Action.LOBBY: &"LOBBY"}
const END_KEYS := [&"TIME_UP", &"FALL", &"CRUSH", &"COLLISION", &"COURSE_COMPLETE", &"BOMB_HIT"]
const ROW_HEIGHT := 53.0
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
var center := Vector2(270,400)
var scale_factor := 1.0
var heading_view: SculptedLabel
var item_views: Array[SculptedLabel] = []
var score_view: SculptedLabel
var marker := SelectionMarker.new()
var reveal: Tween
var show_run_score := false
var new_record := false
var celebrates_result := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_view = MenuLettering.label(self, lettering_material)
	for i in 3:
		item_views.append(MenuLettering.label(self, lettering_material))
	score_view = MenuLettering.label(self, lettering_material, 0.13)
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
	new_record = show_run_score and beat_record
	options.assign([Action.RESUME, Action.RESTART] if session.state == RunSession.State.PAUSED else [Action.RESTART])
	course_result_ms = -1
	if session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.COURSE_COMPLETE:
		course_result_ms = roundi(session.elapsed * 1000.0)
		if session.has_next_course:
			options.push_front(Action.NEXT)
	if has_lobby:
		options.append(Action.LOBBY)
	heading_key = &"PAUSED" if session.state == RunSession.State.PAUSED else END_KEYS[session.end_reason]
	if new_record:
		heading_key = &"NEW_RECORD"
	celebrates_result = new_record or (session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.COURSE_COMPLETE)
	score = session.total_stars
	refresh_layout()
	modulate.a = 0.0
	var completed := course_result_ms >= 0
	position.y = 14.0 * scale_factor if completed else 0.0
	reveal = create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_interval(0.035)
	reveal.tween_property(self, "modulate:a", 1.0, 0.29 if completed else 0.19)
	if completed:
		reveal.parallel().tween_property(self, "position:y", 0.0, 0.33).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func navigate(direction: int) -> void:
	if not visible or options.size() < 2:
		return
	selected = posmod(selected + direction, options.size())
	refresh_layout()

func selected_action() -> Action:
	return options[selected]

func refresh_layout() -> void:
	if heading_view == null or options.is_empty():
		return
	var factor := scale_factor
	var show_time := course_result_ms >= 0
	if show_time:
		factor = minf(factor, size.y / 960.0)
	var title_y := -65.0
	var last_y := (options.size() - 1) * ROW_HEIGHT
	var first_y := -144.0 if show_run_score or show_time else title_y
	var first := center - Vector2(0, (first_y + last_y) * 0.5) * factor
	var colors := GameArt.PALETTE
	var heading_ink := colors.accent if celebrates_result else colors.title
	var heading_width := (size.x - 32.0 * factor) / (CELEBRATION_SCALE if celebrates_result else 1.0)
	heading_view.scale = Vector2.ONE
	MenuLettering.place(heading_view, tr(heading_key), first + Vector2(0, title_y) * factor, 43.0 * factor, heading_ink, heading_width)
	for i in item_views.size():
		var item := item_views[i]
		item.visible = i < options.size()
		if item.visible:
			var size_factor := 37.0 if i == selected else 30.0
			var ink := colors.accent if i == selected else colors.text
			MenuLettering.place(item, tr(ACTION_KEYS[options[i]]), first + Vector2(0, i * ROW_HEIGHT) * factor, size_factor * factor, ink, size.x - 90 * factor)
	marker.mark(item_views[selected], factor)
	reward.visible = show_time and not unlocked_color.is_empty()
	time_label.visible = show_time
	score_view.visible = show_run_score or show_time
	if show_time:
		var safe := MobileLayout.safe_rect(get_viewport())
		var unit := minf(factor, safe.size.y / 960.0)
		var top := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.145)
		var caption := tr(&"BEST_TIME" if personal_best else &"FINISH_TIME")
		MenuLettering.place(time_label, caption, top, 36 * unit, colors.accent if personal_best else colors.text)
		MenuLettering.place(score_view, CourseProgress.format_time(course_result_ms), top + Vector2.DOWN * 76 * unit, 80 * unit, colors.text, safe.size.x * 0.85)
		if reward.visible:
			var message := tr(&"NEW_COLOR").format({"color": tr(unlocked_color)})
			MenuLettering.place(reward, message, top + Vector2.DOWN * 145 * unit, 27 * unit, colors.text, safe.size.x * 0.86)
	elif show_run_score:
		MenuLettering.place(score_view, str(score), first + Vector2(0, first_y) * factor, 78.0 * factor, colors.text)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_layout()

func pulse_heading(accent: float) -> void:
	if visible and celebrates_result:
		heading_view.scale = Vector2.ONE * lerpf(1.0, CELEBRATION_SCALE, accent)
