shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The collision prism also casts the shadow. Roll only its shading normals
// near edges, so a change of finish cannot change a jump or a footprint.
uniform vec4 paint : source_color;
uniform vec3 half_size = vec3(0.5);
uniform int profile_kind = 0;
uniform bool matte = false;
uniform float edge_radius : hint_range(0.0, 0.1) = 0.044;
varying vec3 local_point;
varying vec3 face;

void vertex() {
	local_point = VERTEX;
	// PrimitiveGeometry keeps inside winding for its two-sided casters.
	face = -NORMAL;
}

// A half-plane is specified by its inward distance and outward normal.
// Exclude the current face when accumulating the adjacent faces.
vec3 roll(vec3 axis, float distance, vec3 base, float width) {
	return axis * (1.0 - smoothstep(0.0, width, distance)) * (1.0 - abs(dot(axis, base)));
}

void fragment() {
	vec3 p = local_point;
	vec3 side = sign(p);
	vec3 d = half_size - abs(p);
	vec3 base = normalize(face);
	float width = min(edge_radius, 0.44 * min(min(half_size.x,half_size.y),half_size.z));
	vec3 bend = roll(vec3(0.0, 0.0, side.z), d.z, base, width);
	if (profile_kind == 1 || profile_kind == 2) {
		float r = length(p.xy);
		bend += roll(vec3(p.xy / max(r, 0.001),0.0), half_size.x - r, base, width);
		if (profile_kind == 2) {
			bend += roll(vec3(0.0,-1.0,0.0), p.y, base, width);
		}
	} else {
		bend += roll(vec3(0.0,side.y,0.0), d.y, base, width);
		if (profile_kind == 4) {
			vec2 slope = normalize(vec2(1.0, half_size.x / (2.0 * half_size.y)));
			bend += roll(vec3(side.xy * slope,0.0), half_size.x * slope.x - dot(abs(p.xy),slope), base, width);
		} else {
			bend += roll(vec3(side.x,0.0,0.0), d.x, base, width);
			if (profile_kind == 3 && p.y > -half_size.y + width) {
				vec2 slope = normalize(vec2(-0.71 * half_size.y, half_size.x));
				bend -= roll(vec3(0.0,side.y,0.0), d.y, base, width);
				bend += roll(vec3(slope,0.0), 0.29 * half_size.y * slope.y - dot(p.xy,slope), base, width);
			}
		}
	}
	vec3 n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * (base + 0.85 * bend));
	NORMAL = n;
	float h = clamp(0.5 + 0.5 * p.y / half_size.y,0.0,1.0);
	float edge = min(1.0,length(bend));
	float facing = max(dot(n,VIEW),0.0);
	float glaze = max(0.0, dot(n, normalize(vec3(-0.38,0.68,0.62))));
	float highlight = pow(glaze,16.0) * (matte ? 0.085 : 0.19);
	float bounce = 0.045 * (1.0 - facing) + edge * (0.08 + 0.09 * max(0.0,n.y));
	vec3 tint = mix(paint.rgb, sqrt(paint.rgb), 0.32) * mix(vec3(0.88,0.76,0.92),vec3(1.0),h);
	ALBEDO = tint;
	EMISSION = tint * (0.22 + 0.15*h) + vec3(1.0,0.93,0.87) * (highlight + bounce);
}

void light() {
	float diffuse = max(dot(NORMAL,LIGHT),0.0);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (diffuse * 0.84 + 0.055) / PI;
}
