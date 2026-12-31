class_name MenuArrow
extends Node2D
## A small copy of the left and right keys, with the thickness of the letters.
## Draws once. Only its transform changes, because controls snap to whole
## pixels and a slow movement of a few pixels would look like jumps.

## Sizes at a type size of 44 points.
const HALF_HEIGHT := 13.0
const HALF_WIDTH := HALF_HEIGHT * 0.866
const DEPTH := 8.4
const CORNER := 5.0

var pointing := 1:
	set(value):
		pointing = value
		queue_redraw()
## Orange arrows show what the round key confirms, light ones copy the side keys.
var action := false:
	set(value):
		action = value
		queue_redraw()

func _outline() -> PackedVector2Array:
	var corners := [Vector2(HALF_WIDTH, 0), Vector2(-HALF_WIDTH, HALF_HEIGHT), Vector2(-HALF_WIDTH, -HALF_HEIGHT)]
	var result := PackedVector2Array()
	for i in 3:
		var corner: Vector2 = corners[i]
		var start := corner.move_toward(corners[(i + 2) % 3], CORNER)
		var end := corner.move_toward(corners[(i + 1) % 3], CORNER)
		for j in 7:
			var t := j / 6.0
			result.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
	for i in result.size():
		result[i].x *= pointing
	return result

func _ring(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, width, true)

func _draw() -> void:
	var colors := GameArt.PALETTE
	var face := _outline()
	var solid := PackedVector2Array()
	# The face and the side together are centered on the origin.
	for i in face.size():
		face[i].y -= DEPTH * 0.5
		solid.append(face[i])
		solid.append(face[i] + Vector2.DOWN * DEPTH)
	var body := Geometry2D.convex_hull(solid)
	body.resize(body.size() - 1) # convex_hull repeats the first vertex.
	var side := colors.accent_side if action else colors.relief_side.lerp(colors.title_side_dark, 0.45)
	_ring(body, colors.letter_outline, 3.4)
	draw_colored_polygon(body, side)
	_ring(body, side, 0.8)
	var top := colors.accent_light if action else colors.relief_top
	var bottom := colors.accent if action else colors.relief_bottom
	var paint := PackedColorArray()
	for point in face:
		paint.append(top.lerp(bottom, smoothstep(-HALF_HEIGHT, HALF_HEIGHT * 0.6, point.y + DEPTH * 0.5)))
	draw_polygon(face, paint)
	_ring(face, top.lerp(bottom, 0.5), 0.8)
