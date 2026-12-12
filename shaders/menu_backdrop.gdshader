shader_type canvas_item;
render_mode unshaded;

uniform vec4 lit_color : source_color;
uniform vec4 base_color : source_color;

void fragment() {
	// Soft, off-centre light across the same material on every menu page.
	vec2 offset = (UV - vec2(0.43, 0.26)) * vec2(0.60, 1.0);
	float light = 1.0 - smoothstep(0.0, 0.72, dot(offset, offset));
	// Static sub-pixel dither keeps the long gradient smooth on 8-bit screens.
	float noise = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
	COLOR = vec4(mix(base_color.rgb, lit_color.rgb, light) + (noise - 0.5) / 255.0, 1.0);
}
