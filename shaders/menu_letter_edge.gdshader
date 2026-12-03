shader_type canvas_item;
render_mode unshaded;

uniform vec4 outline_color : source_color;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 glyph = texture(TEXTURE, UV);
	vec2 step_uv = fwidth(UV) * 0.95;
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 offset = vec2(cos(float(i) * 1.5707963), sin(float(i) * 1.5707963));
		edge = max(edge, texture(TEXTURE, UV + step_uv * offset).a);
	}
	float alpha = glyph.a + (1.0 - glyph.a) * edge;
	COLOR = vec4(mix(outline_color.rgb, glyph.rgb, glyph.a / max(alpha, 0.001)), alpha) * tint;
}
