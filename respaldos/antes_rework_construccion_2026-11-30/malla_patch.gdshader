shader_type spatial;
render_mode cull_disabled;
// (23-11) Malla electrosoldada en PARCHES: en una galeria real el shotcrete cubre casi toda la malla y solo
// asoma donde la proyeccion quedo delgada o se desprendio. Antes era una grilla perfecta en todos los muros
// (lo mas "geometrico" de la escena). Alambre de acero oscuro con oxido.
uniform sampler2D mesh_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float scale = 1.0;
uniform float coverage = 0.42;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 p = wp * scale;
	float a = texture(mesh_tex, p.zy).a * bw.x + texture(mesh_tex, p.xz).a * bw.y + texture(mesh_tex, p.xy).a * bw.z;
	vec3 q = wp * 0.33;
	float m = texture(mask_tex, q.zy).r * bw.x + texture(mask_tex, q.xz).r * bw.y + texture(mask_tex, q.xy).r * bw.z;
	float m2 = texture(mask_tex, wp.xy * 1.3 + wp.zz * 1.3).g;
	float show = smoothstep(1.0 - coverage - 0.05, 1.0 - coverage + 0.05, m * 0.8 + m2 * 0.3);
	if (a * show < 0.5) {
		discard;
	}
	float r = texture(mask_tex, wp.xy * 3.1 + wp.zz * 2.0).b;
	ALBEDO = mix(vec3(0.14, 0.14, 0.13), vec3(0.3, 0.16, 0.08), smoothstep(0.4, 0.8, r));
	METALLIC = 0.55;
	ROUGHNESS = 0.6;
}
