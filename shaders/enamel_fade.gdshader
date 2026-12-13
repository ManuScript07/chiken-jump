shader_type spatial;
render_mode unshaded;
#include "res://shaders/enamel.gdshaderinc"
uniform float opacity = 1.0;
void fragment() {
	ALBEDO = coat(normalize(NORMAL), VIEW);
	ALPHA = opacity;
}
