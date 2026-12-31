shader_type canvas_item;
render_mode unshaded;

// A round bar in one layer, so a fade never shows the parts below each other.
uniform vec4 rim : source_color;
uniform vec4 slot : source_color;
uniform vec4 fill : source_color;
uniform vec2 extent = vec2(100.0, 10.0);
uniform float border = 2.0;
uniform float part : hint_range(0.0, 1.0) = 0.5;

float cover(vec2 point, float left, float right, float radius) {
	vec2 away = vec2(point.x - clamp(point.x, left + radius, right - radius), point.y);
	float outside = length(away) - radius;
	return clamp(0.5 - outside / max(fwidth(point.y), 0.001), 0.0, 1.0);
}

void fragment() {
	vec2 point = vec2(UV.x * extent.x, (UV.y - 0.5) * extent.y);
	float radius = extent.y * 0.5;
	float inner = radius - border;
	float end = border + max(2.0 * inner, (extent.x - 2.0 * border) * part);
	vec3 paint = mix(fill.rgb, vec3(1.0), 0.4 * smoothstep(-0.1, -0.5, point.y / inner));
	paint = mix(paint, fill.rgb * 0.8, smoothstep(0.2, 0.7, point.y / inner));
	float filled = cover(point, border, end, inner) * step(0.0001, part);
	vec3 inside = mix(slot.rgb, paint, filled);
	vec3 color = mix(rim.rgb, inside, cover(point, border, extent.x - border, inner));
	COLOR = vec4(color, cover(point, 0.0, extent.x, radius) * COLOR.a);
}
