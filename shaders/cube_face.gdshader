shader_type canvas_item;
render_mode unshaded;

// The face quad supplies local pixel coordinates as UVs. Lines and trail
// rectangles keep the regular CanvasItem UVs and vertex colors.
varying flat float face_quad;

void vertex() {
	face_quad = float(abs(UV.x) > 1.0);
}

float coverage(vec2 point, vec2 extent, vec2 pixel) {
	vec2 inside = clamp((extent - abs(point)) / pixel + 0.5, 0.0, 1.0);
	return inside.x * inside.y;
}

void fragment() {
	if (face_quad > 0.5) {
		// One pixel of coverage at each edge, independent of spin and squash.
		vec2 pixel = max(fwidth(UV), vec2(0.001));
		vec3 paint = COLOR.rgb;
		float bevel = abs(UV.y) - abs(UV.x);
		float top = step(UV.y, 0.0);
		vec3 vertical = mix(paint * 0.61, mix(paint, vec3(1.0), 0.62), top);
		vec3 horizontal = paint * mix(1.0, 0.81, step(0.0, UV.x));
		vec3 rim = mix(horizontal, vertical, smoothstep(-pixel.x, pixel.x, bevel));
		vec3 inner = mix(rim, paint, coverage(UV, vec2(9.5), pixel));
		inner = mix(inner, paint * 0.54, coverage(UV - vec2(5.0, -4.0), vec2(4.0), pixel));
		inner = mix(inner, paint * 0.83, coverage(UV - vec2(5.0, -4.5), vec2(3.0, 2.5), pixel));
		COLOR.rgb = mix(paint * 0.37, inner, coverage(UV, vec2(13.0), pixel));
		COLOR.a *= coverage(UV, vec2(15.0), pixel);
	}
}
