class_name RunMenu
extends Control

enum Action { RESUME, RESTART, BACK, LOBBY, NEXT }
const ACTION_KEYS := {
	Action.NEXT: &"NEXT_COURSE", Action.RESUME: &"RESUME", Action.RESTART: &"RESTART",
	Action.BACK: &"BACK", Action.LOBBY: &"LOBBY",
}
const END_KEYS := [&"TIME_UP", &"FALL", &"CRUSH", &"COLLISION", &"COURSE_COMPLETE", &"BOMB_HIT", &"FLOODED"]
const ROW_HEIGHT := 60.0
const ITEM_SIZE := 35.0
const TRIAL_STARS_SIZE := 35.0
const TIMED_SCORE_SIZE := 78.0
const COURSE_TITLE_Y := 0.145
const COURSE_ACTIONS_Y := 0.445
const TIMED_TITLE_Y := 0.17
const TIMED_ACTIONS_Y := 0.462
const CAPTION_GAP := 16.0
const REWARD_LINE_GAP := 12.0
const REWARD_GAP := 76.0
const COINS_SIZE := 33.0
const DAILY_GAP := 44.0
const DAILY_SIZE := 25.0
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
var record_label: SculptedLabel
var unlocked_color: StringName
var reward: SculptedLabel
var _first_row := Vector2.ZERO
var _unit := 1.0
var _safe_width := 0.0
var center := Vector2(270,400)
var scale_factor := 1.0
var heading_view: SculptedLabel
## Ready-made glyphs, so that a pause or a result never waits for 3D text.
var item_views: Array[PickerLabel] = []
var score_view: SculptedLabel
var earned_view: ScoreDigits
var earned_coins := 0
## The task of the day was completed in this attempt.
var daily_paid := false
var coins_view := CoinCount.new()
var daily_view := PickerLabel.new()
var daily_coins := CoinCount.new()
var star_center: Vector2
var star_radius: float
var star_phase := 0.0
var stage_count := 0
var failed_stage := 0
var cursor := SelectionMarker.new(SelectionMarker.Way.TOWARD)
var row_ink := MenuLettering.relief_material()
var selected_ink := MenuLettering.relief_material(MenuLettering.Role.SELECTED)
var reveal: Tween
var show_run_score := false
var new_record := false
## A finished run in slow motion. The caption says why it set no record.
var slowed := false
var celebrates_result := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_view = MenuLettering.label(self, lettering_material)
	score_view = MenuLettering.label(self, lettering_material, 0.13)
	earned_view = ScoreDigits.new()
	earned_view.material = lettering_material
	add_child(earned_view)
	record_label = MenuLettering.label(self, lettering_material, 0.17)
	reward = MenuLettering.label(self, lettering_material, 0.14)
	for coins: CoinCount in [coins_view, daily_coins]:
		coins.prefix = "+"
		add_child(coins)
	daily_view.material = lettering_material
	add_child(daily_view)
	add_child(cursor)
	hide()

func show_state(session: RunSession, has_lobby: bool = false, beat_record: bool = false) -> void:
	if reveal:
		reveal.kill()
	visible = session.state != RunSession.State.RUNNING
	if not visible:
		return
	selected = 0
	cursor.reset()
	show_run_score = session.state == RunSession.State.FINISHED and session.timed
	failed_stage = 0
	slowed = session.slowed and (show_run_score or session.end_reason == RunSession.EndReason.COURSE_COMPLETE)
	new_record = show_run_score and beat_record and not slowed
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
		var item := PickerLabel.new(PickerLabel.Style.TITLE)
		add_child(item)
		item_views.append(item)
	heading_key = &"PAUSED" if session.state == RunSession.State.PAUSED else END_KEYS[session.end_reason]
	celebrates_result = new_record or course_result_ms >= 0
	score = session.attempt_stars if show_run_score or course_result_ms >= 0 else 0
	modulate.a = 0.0
	refresh_layout(true)
	for coins: CoinCount in [coins_view, daily_coins]:
		if coins.visible:
			coins.spin()
	var completed := course_result_ms >= 0
	position.y = 14.0 * scale_factor if completed else 0.0
	reveal = create_tween().set_trans(Tween.TRANS_SINE)
	# Spread first-time TextMesh generation over the existing fade-in.
	# Input uses options immediately. Cancelling reveal also cancels this work.
	reveal.tween_interval(0.018)
	reveal.tween_callback(_layout_actions)
	reveal.tween_interval(0.017)
	if completed:
		reveal.tween_callback(_layout_result)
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
	_unit = minf(scale_factor, safe.size.y / 900.0)
	_safe_width = safe.size.x
	var completed := course_result_ms >= 0
	var last_y := (options.size() - 1) * ROW_HEIGHT
	var title_gap := 139.0 if failed_stage > 0 else 65.0
	_first_row = center - Vector2.DOWN * (last_y - title_gap) * 0.5 * _unit
	var title_center := _first_row - Vector2.DOWN * title_gap * _unit
	if completed or show_run_score:
		_first_row.y = safe.position.y + safe.size.y * (COURSE_ACTIONS_Y if completed else TIMED_ACTIONS_Y)
		title_center.y = safe.position.y + safe.size.y * (COURSE_TITLE_Y if completed else TIMED_TITLE_Y)
	var colors := GameArt.PALETTE
	var heading_ink := colors.title
	var heading_width := _safe_width * 0.87 if completed else _safe_width - 32.0 * _unit
	var title_size := 46.0 if completed or failed_stage > 0 else 43.0
	heading_view.scale = Vector2.ONE
	record_label.scale = Vector2.ONE
	MenuLettering.place(heading_view, tr(heading_key), title_center, title_size * _unit, heading_ink, heading_width)
	if not stagger:
		_layout_actions()
	reward.visible = completed and not unlocked_color.is_empty()
	record_label.visible = slowed or new_record or (completed and personal_best)
	score_view.visible = completed or failed_stage > 0
	earned_view.visible = completed or show_run_score
	_layout_rewards(_first_row + Vector2.DOWN * (last_y + REWARD_GAP) * _unit, completed, completed or show_run_score)
	if show_run_score or (completed and not stagger):
		_layout_result()
	elif failed_stage > 0:
		var stage := tr(&"RESULT_STAGE").format({"number": failed_stage, "total": stage_count})
		MenuLettering.place(score_view, stage, _first_row + Vector2.UP * 84 * _unit, 29 * _unit, colors.text, _safe_width * 0.85)
	queue_redraw()

