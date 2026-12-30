class_name MenuSkyline
extends Node2D
## Shadows of a few toys that turn on a disk below the menu list. The same
## projection as in the game, reduced to five boxes.

const LAMP := 5.2
const SPEED := 0.16
## Position on the disk, half width, half depth and height.
const TOYS := [
	[-1.95, 0.25, 0.36, 0.36, 0.50],
	[-1.05, -0.95, 0.27, 0.34, 0.98],
	[-0.05, 0.70, 0.86, 0.17, 0.30],
	[0.85, -0.45, 0.24, 0.24, 1.18],
	[2.00, 0.30, 0.40, 0.26, 0.78],
]
var tint := Color.WHITE
var reflection := Color.TRANSPARENT
var angle := 0.6

func _process(delta: float) -> void:
	if is_visible_in_tree():
		angle = fposmod(angle + delta * SPEED, TAU)
		queue_redraw()

func _draw() -> void:
	for toy: Array in TOYS:
		var points := PackedVector2Array()
		for side_x: float in [-1.0, 1.0]:
			for side_z: float in [-1.0, 1.0]:
				var corner := Vector2(toy[0] + side_x * toy[2], toy[1] + side_z * toy[3]).rotated(angle)
				var spread := LAMP / (LAMP - corner.y)
				points.append(Vector2(corner.x * spread, 0.0))
				points.append(Vector2(corner.x * spread, -toy[4] * spread))
		var shape := Geometry2D.convex_hull(points)
		shape.resize(shape.size() - 1) # convex_hull repeats the first vertex.
		draw_colored_polygon(shape, tint)
		for i in shape.size():
			shape[i].y *= -0.42
		draw_colored_polygon(shape, reflection)
