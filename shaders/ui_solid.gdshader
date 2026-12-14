shader_type spatial;
render_mode unshaded;

uniform vec4 face_color : source_color;
uniform float relief_depth = 0.0;
uniform vec4 face_highlight : source_color;
uniform vec4 side_dark : source_color;
uniform vec4 side_light : source_color;
uniform vec2 vertical_range = vec2(-0.25, 0.25);
varying vec2 local_yz;
varying vec3 local_normal;

void vertex() {
	local_yz = VERTEX.yz;
	local_normal = NORMAL;
}

void fragment() {
	float height = smoothstep(vertical_range.x, vertical_range.y, local_yz.x);
	if (relief_depth > 0.0) {
		// Cache face coverage, height and side illumination for the home menu.
		float rim = local_yz.y / relief_depth + 0.5;
		float light = dot(local_normal.xy, vec2(-0.74, 0.67)) * 0.5 + 0.5;
		ALBEDO = vec3(step(0.7, local_normal.z), height, mix(light, rim, 0.55));
	} else {
		vec3 face = mix(face_color.rgb * 0.93, mix(face_color.rgb, face_highlight.rgb, 0.17), height);
		float facing_light = max(dot(normalize(local_normal), vec3(-0.6, 0.8, 0.0)), 0.0);
		vec3 side = face_color.rgb * mix(side_dark.rgb, side_light.rgb, facing_light);
		ALBEDO = mix(side, face, smoothstep(0.5, 0.85, local_normal.z));
	}
}
