class_name RunMenu
extends Control

const SELECTED_INK := Color("ac4928")
const INK := Color("644257")
const ROW_HEIGHT := 53.0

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
var score_view: SculptedLabel
var lobby := false
var lobby_course := false
var show_run_score := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_view = _label()
	for i in 3:
		item_views.append(_label())
	for i in 2:
		arrows.append(_label())
	score_view = _label()
	visible = false

func _label() -> SculptedLabel:
	var label := SculptedLabel.new()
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
	var factor := scale_factor
	var first_row := center - Vector2(0, 105.0 if lobby else 175.0) * factor
	var title_y := -86.0 if lobby else -62.0
	var title_size := 54.0 if lobby else 37.0
	_place(heading_view, heading, first_row + Vector2(0, title_y) * factor, title_size * factor, Color("643548"))
	for i in item_views.size():
		item_views[i].visible = i<options.size()
		if i<options.size():
			var is_selected := i == selected
			_place(item_views[i], options[i], first_row + Vector2(0, i * ROW_HEIGHT) * factor, (37.0 if is_selected else 30.0) * factor, SELECTED_INK if is_selected else INK)
	var baseline := first_row + Vector2(0, selected * ROW_HEIGHT) * factor
	var half_width := item_views[selected].size.x * 0.5 + 19.0 * factor
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		arrows[i].configure("", 23.0 * factor, SELECTED_INK, int(side) if lobby else -int(side))
		arrows[i].position = baseline + Vector2(side * half_width, -3.0 * factor) - arrows[i].size * 0.5
	score_view.visible = lobby or show_run_score
	if score_view.visible:
		var value := str(score)
		if lobby:
			value = "Три этапа" if lobby_course else "Рекорд  %d" % score
		var score_y := float(options.size() - 1) * ROW_HEIGHT + 54.0
		_place(score_view, value, first_row + Vector2(0.0 if lobby else 17.0, score_y) * factor, 25.0 * factor, INK)
	queue_redraw()

func _draw() -> void:
	if not lobby and show_run_score and star_texture!=null:
		var badge_size := 42.0 * scale_factor
		var badge_position := Vector2(score_view.position.x - badge_size + 5.0 * scale_factor, score_view.get_rect().get_center().y - badge_size * 0.5)
		draw_texture_rect(star_texture, Rect2(badge_position, Vector2.ONE * badge_size), false)
