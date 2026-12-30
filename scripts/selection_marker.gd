class_name SelectionMarker
extends Node2D
## A pair of arrows beside an item that the left and right keys replace.
## They share the color of those keys.

const ARROW_SIZE := 31.0

var ink := MenuLettering.material()
var arrows: Array[SculptedLabel] = []
var clock := 0.0
var factor := 1.0
var rest: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]

func _ready() -> void:
	for i in 2:
		arrows.append(MenuLettering.label(self, ink))

func mark(face: Rect2, scale_factor: float) -> void:
	factor = scale_factor
	var center := face.get_center()
	for i in 2:
		var side := 2 * i - 1
		var arrow := arrows[i]
		arrow.configure("", ARROW_SIZE * factor, GameArt.PALETTE.key_face, side)
		rest[i] = center + Vector2(side * (face.size.x * 0.5 + 21.0 * factor), 0.0) - arrow.size * 0.5
		arrow.position = rest[i]

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock += delta
	var travel := (1.0 - cos(clock * TAU / 1.15)) * 1.6 * factor
	for i in arrows.size():
		arrows[i].position = rest[i] + Vector2(2 * i - 1, 0) * travel