func _layout_actions() -> void:
	var colors := GameArt.PALETTE
	for i in item_views.size():
		var item := item_views[i]
		item.visible = i < options.size()
		if item.visible:
			var point := _first_row + Vector2.DOWN * i * ROW_HEIGHT * _unit
			item.material = selected_ink if i == selected else row_ink
			MenuLettering.place_row(item, tr(ACTION_KEYS[options[i]]), point, ITEM_SIZE * _unit, colors.accent if i == selected else colors.text, _safe_width - (2.0 * SelectionMarker.REACH + 40.0) * _unit)
	cursor.mark(item_views[selected])

func _layout_result() -> void:
	# Center the complete stack. The title and action anchors stay put
	# when a caption is added or the player changes the selected action.
	var colors := GameArt.PALETTE
	var midpoint := heading_view.get_rect().get_center().lerp(_first_row, 0.5)
	var width := _safe_width * 0.85
	var height: float
	if show_run_score:
		_layout_earned_stars(midpoint, TIMED_SCORE_SIZE * _unit, _safe_width)
		height = earned_view.point_size
	else:
		MenuLettering.place(score_view, CourseProgress.format_time(course_result_ms), midpoint, 80 * _unit, colors.text, width)
		height = score_view.ink_height()
	if record_label.visible:
		var caption := tr(&"NO_RECORD" if slowed else &"NEW_RECORD" if new_record else &"BEST_TIME")
		MenuLettering.place(record_label, caption, midpoint, 29 * _unit, colors.text if slowed else colors.reward, width)
	if reward.visible:
		var message := tr(&"NEW_COLOR").format({"color": tr(unlocked_color)})
		MenuLettering.place(reward, message, midpoint, 25 * _unit, colors.text, width)

	var extra := 0.0
	for line: SculptedLabel in [record_label, reward]:
		if not line.visible:
			continue
		var line_height := line.ink_height()
		extra += (CAPTION_GAP if extra == 0.0 else REWARD_LINE_GAP) * _unit
		line.position.y += (height + line_height) * 0.5 + extra
		extra += line_height
	var shift := extra * 0.5
	if show_run_score:
		earned_view.position.y -= shift
		star_center.y -= shift
	else:
		score_view.position.y -= shift
	if record_label.visible:
		record_label.position.y -= shift
	if reward.visible:
		reward.position.y -= shift

## Stars and coins of the attempt share one centered row below the actions.
func _layout_rewards(point: Vector2, completed: bool, shown: bool) -> void:
	coins_view.visible = shown and earned_coins > 0
	daily_view.visible = daily_paid and (shown or failed_stage > 0)
	daily_coins.visible = daily_view.visible
	var type := COINS_SIZE * _unit
	coins_view.show_amount(earned_coins)
	coins_view.place(point, type)
	var half := coins_view.size.x * 0.5
	if completed:
		_layout_earned_stars(point, TRIAL_STARS_SIZE * _unit, _safe_width)
		if coins_view.visible:
			var shift := half + 15.0 * _unit
			earned_view.position.x -= shift
			star_center.x -= shift
			coins_view.place(Vector2(star_center.x + star_radius + 30.0 * _unit + half * 2.0, point.y), type)
	else:
		coins_view.place(point + Vector2.RIGHT * half, type)
	if daily_view.visible:
		if coins_view.visible or completed:
			point.y += DAILY_GAP * _unit
		_layout_daily(point)

## The words and their coins are one centred group on one baseline.
func _layout_daily(point: Vector2) -> void:
	var type := DAILY_SIZE * _unit
	daily_coins.show_amount(DailyTask.REWARD)
	daily_coins.place(Vector2.ZERO, type)
	var paid := daily_coins.size.x + 9.0 * _unit
	daily_view.place(tr(&"DAILY_DONE"), point + Vector2.LEFT * paid * 0.5, type, _safe_width * 0.85 - paid)
	var words := daily_view.position.x + daily_view.size.x - MenuText.MARGIN
	daily_coins.place(Vector2(words + paid, point.y - MenuText.DIGIT_RISE * type), type)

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

func pulse_result(accent: float) -> void:
	if visible and celebrates_result:
		var target := record_label if new_record else heading_view
		target.scale = Vector2.ONE * lerpf(1.0, CELEBRATION_SCALE, accent)
