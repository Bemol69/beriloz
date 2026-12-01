shader_type spatial;
// Tela de trabajo usada (chaquetas, pedido 18-11): Cordura propia (tools/make_cordura.py) en triplanar del
// objeto, arrugas suaves con ruido de baja frecuencia, polvo de roca que se junta en la parte baja y en los
// punos, y el color algo desteñido en las partes que miran hacia arriba (hombros).
uniform sampler2D cloth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloth_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grime_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.75, 0.38, 0.12);
uniform float scale = 4.0;

varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	vec3 w = pow(abs(on), vec3(3.0));
	w /= (w.x + w.y + w.z);
	vec3 c = tri(cloth_tex, op * scale, w).rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	// manchas grandes de uso (misma textura muy ampliada)
	float big = tri(cloth_tex, op * 0.9 + 2.0, w).r;
	vec3 col = tint * (0.55 + lum * 0.9) * (0.85 + big * 0.3);
	// destenido por el sol de superficie en hombros y lo que mira arriba
	col = mix(col, col * 1.15 + vec3(0.03), smoothstep(0.4, 0.9, on.y) * 0.5);
	// polvo de roca y barro seco: mas abajo y en los bordes, con borde irregular
	vec3 g = tri(grime_tex, op * 2.3, w).rgb;
	float low = 1.0 - smoothstep(-0.55, -0.1, op.y + (big - 0.5) * 0.25);
	float dirt = clamp(low * 0.75 + smoothstep(0.62, 0.8, big) * 0.35, 0.0, 1.0);
	col = mix(col, g * vec3(0.62, 0.55, 0.47), dirt * 0.8);
	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.95, dirt);
	SPECULAR = 0.3;
	// arrugas: normal de la tela + pliegues de baja frecuencia
	vec3 n1 = tri(cloth_n, op * scale, w).rgb;
	vec3 n2 = tri(cloth_n, op * 1.1 + 5.0, w).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.55) * 2.0 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.6;
}
