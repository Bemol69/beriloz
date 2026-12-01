shader_type spatial;
// Agua de mina: ondas suaves, color segun profundidad, orilla transparente
// y anillos que se expanden donde pisa el jugador.
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D nmap : repeat_enable, filter_linear_mipmap;
uniform vec4 ripples[8];      // x, z, instante de inicio, fuerza
uniform float now = 0.0;
uniform vec3 shallow_col = vec3(0.05, 0.05, 0.035);   // tono en la orilla
uniform vec3 deep_col = vec3(0.006, 0.014, 0.017);     // tono en lo profundo
uniform float turbidity = 0.0;                         // 0 limpia (laguna) .. 1 barrosa (tunel)
uniform float flow = 1.0;                              // movimiento de la superficie
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	vec2 n1 = texture(nmap, uv * 0.30 + vec2(TIME * 0.012, TIME * 0.008) * flow).rg * 2.0 - 1.0;
	vec2 n2 = texture(nmap, uv * 0.75 - vec2(TIME * 0.017, TIME * 0.011) * flow).rg * 2.0 - 1.0;
	vec2 nn = (n1 + n2) * 0.3;
	float ring = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = now - ripples[i].z;
		if (ripples[i].w > 0.0 && age > 0.0 && age < 3.5) {
			vec2 dv = uv - ripples[i].xy;
			float dist = length(dv);
			float r = age * 0.95;
			float w = sin((dist - r) * 13.0) * exp(-abs(dist - r) * 3.0) * (1.0 - age / 3.5) * ripples[i].w;
			ring += w;
			nn += normalize(dv + vec2(0.0001)) * w * 1.1;
		}
	}
	NORMAL_MAP = vec3(nn * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 2.2;
	// profundidad del agua bajo este pixel
	float depth = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float water_depth = clamp((-view.z / view.w + VERTEX.z) / 0.75, 0.0, 1.0);
	vec3 shallow = shallow_col;
	vec3 deep = deep_col;
	// sedimento en suspension: manchas lentas que vuelven opaca el agua del tunel
	float sed = texture(nmap, uv * 0.08 + vec2(TIME * 0.002, 0.0)).r;
	deep = mix(deep, shallow * (0.8 + 0.4 * sed), turbidity * 0.7);
	float crest = smoothstep(0.15, 0.8, ring);
	ALBEDO = mix(shallow, deep, smoothstep(0.0, 1.0, water_depth)) + vec3(0.2, 0.22, 0.21) * crest;
	EMISSION = vec3(0.035, 0.04, 0.038) * crest;
	ALPHA = clamp(mix(0.0, mix(0.9, 0.97, turbidity), smoothstep(0.0, mix(0.7, 0.35, turbidity), water_depth)) * step(0.001, water_depth) + abs(ring) * 0.3, 0.0, 0.97);
	ROUGHNESS = mix(0.03, 0.12, turbidity);
	METALLIC = 0.15;
	SPECULAR = 0.8;
}
