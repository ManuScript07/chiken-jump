shader_type spatial;
render_mode unshaded;

uniform bool title_finish = false;
uniform vec4 face_color : source_color;
uniform vec4 face_highlight : source_color;
uniform vec4 side_dark : source_color;
uniform vec4 side_light : source_color;
uniform vec2 vertical_range = vec2(-0.25, 0.25);
varying float local_height;
varying vec3 local_normal;

void vertex() {
	local_height = VERTEX.y;
	local_normal = NORMAL;
}

void fragment() {
	float height = smoothstep(vertical_range.x, vertical_range.y, local_height);
	vec3 face = mix(face_color.rgb * 0.93, mix(face_color.rgb, face_highlight.rgb, 0.17), height);
	if (title_finish) {
		face = mix(face_color.rgb, vec3(1.0, 0.54, 0.15), smoothstep(0.15, 0.98, height));
		face += vec3(0.14, 0.12, 0.1) * smoothstep(0.89, 0.94, height);
	}
	float facing_light = max(dot(normalize(local_normal), vec3(-0.6, 0.8, 0.0)), 0.0);
	vec3 side = face_color.rgb * mix(side_dark.rgb, side_light.rgb, facing_light);
	ALBEDO = mix(side, face, smoothstep(0.5, 0.85, local_normal.z));
}
