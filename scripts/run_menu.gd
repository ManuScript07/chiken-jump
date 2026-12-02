class_name RunMenu
extends Control

const SCORE_INK := Color("e54770")
const SELECTED_INK := Color("f4ae46")
const ROW_HEIGHT := 53.0

const CAPTION_INK := Color("ffead0")
var selection_motion: Tween
var lettering_material := ShaderMaterial.new()
var selected := 0
var options: Array[String] = []
var heading := ""
var score := 0
var star_texture: Texture2D
var center := Vector2(270,400)
var scale_factor := 1.0
var heading_view: SculptedLabel
var item_views: Array[SculptedLabel] = []
var arrows: Array[SculptedLabel] = []
var record_view: SculptedLabel
var score_view: SculptedLabel
var lobby := false
var lobby_course := false
var show_run_score := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lettering_material.shader = preload("res://shaders/menu_letter_edge.gdshader")
	heading_view = _label()
	for i in 3:
		item_views.append(_label())
	for i in 2:
		arrows.append(_label())
	record_view = _label()
	record_view.letter_depth = 0.13
	score_view = _label()
	score_view.letter_depth = 0.13
	visible = false

func _label() -> SculptedLabel:
	var label := SculptedLabel.new()
	label.material = lettering_material
	add_child(label)
	return label

func show_state(session: RunSession, has_lobby: bool = false) -> void:
	lobby = false
	show_run_score = session.state==RunSession.State.FINISHED and session.timed
	selected = 0
	visible = session.state!=RunSession.State.RUNNING
	options.assign(["Продолжить","Заново"] if session.state==RunSession.State.PAUSED else ["Заново"])
	heading = "Пауза"
	if session.state==RunSession.State.FINISHED:
		heading = ["Время вышло","Падение","Зажало","Столкновение","Все этапы пройдены"][session.end_reason]
	if has_lobby and visible:
		options.append("В лобби")
	score = session.total_stars
	refresh_layout()

func show_lobby(course: bool, best: int) -> void:
	lobby = true
	lobby_course = course
	visible = true
	selected = 0
	heading = "Куратень"
	options.assign(["Испытания" if course else "На время"])
	score = best
	refresh_layout()

func navigate(direction: int) -> void:
	if visible and not options.is_empty():
		selected = posmod(selected+direction,options.size())
		refresh_layout()
		_animate_selection(Vector2.DOWN * direction)

func _stop_selection_motion() -> void:
	if selection_motion:
		selection_motion.kill()
	for item in item_views:
		item.modulate.a = 1.0

func _animate_selection(axis: Vector2) -> void:
	var item := item_views[selected]
	var rest := item.position
	item.position += axis * 15.0 * scale_factor
	item.modulate.a = 0.65
	selection_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	selection_motion.tween_property(item, "position", rest, 0.16)
	selection_motion.tween_property(item, "modulate:a", 1.0, 0.14)
	for arrow in arrows:
		var anchor := arrow.position
		arrow.position += axis * 11.0 * scale_factor
		selection_motion.tween_property(arrow, "position", anchor, 0.16)

func selected_action() -> String:
	match options[selected]:
		"Продолжить": return "resume"
		"В лобби": return "lobby"
		_: return "restart"

func _place(label: SculptedLabel, text_value: String, baseline: Vector2, font_size: float, color: Color) -> void:
	label.configure(text_value,font_size,color)
	label.position = baseline - label.size * 0.5 - Vector2(0, font_size * 0.08)

func refresh_layout() -> void:
	if heading_view==null or options.is_empty():
		return
	_stop_selection_motion()
	var factor := scale_factor
	var title_y := -74.0 if lobby else -65.0
	var last_y := (options.size() - 1) * ROW_HEIGHT + (48.0 if lobby or show_run_score else 0.0)
	var first_row := center - Vector2(0, (title_y + last_y) * 0.5) * factor
	var title_size := 57.0 if lobby else 43.0
	var title_width := get_viewport_rect().size.x - 32.0 * factor
	var heading_width := SculptedLabel.LETTERING_FONT.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	title_size = minf(title_size, 48.0 * title_width / (maxf(heading_width, 1.0) * factor))
	_place(heading_view, heading, first_row + Vector2(0, title_y) * factor, title_size * factor, Color("dc3c65"))
	for i in item_views.size():
		item_views[i].visible = i<options.size()
		if i<options.size():
			var is_selected := i == selected
			_place(item_views[i], options[i], first_row + Vector2(0, i * ROW_HEIGHT) * factor, (37.0 if is_selected else 30.0) * factor, SELECTED_INK if is_selected else CAPTION_INK)
	var baseline := first_row + Vector2(0, selected * ROW_HEIGHT) * factor
	var half_width := item_views[selected].size.x * 0.5 + 19.0 * factor
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		arrows[i].configure("", 23.0 * factor, SELECTED_INK, int(side) if lobby else -int(side))
		arrows[i].position = baseline + Vector2(side * half_width, -3.0 * factor) - arrows[i].size * 0.5
	record_view.visible = lobby and not lobby_course
	score_view.visible = lobby or show_run_score
	if score_view.visible:
		var value := str(score)
		if lobby and lobby_course:
			value = "Три этапа"
		var score_y := float(options.size() - 1) * ROW_HEIGHT + 48.0
		_place(score_view, value, first_row + Vector2(0.0 if lobby and lobby_course else -17.0, score_y) * factor, 29.0 * factor, CAPTION_INK if lobby and lobby_course else SCORE_INK)
		if record_view.visible:
			record_view.configure("Рекорд", 29.0 * factor, CAPTION_INK)
			var number_width := score_view.size.x
			var badge_width := 32.0 * factor
			var row_width := record_view.size.x + number_width + badge_width
			record_view.position = Vector2(center.x - row_width * 0.5, score_view.position.y)
			score_view.position.x = record_view.get_rect().end.x + number_width - score_view.size.x
		elif show_run_score:
			score_view.position.x = center.x + 7.0 * factor - score_view.size.x
	queue_redraw()

func _draw() -> void:
	if (show_run_score or (lobby and not lobby_course)) and star_texture!=null:
		var badge_size := 42.0 * scale_factor
		var badge_position := Vector2(score_view.get_rect().end.x - 4.0 * scale_factor, score_view.get_rect().get_center().y - badge_size * 0.5)
		draw_texture_rect(star_texture, Rect2(badge_position, Vector2.ONE * badge_size), false)
