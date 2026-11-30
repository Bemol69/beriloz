shader_type canvas_item;
// Contorno de los objetos interactuables, en pantalla (Cambios.docx 15-11-2026).
// El objeto enfocado se dibuja solo en una SubViewport (mask); aqui se ensancha su silueta unos pixeles y se
// resta la silueta original: queda un borde continuo y parejo, sin cortes en las aristas (el casco invertido
// anterior se abria en las esquinas de las cajas porque crecia por normales separadas).
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 col : source_color = vec4(0.78, 0.9, 0.95, 1.0);
uniform float px = 2.2;
uniform float strength = 0.72;

void fragment() {
	vec2 st = SCREEN_PIXEL_SIZE * px;
	float c = texture(mask, SCREEN_UV).a;
	float m = 0.0;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 0.39269908;
		vec2 o = vec2(cos(a), sin(a));
		m = max(m, texture(mask, SCREEN_UV + o * st).a);
		m = max(m, texture(mask, SCREEN_UV + o * st * 0.55).a * 0.9);
	}
	float edge = clamp(m - c, 0.0, 1.0);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.2);
	COLOR = vec4(col.rgb, edge * strength * pulse);
}
