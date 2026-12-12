shader_type canvas_item;
render_mode unshaded;

// Projected wall/floor intersection, in viewport UVs at the left and right edges.
uniform vec2 junction_y;

void fragment() {
	float line = mix(junction_y.x, junction_y.y, UV.x);
	float offset = (UV.y - line) / TEXTURE_PIXEL_SIZE.y;
	// Recover fractional coverage even when the mobile budget disables MSAA.
	// Read one intact texel on either side, leaving gameplay and props untouched.
	if (abs(offset) < 1.0) {
		vec2 center = vec2(UV.x, line);
		vec2 step_y = vec2(0.0, TEXTURE_PIXEL_SIZE.y * 1.25);
		vec4 wall = textureLod(TEXTURE, center - step_y, 0.0);
		vec4 floor_color = textureLod(TEXTURE, center + step_y, 0.0);
		COLOR = mix(wall, floor_color, clamp(offset + 0.5, 0.0, 1.0));
	}
}
