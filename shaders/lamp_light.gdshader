shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The ray of a lamp and its spot are one light: the hull of two circles with a
// single soft edge. It adds to the wall, so that it also glows over a shadow.
uniform vec4 tint : source_color;
uniform vec2 extent;
uniform vec2 lamp;
uniform vec2 spot;
uniform float lamp_radius;
uniform float spot_radius;
// A short flash for each second that counts.
uniform float flash;

// The distance to the hull, negative inside.
float hull(vec2 point, float reach, float along, float across) {
	float growth = spot_radius - lamp_radius;
	float around_spot = length(point - spot) - spot_radius;
	if (reach <= growth) {
		return around_spot;
	}
	float slope = growth / reach;
	float lean = sqrt(1.0 - slope * slope);
	float place = across * slope + along * lean;
	if (place > lean * reach) {
		return around_spot;
	}
	return (place < 0.0 ? length(point - lamp) : across * lean - along * slope) - lamp_radius;
}

void fragment() {
	vec2 point = UV * extent;
	vec2 way = spot - lamp;
	float reach = length(way);
	way = reach > 0.001 ? way / reach : vec2(0.0, 1.0);
	float along = dot(point - lamp, way);
	float across = abs(dot(point - lamp, vec2(-way.y, way.x)));
	float away = length(point - spot) / spot_radius;
	// The ray fades on its way and flows into the glow of the spot.
	float travelled = clamp(along / max(reach - spot_radius, 1.0), 0.0, 1.0);
	float ray = mix(0.86, 0.40, sqrt(travelled));
	float disc = mix(0.92, 0.50, smoothstep(0.0, 1.0, away)) + 0.14 * flash;
	float light = mix(disc, ray, smoothstep(0.55, 1.45, away));
	float soft = mix(4.0, 13.0, travelled);
	light *= 1.0 - smoothstep(-soft, soft, hull(point, reach, along, across));
	float core = 1.0 - smoothstep(0.0, lamp_radius * 4.2, length(point - lamp));
	light = max(light, reach > 0.001 ? core * 0.98 : 0.0);
	COLOR = vec4(tint.rgb * light * 0.9, light * 0.74) * COLOR.a;
}
