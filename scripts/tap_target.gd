class_name TapTarget
extends Control

signal tapped

var touch_index := -1
var mouse_down := false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			accept_event()
		elif event.index == touch_index and not event.pressed:
			touch_index = -1
			accept_event()
			if not event.canceled and Rect2(Vector2.ZERO, size).has_point(event.position):
				tapped.emit()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var activated: bool = mouse_down and not event.pressed
		mouse_down = event.pressed
		accept_event()
		if activated and Rect2(Vector2.ZERO, size).has_point(event.position):
			tapped.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		cancel_press()

func cancel_press() -> void:
	touch_index = -1
	mouse_down = false
