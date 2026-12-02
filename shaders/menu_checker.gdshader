shader_type canvas_item;
render_mode unshaded;
uniform vec4 light_tile : source_color;
uniform vec4 dark_tile : source_color;
uniform float tiles_across = 18.0;
void fragment() {
	float tile_height = tiles_across * fwidth(UV.x) / max(fwidth(UV.y), 0.00001);
	vec2 cell = floor(UV * vec2(tiles_across, tile_height));
	COLOR = mix(light_tile, dark_tile, mod(cell.x + cell.y, 2.0));
}
