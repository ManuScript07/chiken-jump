shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// Clear water in the colors of the paper waves on the wall.
uniform float depth = 1.0; // From the disk to the surface, in installation units.
uniform float swell : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform vec4 back_paper : source_color = vec4(0.18, 0.53, 0.88, 1.0);
uniform vec4 front_paper : source_color = vec4(0.11, 0.37, 0.77, 1.0);
uniform vec4 deep_paper : source_color = vec4(0.07, 0.25, 0.6, 1.0);
uniform vec4 foam : source_color = vec4(0.95, 0.98, 1.0, 1.0);

varying float level;
varying float lid;
varying vec2 place;

void vertex() {
	level = VERTEX.y + 0.5;
	lid = step(0.5, NORMAL.y);
	place = VERTEX.xz;
	float turn = atan(VERTEX.z, VERTEX.x + 0.0001);
	float crest = 0.030 * sin(turn * 9.0 + clock * 2.0) + 0.018 * sin(turn * 5.0 - clock * 1.3);
	VERTEX.y += step(0.5, level) * min(length(place), 1.0) * crest * swell / max(depth, 0.05);
}

void fragment() {
	float below = (1.0 - level) * depth;
	float pixel = max(fwidth(below), 0.0005);
	vec3 side = mix(front_paper.rgb, deep_paper.rgb, clamp(below / 1.4, 0.0, 1.0));
	side = mix(side, foam.rgb, clamp((0.05 - below) / pixel + 0.5, 0.0, 1.0));
	// Slow rings run to the rim of the disk.
	float reach = length(place);
	float edge = max(fwidth(reach), 0.0005);
	float ring = 1.0 - smoothstep(0.02, 0.02 + edge, abs(fract(reach * 1.3 - clock * 0.25) - 0.5) / 1.3);
	vec3 surface = mix(back_paper.rgb, foam.rgb, 0.35 * ring);
	ALBEDO = mix(side, surface, lid);
	ALPHA = mix(0.55, 0.45, lid) * smoothstep(0.0, 0.25, swell);
}
