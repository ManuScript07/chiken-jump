shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Pieces of one scenery overlap. Darken every pixel of the wall only once.
stencil_mode read, write, compare_not_equal, 1;

// Scenery is left out of the shadow map. Its outline is thrown on the wall from
// the same lamp, so it follows the toy, but stays paler than a real support.
uniform vec3 lamp;
uniform float wall_depth;
uniform vec3 tint : source_color = vec3(0.70, 0.70, 0.84);

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 on_wall = mix(lamp, world, (wall_depth - lamp.z) / (world.z - lamp.z));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(on_wall, 1.0));
}

void fragment() {
	ALBEDO = tint;
}
