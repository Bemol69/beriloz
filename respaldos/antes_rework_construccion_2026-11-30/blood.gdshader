shader_type spatial;
// Sangre encima de los cuerpos de la cuadrilla (material_overlay): manchones oscuros y brillosos donde la sangre
// esta fresca, mas en la parte baja y en las zonas de contacto con el piso. Coordenadas del objeto: las manchas
// no "nadan" si el cuerpo se mueve.
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.32;

varying vec3 lp;
varying vec3 wn;

void vertex() {
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = texture(noise_tex, lp.xz * 0.9 + lp.y * 0.6).r * 0.65 + texture(noise_tex, lp.xy * 2.7 + 0.3).r * 0.35;
	float low = 1.0 - smoothstep(0.015, 0.06, lp.y);             // solo lo que toca el piso esta empapado
	// borde blando (19-11): con un corte duro y casi negro las manchas parecian agujeros en la ropa
	float m = smoothstep(1.0 - amount - 0.22, 1.0 - amount + 0.14, n + low * 0.35);
	float fresh = texture(noise_tex, lp.xz * 7.0).r;
	ALBEDO = mix(vec3(0.16, 0.014, 0.008), vec3(0.34, 0.025, 0.012), fresh);
	ROUGHNESS = mix(0.15, 0.45, fresh);
	SPECULAR = 0.6;
	ALPHA = clamp(m * (0.55 + 0.4 * fresh), 0.0, 0.85);
}
