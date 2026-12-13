shader_type spatial;
render_mode unshaded;
#include "res://shaders/enamel.gdshaderinc"
void fragment() {
	ALBEDO = coat(normalize(NORMAL), VIEW);
}
