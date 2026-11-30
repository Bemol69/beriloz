shader_type spatial;
// Pintura del scoop: metal pintado amarillo gastado con rayones (ambientCG PaintedMetal001, CC0) en triplanar
// del objeto; barro seco en la parte baja (salpicado por las ruedas), polvo de roca en las caras de arriba y
// grasa oscura alrededor de la articulacion. Sin UV: sirve para todas las piezas cajeadas del modelo.
uniform sampler2D paint_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.56, 0.31, 0.075);     // mostaza (lineal)
uniform float scale = 0.55;

varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy * scale) * w.x + texture(t, p.xz * scale) * w.y + texture(t, p.xy * scale) * w.z;
}

void fragment() {
	vec3 w = pow(abs(on), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 pc = tri(paint_tex, op, w).rgb;
	// la textura es naranja: se lleva al mostaza de la maquina conservando rayones y manchas
	float lum = dot(pc, vec3(0.3, 0.59, 0.11));
	float scratch = smoothstep(0.08, 0.22, pc.b - pc.r * 0.35);     // rayones = gris metalico
	vec3 col = mix(tint * (0.5 + lum * 0.75), vec3(0.16, 0.16, 0.15) * (0.6 + lum), scratch);
	vec3 orm = tri(paint_orm, op, w).rgb;
	float rough = mix(orm.g, 0.45, scratch * 0.5);
	float metal = mix(0.12, 0.85, scratch);
	// barro seco abajo, mas espeso cerca del piso, con borde irregular
	vec3 mud = tri(mud_tex, op * 1.7, w).rgb;
	float n = tri(paint_tex, op * 0.37 + 3.1, w).r;
	float mk = 1.0 - smoothstep(0.12, 0.8, op.y + (n - 0.5) * 0.45);
	col = mix(col, mud * vec3(0.55, 0.42, 0.32), mk * 0.75);
	rough = mix(rough, 0.95, mk);
	metal = mix(metal, 0.0, mk);
	// polvo de roca en las caras que miran arriba
	float up = smoothstep(0.55, 0.95, on.y) * (0.35 + 0.4 * n);
	col = mix(col, vec3(0.2, 0.17, 0.14), up * 0.5);
	rough = mix(rough, 0.92, up);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = tri(paint_n, op, w).rgb;
	NORMAL_MAP_DEPTH = 0.8;
}
