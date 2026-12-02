shader_type spatial;
render_mode unshaded;

uniform vec4 face_color : source_color = vec4(1.0);
uniform vec2 vertical_range = vec2(-0.25, 0.25);
varying float local_height;
varying vec3 local_normal;

void vertex() {
	local_height = VERTEX.y;
	local_normal = NORMAL;
}

void fragment() {
	float height = smoothstep(vertical_range.x, vertical_range.y, local_height);
	vec3 face = mix(face_color.rgb * 0.93, mix(face_color.rgb, vec3(1.0, 0.92, 0.77), 0.17), height);
	float side_light = max(dot(normalize(local_normal), vec3(-0.6, 0.8, 0.0)), 0.0);
	vec3 side = face_color.rgb * mix(vec3(0.56, 0.43, 0.48), vec3(0.74, 0.59, 0.55), side_light);
	// Warm reflected light keeps the extruded edge visible over the navy silhouettes.
	side = mix(side, vec3(0.96, 0.72, 0.64), 0.24);
	ALBEDO = mix(side, face, smoothstep(0.5, 0.85, local_normal.z));
}
