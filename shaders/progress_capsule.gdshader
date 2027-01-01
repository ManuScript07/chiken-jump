shader_type canvas_item;
render_mode unshaded;

// A raised frame around a slot with enamel. One layer, so that a fade never
// shows the parts below each other.
uniform vec4 outline : source_color;
uniform vec4 frame : source_color;
uniform vec4 side : source_color;
uniform vec4 slot : source_color;
uniform vec4 fill : source_color;
// The face of the frame. The side below it adds the depth.
uniform vec2 extent = vec2(100.0, 20.0);
uniform float depth = 3.0;
uniform float border = 2.0;
uniform float rim = 2.0;
uniform float part : hint_range(0.0, 1.0) = 0.5;
uniform float gloss : hint_range(0.0, 1.0) = 0.3;
// A glint that passes once. It is outside the bar at 0 and at 1.
uniform float glint : hint_range(0.0, 1.0) = 0.0;

float capsule(vec2 point, float inset) {
	float radius = extent.y * 0.5 - inset;
	float near = clamp(point.x, extent.y * 0.5, extent.x - extent.y * 0.5);
	return length(vec2(point.x - near, point.y)) - radius;
}

void fragment() {
	vec2 point = vec2(UV.x * extent.x, UV.y * (extent.y + depth) - extent.y * 0.5);
	float pixel = max(fwidth(point.y), 0.001);
	vec2 swept = vec2(point.x, point.y - clamp(point.y, 0.0, depth));
	float inset = border + rim;
	float inner = extent.y * 0.5 - inset;
	float end = inset + max(2.0 * inner, (extent.x - 2.0 * inset) * part);
	float enamel = length(vec2(point.x - clamp(point.x, inset + inner, end - inner), point.y)) - inner;
	float height = point.y / inner;
	vec3 paint = mix(fill.rgb, fill.rgb * 0.76, smoothstep(0.35, 0.95, height));
	paint = mix(paint, vec3(1.0), gloss * (1.0 - smoothstep(-0.68, -0.60, height)) * (1.0 - smoothstep(-3.0, -1.0, enamel / pixel)));
	float beam = (point.x + point.y * 0.5) / extent.x - mix(-0.25, 1.25, glint);
	paint = mix(paint, vec3(1.0), 0.55 * (1.0 - smoothstep(0.05, 0.12, abs(beam))));
	vec3 inside = mix(slot.rgb, paint, clamp(0.5 - enamel / pixel, 0.0, 1.0) * step(0.0001, part));
	vec3 color = mix(outline.rgb, side.rgb, clamp(0.5 - capsule(swept, border) / pixel, 0.0, 1.0));
	color = mix(color, frame.rgb, clamp(0.5 - capsule(point, border) / pixel, 0.0, 1.0));
	color = mix(color, inside, clamp(0.5 - capsule(point, inset) / pixel, 0.0, 1.0));
	COLOR = vec4(color, clamp(0.5 - capsule(swept, 0.0) / pixel, 0.0, 1.0) * COLOR.a);
}
