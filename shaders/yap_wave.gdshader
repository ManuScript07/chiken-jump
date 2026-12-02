shader_type canvas_item;
render_mode unshaded;
uniform float phase = 0.0;
uniform float strength = 0.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	// The black mark spans the central 63% of the boot image.
	float logo_x = (UV.x - 0.185) / 0.63;
	float wave = sin(phase - TAU * logo_x) * strength;
	vec2 source = vec2(UV.x, (UV.y - 0.5 + wave * 0.0065) / (1.0 + wave * 0.075) + 0.5);
	// In the original pink/black image the red channel is the inverse mark coverage.
	float ink = 1.0 - texture(TEXTURE, source).r;
	COLOR = vec4(0.0, 0.0, 0.0, ink * tint.a);
}
