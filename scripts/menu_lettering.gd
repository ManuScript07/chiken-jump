class_name MenuLettering
extends RefCounted

static func material() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/menu_letter_edge.gdshader")
	ink.set_shader_parameter("outline_color", GameArt.PALETTE.letter_outline)
	return ink

static func home_material(selected: bool) -> ShaderMaterial:
	var ink := material()
	var colors := GameArt.PALETTE
	ink.set_shader_parameter("relief", true)
	ink.set_shader_parameter("face", colors.home_selection if selected else colors.title)
	ink.set_shader_parameter("top_face", colors.home_selection_top if selected else colors.home_top)
	ink.set_shader_parameter("shade", colors.home_selection_bottom if selected else colors.home_bottom)
	ink.set_shader_parameter("side_lit", colors.home_selection_side_light if selected else colors.home_side_light)
	ink.set_shader_parameter("side_dark", colors.home_selection_side_dark if selected else colors.title_side_dark)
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
