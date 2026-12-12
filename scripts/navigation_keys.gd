class_name NavigationKeys
extends Control

signal pressed(direction: int)
const ACTIONS := ["left", "right", "jump"]
const DIRECTIONS := [-1, 1, 0]
var keys: Array[SculptedKey] = []
var buttons: Array[TapTarget] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in ACTIONS.size():
		var key := SculptedKey.new()
		key.kind = ACTIONS[i]
		keys.append(key)
		add_child(key)
		var button := TapTarget.new()
		button.pressed.connect(_press_button.bind(i))
		buttons.append(button)
		add_child(button)

func layout(metrics: Dictionary) -> void:
	for i in ACTIONS.size():
		var visual: Rect2 = metrics[ACTIONS[i]]
		keys[i].position = visual.position
		keys[i].size = visual.size
		var hit: Rect2 = metrics.hits[ACTIONS[i]]
		buttons[i].position = hit.position
		buttons[i].size = hit.size

func set_menu_input(enabled: bool) -> void:
	for button in buttons:
		button.cancel_press()
		button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE

func activate(direction: int) -> void:
	var index := 2 if direction == 0 else 0 if direction == -1 else 1
	keys[index].press()
	pressed.emit(direction)

func _press_button(pointer: int, index: int) -> void:
	keys[index].hold_pointer(pointer)
	pressed.emit(DIRECTIONS[index])
