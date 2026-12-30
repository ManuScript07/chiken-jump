class_name MenuLettering
extends RefCounted

static func material() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/menu_letter_edge.gdshader")
	ink.set_shader_parameter("outline_color", GameArt.PALETTE.letter_outline)
	return ink

## Cached relief whose colors come from the material, so that a change of
## selection never renders 3D text again.
static func relief_material(on_plate := false, locked := false) -> ShaderMaterial:
	var ink := material()
	var colors := GameArt.PALETTE
	ink.set_shader_parameter("relief", true)
	if on_plate:
		var side := colors.locked_side if locked else colors.accent_side
		for part in ["face", "top_face", "shade"]:
			ink.set_shader_parameter(part, colors.accent_text)
		ink.set_shader_parameter("side_lit", side)
		ink.set_shader_parameter("side_dark", side)
		ink.set_shader_parameter("outline_color", colors.locked_light if locked else colors.accent_light)
		ink.set_shader_parameter("bevel", 0.0)
	else:
		ink.set_shader_parameter("face", colors.text)
		ink.set_shader_parameter("top_face", colors.relief_top)
		ink.set_shader_parameter("shade", colors.relief_bottom)
		ink.set_shader_parameter("side_lit", colors.relief_side)
		ink.set_shader_parameter("side_dark", colors.title_side_dark)
	return ink

static func label(parent: Node, ink: ShaderMaterial, depth: float = SculptedLabel.DEFAULT_DEPTH) -> SculptedLabel:
	var result := SculptedLabel.new()
	result.letter_depth = depth
	result.material = ink
	parent.add_child(result)
	return result

static func place(label: MenuText, value: String, center: Vector2, point_size: float, ink: Color, max_width: float = INF) -> void:
	var width := SculptedLabel.LETTERING_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	label.configure(value, minf(point_size, 48.0 * max_width / maxf(width, 1.0)), ink)
	label.position = center - label.size * 0.5
	label.pivot_offset = label.size * 0.5

## Rows of a list keep an even step, whether or not a word has descenders.
static func place_row(label: MenuText, value: String, center: Vector2, point_size: float, ink: Color, max_width: float = INF) -> void:
	place(label, value, center, point_size, ink, max_width)
	label.position.y = center.y - label.optical_center_y()
