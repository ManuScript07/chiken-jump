class_name SelectionMarker
extends Node2D

var ink := MenuLettering.material()
var arrows: Array[SculptedLabel] = []
var word: SculptedLabel
var clock := 0.0
var factor := 1.0
var rest: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var word_origin := Vector2.ZERO
var inward := false

func _ready() -> void:
	for i in 2:
		arrows.append(MenuLettering.label(self, ink))

func mark(label: SculptedLabel, scale_factor: float, outward: bool = false, arrow_y_offset: float = 0.0) -> void:
	if is_instance_valid(word):
		word.rotation = 0.0
		word.scale = Vector2.ONE
	factor = scale_factor
	word = label
	word_origin = label.position
	inward = not outward
	clock = 0.0
	var center := label.position + Vector2(label.size.x * 0.5, label.optical_center_y() + arrow_y_offset)
	for i in 2:
		var side := 2 * i - 1
		var arrow := arrows[i]
		arrow.configure("", 22.0 * factor, MenuLettering.SELECTED_INK, side if outward else -side)
		rest[i] = center + Vector2(side * (label.size.x * 0.5 + 15.0 * factor), 0.0) - arrow.size * 0.5
		arrow.position = rest[i]

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(word):
		return
	clock += delta
	word.rotation = sin(clock * 6.0) * 0.012
	word.scale = Vector2.ONE * (1.0 + 0.012 * sin(clock * 5.0))
	var word_shift := word.position - word_origin
	var travel := 0.0
	if inward:
		travel = (1.0 - cos(clock * TAU / 1.15)) * 1.9 * factor
	for i in arrows.size():
		arrows[i].position = rest[i] + word_shift + Vector2(1 - 2 * i, 0) * travel
