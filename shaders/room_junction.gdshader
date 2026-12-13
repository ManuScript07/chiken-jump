shader_type canvas_item;
render_mode unshaded;

// Projected wall/floor intersection, in viewport UVs at the left and right edges.
uniform vec2 junction_y;
uniform bool smooth_shadows = true;

void fragment() {
	float line = mix(junction_y.x, junction_y.y, UV.x);
	float offset = (UV.y - line) / TEXTURE_PIXEL_SIZE.y;
	float variation = fwidth(COLOR.g);
	// Follow strong edges in the wall region during the existing presentation
	// pass. Keep texture reads here for compatibility with the headless renderer.
	if (smooth_shadows && offset < -1.0 && variation > 0.035 && abs(COLOR.r-COLOR.b) < 0.29) {
		vec2 x = vec2(TEXTURE_PIXEL_SIZE.x,0.0);
		vec2 y = vec2(0.0,TEXTURE_PIXEL_SIZE.y);
		vec3 left = textureLod(TEXTURE,UV-x,0.0).rgb;
		vec3 right = textureLod(TEXTURE,UV+x,0.0).rgb;
		vec3 up = textureLod(TEXTURE,UV-y,0.0).rgb;
		vec3 down = textureLod(TEXTURE,UV+y,0.0).rgb;
		vec2 gradient = vec2(right.g-left.g,down.g-up.g);
		float magnitude = length(gradient);
		float strength = smoothstep(0.18, 0.48, magnitude);
		vec2 tangent = vec2(-gradient.y,gradient.x) / max(magnitude,0.01);
		vec2 step_uv = tangent * TEXTURE_PIXEL_SIZE * 1.45;
		vec3 a = textureLod(TEXTURE,UV-step_uv,0.0).rgb;
		vec3 b = textureLod(TEXTURE,UV+step_uv,0.0).rgb;
		// Protect corners, the tips of stars and isolated highlights.
		vec3 avg = 0.5 * (a+b);
		float coherent = 1.0 - smoothstep(0.15,0.48,max(abs(a.g-b.g),abs(avg.g-COLOR.g)));
		vec3 smooth_color = mix(COLOR.rgb,avg,0.7 * strength * coherent);
		// Recover local contrast lost to resampling, bounded by existing colours.
		vec3 lo = min(min(left,right), min(up,down));
		vec3 hi = max(max(left,right), max(up,down));
		vec3 detail = smooth_color - (left+right+up+down)*0.25;
		COLOR.rgb = clamp(smooth_color+0.64*strength*detail, min(smooth_color,lo), max(smooth_color,hi));
	}
	// Recover fractional coverage even when the mobile budget disables MSAA.
	// Read one intact texel on either side, leaving gameplay and props untouched.
	if (abs(offset) < 1.0) {
		vec2 center = vec2(UV.x, line);
		vec2 step_y = vec2(0.0, TEXTURE_PIXEL_SIZE.y * 1.25);
		vec4 wall = textureLod(TEXTURE, center - step_y, 0.0);
		vec4 floor_color = textureLod(TEXTURE, center + step_y, 0.0);
		COLOR = mix(wall, floor_color, clamp(offset + 0.5, 0.0, 1.0));
	}
}
