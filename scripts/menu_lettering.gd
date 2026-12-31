class_name MenuLettering
extends RefCounted

static func material() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/menu_letter_edge.gdshader")
	ink.set_shader_parameter("outline_color", GameArt.PALETTE.letter_outline)
	return ink

enum Role { ROW, SELECTED, LOCKED, CAPTION }

## Cached relief whose colors come from the material, so that a change of
## selection never renders 3D text again.
static func relief_material(role := Role.ROW) -> ShaderMaterial:
	var ink := material()
	var colors := GameArt.PALETTE
	var paints: Array[Color] = [colors.text, colors.relief_top, colors.relief_bottom, colors.relief_side, colors.title_side_dark]
	match role:
		Role.SELECTED:
			paints = [colors.accent, colors.accent_light, colors.accent, colors.accent_side, colors.accent_deep]
		Role.LOCKED:
			paints = [colors.locked, colors.locked_light, colors.locked, colors.locked_side, colors.letter_side_dark]
		Role.CAPTION:
			paints = [colors.caption, colors.caption.lightened(0.4), colors.caption, colors.locked_side, colors.letter_side_dark]
	ink.set_shader_parameter("relief", true)
	for i in paints.size():
		ink.set_shader_parameter(["face", "top_face", "shade", "side_lit", "side_dark"][i], paints[i])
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

## A number beside a star or a coin. The middle of its digits is on the center.
static func place_number(label: MenuText, value: String, center: Vector2, point_size: float, ink: Color, max_width: float = INF) -> void:
	place(label, value, center, point_size, ink, max_width)
	label.position.y = center.y - label.digit_center_y()
