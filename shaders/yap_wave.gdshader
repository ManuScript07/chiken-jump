shader_type canvas_item;
render_mode unshaded;
uniform float phase = 0.0;
uniform float strength = 0.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	float wave = sin(phase - TAU * UV.x) * strength;
	vec2 source = vec2(UV.x, (UV.y - 0.5 + wave * 0.039) / (1.0 + wave * 0.075) + 0.5);
	COLOR = tint * texture(TEXTURE, source);
}
