shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The collision prism also casts the shadow. Roll only its shading normals
// near edges, so a change of finish cannot change a jump or a footprint.
uniform vec4 paint : source_color;
uniform vec3 half_size = vec3(0.5);
uniform int profile_kind = 0;
uniform bool matte = false;
// A mode can lay one pale coat over all its toys. Alpha is the strength.
uniform vec4 veil : source_color = vec4(0.0);
// A prism lists its edges: the outward normal and the distance from the origin.
uniform vec3 edges[8];
uniform int edge_count = 0;
uniform float middle = 0.0;
// The slats of a conveyor run along X on the top and back below.
uniform bool belt = false;
uniform float belt_shift = 0.0;
// Shared finish for the whole installation. Individual pieces supply the pigment.
uniform vec4 shade_tint : source_color = vec4(0.85, 0.80, 0.95, 1.0);
uniform vec4 edge_tint : source_color = vec4(1.0, 0.95, 0.84, 1.0);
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

// For a box, each local coordinate measures distance to a pair of faces.
// Spread subpixel bevels over one pixel and conserve their integrated weight.
vec3 box_bevel(vec3 p, vec3 base, vec3 distance_to_edge, float width) {
	vec3 span = max(vec3(width), fwidth(p));
	vec3 weight = 1.0 - smoothstep(vec3(0.0), span, distance_to_edge);
	return sign(p) * (1.0 - abs(base)) * weight * (width / span);
}

vec3 profile_bevel(vec3 p, vec3 base, float width) {
	vec3 d = half_size - abs(p);
	if (profile_kind == 0) {
		return box_bevel(p, base, d, width);
	}

	vec3 side = sign(p);
	vec3 bend = roll(vec3(0.0, 0.0, side.z), d.z, base, width);
	if (profile_kind == 5) {
		for (int i = 0; i < edge_count; i++) {
			bend += roll(vec3(edges[i].xy, 0.0), edges[i].z - dot(p.xy, edges[i].xy), base, width);
		}
	} else if (profile_kind == 1 || profile_kind == 2) {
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
	return bend;
}

void fragment() {
	vec3 p = local_point;
	vec3 base = normalize(face);
	float width = min(edge_radius, 0.44 * min(min(half_size.x, half_size.y), half_size.z));
	vec3 bend = vec3(0.0);
	if (width > 0.0) {
		bend = profile_bevel(p, base, width);
	}
	// Keep the cooler side of the paint facing the room as the model turns.
	vec3 world_normal = normalize(MODEL_NORMAL_MATRIX * (base + 0.85 * bend));
	vec3 n = mat3(VIEW_MATRIX) * world_normal;
	NORMAL = n;
	float up = max(world_normal.y, 0.0);
	float shade = max(-world_normal.x, 0.0);
	float height = clamp(0.5 + 0.5 * (p.y - middle) / half_size.y, 0.0, 1.0);
	vec3 pigment = mix(paint.rgb, sqrt(paint.rgb), 0.46);
	if (belt) {
		float way = p.x - belt_shift * (p.y > 0.0 ? 1.0 : -1.0);
		float slat = abs(fract(way / 0.36) - 0.5) * 0.36;
		pigment *= mix(0.52, 1.0, smoothstep(0.022, 0.022 + fwidth(p.x) + 0.004, slat));
	}
	pigment = mix(pigment, veil.rgb, veil.a);
	vec3 tint = pigment * mix(shade_tint.rgb, vec3(1.0), height);
	ALBEDO = tint * (vec3(1.0) - shade * vec3(0.125, 0.10, 0.035));

	// A single fill for the room, independent of how many lights reach a face.
	vec3 fill = tint * (vec3(0.20, 0.22, 0.25) + 0.055 * up);
	fill += vec3(0.06, 0.075, 0.105) * height * (1.0 - up);

	// Restrict warm highlights to the rounded lip and a small reflected spot.
	float edge = min(1.0, length(bend));
	float bevel = edge * (0.095 + 0.10 * up);
	float gloss = max(0.0, dot(n, normalize(vec3(-0.38, 0.68, 0.62))));
	float highlight = (matte ? 0.035 : 0.145) * pow(gloss, 18.0);
	float rim = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	EMISSION = fill + edge_tint.rgb * (highlight + bevel) + vec3(0.025, 0.04, 0.065) * rim * rim;
	EMISSION += veil.rgb * veil.a * 0.30 * rim;
}

void light() {
	float diffuse = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (0.82 * diffuse) / PI;
}
