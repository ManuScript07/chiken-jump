class_name StarBadge
extends Control
## A still star beside a number.

var radius := 16.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func place(center: Vector2, new_radius: float) -> void:
	position = center
	radius = new_radius
	queue_redraw()

func _draw() -> void:
	GameArt.draw_star(self, Vector2.ZERO, radius, 0.0)
