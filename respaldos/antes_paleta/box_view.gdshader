shader_type canvas_item;
// Vista desde adentro del cajon (pedido 18-11: "se ve muy poco"). Una sola capa en pantalla:
//  - tapa levantada (open = 1): rendija ancha entre el canto de la tapa y el borde del cajon, con bordes
//    difuminados y el canto de madera iluminado de rebote; afuera, viñeta oscura.
//  - tapa cerrada (open = 0): casi negro, pero entre las tablas quedan dos rendijas finas por donde se ve.
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float t_scale = 1.0;

float band(float y, float c, float half_h, float feather) {
	return 1.0 - smoothstep(half_h, half_h + feather, abs(y - c));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// rendija abierta: centro algo bajo, alto 34 % de la pantalla, bordes suaves e irregulares
	float wob = sin(uv.x * 23.0) * 0.004 + sin(uv.x * 61.0 + 1.3) * 0.002;
	float slit = band(uv.y + wob, 0.52, 0.17, 0.05);
	// tablas cerradas: dos rendijas finas
	float c1 = band(uv.y + wob * 0.5, 0.47, 0.004, 0.006);
	float c2 = band(uv.y - wob * 0.5, 0.6, 0.003, 0.005) * 0.8;
	float cracks = max(c1, c2) * 0.75;
	float vis = mix(cracks, slit, open);
	// los extremos laterales tambien se oscurecen (el campo visual por la rendija es angosto)
	float side = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
	vis *= mix(1.0, side, 0.7);
	// canto de la tapa: veta de madera iluminada justo arriba y abajo de la rendija
	float edge = (band(uv.y + wob, 0.52 - 0.19, 0.012, 0.01) + band(uv.y + wob, 0.52 + 0.19, 0.012, 0.01)) * open;
	vec3 wood = vec3(0.16, 0.1, 0.06) * (0.7 + 0.3 * sin(uv.x * 140.0 + uv.y * 30.0));
	float a = 1.0 - vis;
	COLOR = vec4(mix(vec3(0.0), wood, clamp(edge, 0.0, 1.0)), clamp(max(a, edge * 0.9), 0.0, 0.985));
}
