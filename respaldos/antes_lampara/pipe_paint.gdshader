shader_type spatial;
// Canerias y ductos de faena (pedido 18-11: textura realista). Triplanar en coordenadas de MUNDO: los tramos
// se dibujan con instancias estiradas y la proyeccion del objeto alargaba la textura en rayas.
// Pintura: ambientCG PaintedMetal002 (CC0) llevada al color de la linea; los desconchados dejan ver acero con
// algo de oxido. Acero desnudo (bare = 1): ambientCG Metal016. Encima, como en una galeria real: polvo de roca
// en lo que mira hacia arriba, mugre oscura por debajo y chorreos de agua que bajan por los costados.
uniform sampler2D paint_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_r : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D steel_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D steel_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.79, 0.61, 0.31);
uniform float bare = 0.0;
uniform float scale = 1.3;
uniform float dust = 1.0;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = wp * scale;
	// pintura: la textura es azul con desconchados grises; la saturacion separa pintura de metal
	vec3 pc = tri(paint_tex, p, w).rgb;
	float sat = max(pc.r, max(pc.g, pc.b)) - min(pc.r, min(pc.g, pc.b));
	float lum = dot(pc, vec3(0.3, 0.59, 0.11));
	float chip = 1.0 - smoothstep(0.36, 0.52, sat);      // ~12 % de la superficie (medido en la textura)
	vec3 st = tri(steel_tex, p * 0.8, w).rgb;
	// el acero de los desconchados tiene oxido en los bordes (la pintura protege el resto)
	float rn = tri(paint_tex, p * 0.31 + 7.0, w).g;
	vec3 rust = vec3(0.32, 0.15, 0.07) * (0.6 + rn * 0.6);
	vec3 metal_col = mix(st * 0.55, rust, smoothstep(0.35, 0.75, rn) * 0.7);
	vec3 painted = tint * (0.45 + lum * 0.85);
	vec3 col = mix(painted, metal_col, chip);
	float rough = mix(tri(paint_r, p, w).r * 0.7 + 0.25, 0.5, chip);
	float metal = mix(0.15, 0.75, chip);
	vec3 nm = tri(paint_n, p, w).rgb;
	if (bare > 0.5) {
		col = st * tint;
		rough = 0.42 + 0.2 * rn;
		metal = 0.8;
		nm = tri(steel_n, p * 0.8, w).rgb;
	}
	// mugre: oscurece por debajo del tubo (humo de equipos, salpicaduras)
	float under = smoothstep(0.1, -0.8, wn.y);
	col *= 1.0 - under * 0.35;
	// oxido en la parte baja (pedido 18-11): la condensacion se junta y gotea por debajo del tubo; ahi la
	// pintura cede en manchones y el acero se oxida. Mas fuerte en lo que va cerca del piso humedo.
	float rbig = tri(paint_tex, p * 0.12 + 3.0, w).r;
	float wet_low = 1.0 - smoothstep(0.3, 2.2, wp.y);
	float rzone = max(smoothstep(-0.15, -0.85, wn.y) * 0.85, wet_low);
	float rk = clamp(rzone * smoothstep(0.42, 0.68, rn * 0.6 + rbig * 0.7) * 1.5, 0.0, 1.0) * (1.0 - bare * 0.35);
	vec3 rust_c = mix(vec3(0.3, 0.13, 0.05), vec3(0.45, 0.24, 0.1), rbig);
	col = mix(col, rust_c * (0.7 + rn * 0.5), rk * 0.85);
	rough = mix(rough, 0.88, rk);
	metal = mix(metal, 0.15, rk);
	// chorreos de agua: lineas verticales que bajan por los costados, con su mancha mineral clara
	float side = 1.0 - abs(wn.y);
	float lane = hash(floor(vec2(wp.x * 7.0, wp.z * 7.0)));
	float streak = smoothstep(0.82, 0.97, lane) * side * (0.5 + 0.5 * rn);
	col = mix(col, col * 0.7 + vec3(0.06, 0.05, 0.04), streak * 0.6);
	rough = mix(rough, 0.3, streak * 0.5);
	// polvo de roca arriba: gris calido, mate, mas grueso en el lomo
	float top = smoothstep(0.25, 0.85, wn.y) * (0.55 + 0.45 * rn) * dust;
	col = mix(col, vec3(0.36, 0.33, 0.29), top * 0.75);
	rough = mix(rough, 0.95, top);
	metal = mix(metal, 0.0, top);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.9;
}
