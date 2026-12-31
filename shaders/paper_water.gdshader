shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Two sheets of waves cut out of paper. Each pixel reads the wave itself, so
// the crests glide at any speed and reach both edges of the wall.
uniform float surface = 0.0; // The front sheet above the floor, in world units.
uniform float swell : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform vec4 back_paper : source_color = vec4(0.18, 0.53, 0.88, 1.0);
uniform vec4 front_paper : source_color = vec4(0.11, 0.37, 0.77, 1.0);
uniform vec4 deep_paper : source_color = vec4(0.07, 0.25, 0.6, 1.0);
uniform vec4 foam : source_color = vec4(0.95, 0.98, 1.0, 1.0);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
}

// The distance below a cut edge. Round crests with sharp hollows.
float below(float line, float span, float height, float speed, float phase) {
	float turn = (place.x + clock * speed) * PI / span + phase;
	float crest = height * swell * (2.0 * abs(sin(turn)) - 1.0);
	float slope = 2.0 * height * swell * cos(turn) * PI / span;
	return (line + crest - place.y) / sqrt(1.0 + slope * slope);
}

void fragment() {
	float pixel = max(fwidth(place.y), 0.0005);
	float back = below(surface + 0.085 * swell, 1.16, 0.10, 0.40, 0.0);
	float front = below(surface, 1.44, 0.08, -0.53, 2.1);
	float back_cover = clamp(back / pixel + 0.5, 0.0, 1.0);
	float front_cover = clamp(front / pixel + 0.5, 0.0, 1.0);
	// The front sheet casts a soft shadow on the one behind it.
	vec3 behind = back_paper.rgb * (1.0 - 0.30 * exp(min(front, 0.0) / 0.07));
	behind = mix(behind, foam.rgb, 0.75 * clamp((0.028 - back) / pixel + 0.5, 0.0, 1.0));
	vec3 ahead = mix(front_paper.rgb, deep_paper.rgb, clamp(front / 1.4, 0.0, 1.0));
	// Two thin cuts follow the crest below the foam.
	float cut = 1.0 - smoothstep(0.010, 0.010 + pixel, abs(front - 0.17));
	cut = max(cut, 0.6 * (1.0 - smoothstep(0.008, 0.008 + pixel, abs(front - 0.31))));
	ahead = mix(ahead, back_paper.rgb, 0.55 * cut);
	ahead = mix(ahead, foam.rgb, clamp((0.05 - front) / pixel + 0.5, 0.0, 1.0));
	ALBEDO = mix(behind, ahead, front_cover);
	ALPHA = max(back_cover, front_cover) * 0.93 * smoothstep(0.0, 0.25, swell);
}
