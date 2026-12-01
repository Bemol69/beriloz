shader_type spatial;
// (23-11) Piso de faena sucio (rework zona 1, referencias Outlast/Amnesia): la pintura del piso (UV) se
// mezcla con hormigon escaneado (Poly Haven CC0) en coordenadas de mundo, manchones grandes de barro seco,
// zonas humedas oscuras que reflejan y polvo claro. Nada liso ni parejo.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_base = true;
uniform vec3 tint : source_color = vec3(1.0);
uniform float darken = 0.72;
uniform float wet_amt = 1.0;
uniform float dirt_amt = 1.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = wp.xz;
	vec3 det = texture(detail_tex, w * 0.45).rgb;
	vec3 col = det;
	float rough = 0.85;
	vec3 nrm = texture(detail_n, w * 0.45).rgb;
	if (use_base) {
		vec3 bc = texture(base_tex, UV).rgb;
		float dl = dot(det, vec3(0.333));
		col = bc * (0.55 + dl * 0.9);
		rough = texture(base_r, UV).r;
		nrm = mix(texture(base_n, UV).rgb, nrm, 0.5);
	}
	col *= tint * darken;
	// manchones de barro seco (escala de metros) y suciedad fina
	float big = texture(dirt_tex, w * 0.07).r;
	float mid = texture(dirt_tex, w * 0.23 + 0.37).g;
	float dm = smoothstep(0.42, 0.8, big * 0.7 + mid * 0.45) * dirt_amt;
	vec3 mud = vec3(0.16, 0.13, 0.1) * (0.7 + mid * 0.6);
	col = mix(col, mud, dm * 0.75);
	rough = mix(rough, 0.95, dm);
	// zonas humedas: mas oscuras y casi espejo (charcos que devuelven la luz de los tubos)
	float wv = texture(dirt_tex, w * 0.05 + vec2(0.61, 0.13)).b;
	float wet = smoothstep(0.62, 0.72, wv) * wet_amt;
	col *= 1.0 - wet * 0.45;
	rough = mix(rough, 0.06, wet);
	// polvo de roca claro en vetas
	float dust = smoothstep(0.55, 0.95, texture(dirt_tex, w * 0.5 + 0.2).r) * (1.0 - wet);
	col = mix(col, col * 1.25 + vec3(0.03, 0.028, 0.025), dust * 0.4);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), wet * 0.85);
}
