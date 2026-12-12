class_name TapTarget
extends Control

signal pressed(pointer: int)

const MOUSE_POINTER := -1

var touch_index := -1
var mouse_down := false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and touch_index == -1:
			touch_index = event.index
			accept_event()
			pressed.emit(event.index)
		elif event.index == touch_index and (not event.pressed or event.canceled):
			touch_index = -1
			accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var activated: bool = event.is_pressed() and not mouse_down
		mouse_down = event.is_pressed()
		accept_event()
		if activated and Rect2(Vector2.ZERO, size).has_point(event.position):
			pressed.emit(MOUSE_POINTER)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		cancel_press()

func cancel_press() -> void:
	touch_index = -1
	mouse_down = false
