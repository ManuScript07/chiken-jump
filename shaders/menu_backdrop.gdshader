shader_type canvas_item;
render_mode unshaded;

uniform vec4 lit_color : source_color;
uniform vec4 base_color : source_color;
uniform bool home;
uniform vec4 home_base_color : source_color;
uniform vec4 home_alt_color : source_color;
uniform float checker_columns;
uniform float checker_speed;
uniform float height_ratio;
varying vec2 grid_uv;

void vertex() {
	// Shifting by a full cell on both axes repeats the same checker pattern.
	float shift = fract(TIME * checker_speed);
	grid_uv = UV * vec2(1.0, height_ratio) * checker_columns - vec2(shift);
}

vec3 home_color() {
	// Cover one pixel at each moving edge, including during the menu slide.
	vec2 wave = abs(fract(grid_uv * 0.5 + 0.25) - 0.5) - 0.25;
	vec2 stripes = clamp(4.0 * wave / max(fwidth(grid_uv), vec2(0.00001)), -1.0, 1.0);
	return mix(home_base_color.rgb, home_alt_color.rgb, 0.5 - 0.5 * stripes.x * stripes.y);
}

vec3 page_color(vec2 uv, vec2 pixel) {
	vec2 offset = (uv - vec2(0.43, 0.26)) * vec2(0.60, 1.0);
	float light = 1.0 - smoothstep(0.0, 0.72, dot(offset, offset));
	// Static sub-pixel dither keeps the long gradient smooth on 8-bit screens.
	float noise = fract(52.982 * fract(dot(pixel, vec2(0.06711, 0.00584))));
	return mix(base_color.rgb, lit_color.rgb, light) + (noise - 0.5) / 255.0;
}

void fragment() {
	COLOR = vec4(home ? home_color() : page_color(UV, FRAGCOORD.xy), 1.0);
}
