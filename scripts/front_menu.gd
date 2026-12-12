class_name FrontMenu
extends Control

signal action_requested
signal action_feedback(direction: int)

const ROWS := [&"PLAY", &"CUSTOMIZE", &"STATS", &"SETTINGS", &"ABOUT"]
@export var palette: MenuPalette = preload("res://assets/menu_green.tres"):
	set(value):
		palette = value
		if is_node_ready():
			_apply_palette()

var checker := ShaderMaterial.new()
var shade := ColorRect.new()
var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var words: Array[SculptedLabel] = []
var hit_rows: Array[TapTarget] = []
var selection := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	checker.shader = preload("res://shaders/menu_checker.gdshader")
	_apply_palette()
	shade.material = checker
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	for i in ROWS.size():
		words.append(MenuLettering.label(self, ink))
		var row := TapTarget.new()
		row.pressed.connect(_press_row.bind(i))
		hit_rows.append(row)
		add_child(row)
	add_child(marker)

func _apply_palette() -> void:
	checker.set_shader_parameter("light_tile", palette.light_tile)
	checker.set_shader_parameter("dark_tile", palette.dark_tile)

func _press_row(_pointer: int, index: int) -> void:
	if selection != index:
		selection = index
		relayout()
		action_feedback.emit(1)
	elif index == 0:
		navigate(0)

func navigate(direction: int) -> void:
	action_feedback.emit(direction)
	if direction != 0:
		selection = posmod(selection + direction, ROWS.size())
		relayout()
	elif selection == 0:
		action_requested.emit()

func reset_selection() -> void:
	selection = 0
	relayout()

func relayout() -> void:
	if not visible:
		return
	shade.size = size
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	var factor: float = layout.factor
	var top := safe.position.y + safe.size.y * 0.27
	var bottom: float = minf(safe.position.y + safe.size.y * 0.61, layout.controls_top - 70.0 * factor)
	var space := (bottom - top) / (ROWS.size() - 1)
	var tall_screen := smoothstep(1.78, 2.2, safe.size.y / maxf(safe.size.x, 1.0))
	var type_scale := minf(factor * lerpf(1.0, 1.08, tall_screen), space / 80.0)
	var colors := GameArt.PALETTE
	for i in ROWS.size():
		var face := colors.text if i == 0 else colors.unavailable_text
		if i == selection:
			face = colors.accent if i == 0 else colors.unavailable_selected
		var center := Vector2(safe.get_center().x, top + i * space)
		MenuLettering.place(words[i], tr(ROWS[i]), center, (50.0 if i == selection else 44.0) * type_scale, face, safe.size.x - 90.0 * factor)
		hit_rows[i].position = Vector2(safe.position.x + 30.0 * factor, center.y - space * 0.5)
		hit_rows[i].size = Vector2(safe.size.x - 60.0 * factor, space)
	marker.mark(words[selection], factor)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()
