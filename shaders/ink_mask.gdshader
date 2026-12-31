shader_type canvas_item;
render_mode unshaded;

// Any single-color drawing in an ink of the interface, with a drop below it.
uniform vec4 ink : source_color;
uniform vec4 side : source_color;
uniform float depth = 0.035;

void fragment() {
	float front = texture(TEXTURE, UV).a;
	float below = max(texture(TEXTURE, UV - vec2(0.0, depth)).a, texture(TEXTURE, UV - vec2(0.0, depth * 0.5)).a);
	float alpha = max(front, below);
	COLOR = vec4(mix(side.rgb, ink.rgb, front), alpha * COLOR.a);
}
