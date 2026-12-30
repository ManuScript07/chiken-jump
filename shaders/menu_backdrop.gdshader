shader_type canvas_item;
render_mode unshaded;

uniform vec4 wall_color : source_color;
uniform vec4 wall_alt_color : source_color;
uniform vec4 glow_color : source_color;
uniform vec4 floor_color : source_color;
uniform vec4 floor_far_color : source_color;
uniform float horizon = 0.795;
uniform float checker_columns;
uniform float checker_speed;
uniform float height_ratio;
varying vec2 grid_uv;

void vertex() {
	// Shifting by a full cell on both axes repeats the same checker pattern.
	float shift = fract(TIME * checker_speed);
	grid_uv = UV * vec2(1.0, height_ratio) * checker_columns - vec2(shift);
}

void fragment() {
	// Cover one pixel at each moving edge, including during the menu slide.
	vec2 wave = abs(fract(grid_uv * 0.5 + 0.25) - 0.5) - 0.25;
	vec2 stripes = clamp(4.0 * wave / max(fwidth(grid_uv), vec2(0.00001)), -1.0, 1.0);
	vec3 wall = mix(wall_color.rgb, wall_alt_color.rgb, 0.5 - 0.5 * stripes.x * stripes.y);
	// The lamp stands above the list, as it does in the room.
	vec2 offset = (UV - vec2(0.5, 0.30)) * vec2(1.0, 1.25);
	wall = mix(wall, glow_color.rgb, 0.42 * (1.0 - smoothstep(0.0, 0.34, dot(offset, offset))));
	float depth = (UV.y - horizon) / (1.0 - horizon);
	vec3 ground = mix(floor_far_color.rgb, floor_color.rgb, smoothstep(0.0, 0.85, depth));
	float edge = fwidth(UV.y);
	vec3 paint = mix(wall, ground, smoothstep(horizon - edge, horizon + edge, UV.y));
	// Static sub-pixel dither keeps the long gradients smooth on 8-bit screens.
	float noise = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
	COLOR = vec4(paint + (noise - 0.5) / 255.0, 1.0);
}
