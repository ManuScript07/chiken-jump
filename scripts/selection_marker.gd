class_name SelectionMarker
extends Node2D

var ink := MenuLettering.material()
var arrows: Array[SculptedLabel] = []
var word: SculptedLabel
var clock := 0.0
var factor := 1.0
var rest: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var spring_tween: Tween

func _ready() -> void:
	for i in 2:
		arrows.append(MenuLettering.label(self, ink))

func mark(label: SculptedLabel, scale_factor: float, outward: bool = false) -> void:
	if is_instance_valid(word):
		word.rotation = 0.0
		word.scale = Vector2.ONE
	factor = scale_factor
	if spring_tween:
		spring_tween.kill()
	word = label
	clock = 0.0
	var center := label.position + Vector2(label.size.x * 0.5, label.optical_center_y())
	for i in 2:
		var side := 2 * i - 1
		var arrow := arrows[i]
		arrow.configure("", 22.0 * factor, MenuLettering.SELECTED_INK, side if outward else -side)
		rest[i] = center + Vector2(side * (label.size.x * 0.5 + 15.0 * factor), 0.0) - arrow.size * 0.5
		arrow.position = rest[i]

func spring() -> void:
	if spring_tween:
		spring_tween.kill()
	spring_tween = create_tween().set_parallel()
	for i in arrows.size():
		var arrow := arrows[i]
		var inward := Vector2(1 - 2 * i, 0) * 5.0 * factor
		arrow.position = rest[i] + inward
		spring_tween.tween_property(arrow, "position", rest[i], 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(word):
		return
	clock += delta
	word.rotation = sin(clock * 6.0) * 0.012
	word.scale = Vector2.ONE * (1.0 + 0.012 * sin(clock * 5.0))
