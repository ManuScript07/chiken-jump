class_name SelectionMarker
extends Node2D

var ink := MenuLettering.material()
var arrows: Array[SculptedLabel] = []
var word: SculptedLabel
var clock := 0.0

func _ready() -> void:
	for i in 2:
		arrows.append(MenuLettering.label(self, ink))

func mark(label: SculptedLabel, factor: float, outward: bool = false) -> void:
	if is_instance_valid(word):
		word.rotation = 0.0
		word.scale = Vector2.ONE
	word = label
	clock = 0.0
	var center := label.position + label.size * 0.5
	for i in 2:
		var side := 2 * i - 1
		var arrow := arrows[i]
		arrow.configure("", 22.0 * factor, MenuLettering.SELECTED_INK, side if outward else -side)
		arrow.position = center + Vector2(side * (label.size.x * 0.5 + 15.0 * factor), 0.0) - arrow.size * 0.5

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(word):
		return
	clock += delta
	word.rotation = sin(clock * 6.0) * 0.012
	word.scale = Vector2.ONE * (1.0 + 0.012 * sin(clock * 5.0))
