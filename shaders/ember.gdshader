shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 flame : source_color = vec4(1.0, 0.25, 0.016, 1.0);
uniform vec4 center : source_color = vec4(1.0, 0.96, 0.52, 1.0);
uniform float opacity = 1.0;

void vertex() {
	// Face the camera, retaining the appearance and retirement scale.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(size,0.0,0.0,0.0), vec4(0.0,size,0.0,0.0),
		vec4(0.0,0.0,size,0.0), MODELVIEW_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float phase = TIME * 13.0 + MODEL_MATRIX[3].x * 3.0;
	float d = length(p);
	vec2 rays = mat2(vec2(0.92,0.39),vec2(-0.39,0.92)) * p;
	float ray = min(abs(rays.x),abs(rays.y));
	float shine = 1.0 - smoothstep(0.025,0.18,ray);
	float flicker = 0.83 + 0.13*sin(phase);
	float hot = 1.0 - smoothstep(0.12,0.32,d);
	float core = 1.0 - smoothstep(0.19,0.46,d);
	ALBEDO = mix(flame.rgb,center.rgb,hot);
	ALPHA = opacity * max(core, (0.31 + 0.69*shine)*(1.0-smoothstep(0.2,flicker,d)));
}
