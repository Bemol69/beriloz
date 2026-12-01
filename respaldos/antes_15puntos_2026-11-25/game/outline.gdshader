shader_type spatial;
// Contorno de los objetos con los que se puede interactuar (casco invertido).
render_mode unshaded, cull_front;
uniform vec4 color : source_color = vec4(0.78, 0.9, 0.95, 1.0);
uniform float width = 0.018;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb * (0.75 + 0.25 * sin(TIME * 5.0));
}
