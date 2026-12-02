class_name MenuLettering
extends RefCounted

const TITLE_INK := Color("dc3c65")
const SCORE_INK := Color("3b6197")
const SELECTED_INK := Color("f4ae46")
const BRIGHT_SELECTED_INK := Color("ff972b")
const CAPTION_INK := Color("ffead0")

static func material() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/menu_letter_edge.gdshader")
	return ink

static func label(parent: Node, ink: ShaderMaterial, depth: float = 0.22) -> SculptedLabel:
	var result := SculptedLabel.new()
	result.letter_depth = depth
	result.material = ink
	parent.add_child(result)
	return result

static func place(label: SculptedLabel, value: String, center: Vector2, point_size: float, ink: Color, max_width: float = INF) -> void:
	var width := SculptedLabel.LETTERING_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	label.configure(value, minf(point_size, 48.0 * max_width / maxf(width, 1.0)), ink)
	label.position = center - label.size * 0.5
	label.pivot_offset = label.size * 0.5
