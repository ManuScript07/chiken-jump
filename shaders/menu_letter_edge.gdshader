shader_type canvas_item;
render_mode unshaded;

uniform vec4 outline_color : source_color;
uniform bool relief = false;
uniform float bevel = 1.0;
uniform vec4 face : source_color;
uniform vec4 top_face : source_color;
uniform vec4 shade : source_color;
uniform vec4 side_lit : source_color;
uniform vec4 side_dark : source_color;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 glyph = texture(TEXTURE, UV);
	vec2 step_uv = fwidth(UV) * (relief ? 1.12 : 0.95);
	vec4 up = texture(TEXTURE, UV - vec2(0.0, step_uv.y));
	vec4 down = texture(TEXTURE, UV + vec2(0.0, step_uv.y));
	vec4 left = texture(TEXTURE, UV - vec2(step_uv.x, 0.0));
	vec4 right = texture(TEXTURE, UV + vec2(step_uv.x, 0.0));
	float edge = max(max(up.a, down.a), max(left.a, right.a));
	if (relief) {
		// The same four taps supply both the outline and a one-pixel bevel.
		float highlight = 1.0 - mix(up.r * up.a, left.r * left.a, 0.3);
		float shadow = 1.0 - mix(down.r * down.a, right.r * right.a, 0.25);
		vec3 front = mix(shade.rgb, face.rgb, smoothstep(0.0, 0.58, glyph.g));
		front = mix(front, top_face.rgb, smoothstep(0.5, 1.0, glyph.g));
		front = mix(front, side_lit.rgb, shadow * 0.55 * bevel);
		front = mix(front, vec3(1.0), highlight * 0.75 * bevel);
		vec3 side = mix(side_dark.rgb, side_lit.rgb, glyph.b);
		glyph.rgb = mix(side, front, glyph.r);
	}
	float alpha = glyph.a + (1.0 - glyph.a) * edge;
	COLOR = vec4(mix(outline_color.rgb, glyph.rgb, glyph.a / max(alpha, 0.001)), alpha) * tint;
}
