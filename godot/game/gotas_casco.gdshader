shader_type canvas_item;
// Gotas de agua sobre la vista (golpean la visera del casco y resbalan). Cada gota es una lente: deja ver la
// imagen de detras invertida y aumentada, con borde oscuro, brillo especular y un rastro mojado que refracta
// poco. El rastro usa un mapa de alturas real de escurrimientos (ambientCG Leaking014A, CC0).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D trail_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 drops[8];        // x, y (uv), edad (s), radio (fraccion del alto)
uniform vec4 starts[8];       // x, y de impacto (uv), semilla, alfa
uniform int count = 0;
uniform float aspect = 1.7791;

float trail_h(vec2 p, float seed) {
	// franja angosta y ondulada del mapa real de escurrimientos
	return texture(trail_tex, vec2(fract(seed) * 0.8 + 0.1 + p.x * 0.6, p.y * 0.55 + seed * 3.1)).r;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = vec2(0.0);
	float dark = 0.0;
	float spec = 0.0;
	float wet = 0.0;
	float blur = 0.0;
	float lens = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= count) break;
		vec4 dr = drops[i];
		vec4 st = starts[i];
		float r = dr.w;
		float a = st.w;
		// --- rastro mojado entre el impacto y la gota
		float top = st.y;
		float bot = dr.y;
		if (uv.y > top - r * 0.6 && uv.y < bot) {
			float t = (uv.y - top) / max(bot - top, 0.001);
			float wob = sin(uv.y * 90.0 + st.z * 20.0) * r * 0.08;
			float cx = mix(st.x, dr.x, clamp(t, 0.0, 1.0)) + wob;
			float w = r * mix(0.25, 0.45, t);
			float dx = (uv.x - cx) * aspect;
			float m = 1.0 - smoothstep(w * 0.35, w, abs(dx));
			m *= smoothstep(top - r * 0.6, top + r * 0.4, uv.y);
			vec2 tp = vec2(dx / (r * aspect) * 0.1, uv.y * 2.0);
			float h = trail_h(tp, st.z);
			float e = 0.004;
			float hx = trail_h(tp + vec2(e, 0.0), st.z) - h;
			float hy = trail_h(tp + vec2(0.0, e), st.z) - h;
			float tm = m * a * (0.55 + 0.45 * h);
			off += vec2(hx, hy) * 0.012 * tm + vec2(-dx * 0.08, 0.0) * tm;
			wet = max(wet, tm * 0.6);
			spec += smoothstep(0.5, 1.0, abs(dx) / w) * m * a * 0.05 * h;
		}
		// --- la gota: casquete algo alargado hacia abajo cuando resbala; la visera esta a centimetros del ojo,
		// asi que se ve desenfocada: borde blando, imagen interior borrosa e invertida, brillo suave
		vec2 d = (uv - dr.xy) / r;
		d.x *= aspect;
		float slide = clamp(dr.z * 1.5, 0.0, 1.0);
		d.y /= mix(1.0, 1.25, slide);
		if (d.y < 0.0) d.y *= mix(1.0, 1.3, slide);
		// contorno irregular (no es un circulo perfecto)
		d *= 1.0 + (texture(trail_tex, dr.xy * 3.0 + d * 0.08 + st.z).r - 0.3) * 0.12;
		float l = length(d);
		if (l < 1.15) {
			float mk = 1.0 - smoothstep(0.7, 1.12, l);
			float hz = sqrt(max(1.0 - l * l, 0.0));
			vec3 n = normalize(vec3(d, hz * 1.4));
			off += (-d * r * 1.25) * mk * a;
			blur = max(blur, mk * a);
			dark = max(dark, smoothstep(0.7, 1.05, l) * mk * 0.2 * a);
			lens = max(lens, (1.0 - smoothstep(0.0, 0.8, l)) * mk * a);
			vec3 L = normalize(vec3(-0.45, -0.6, 0.7));
			vec3 Hh = normalize(L + vec3(0.0, 0.0, 1.0));
			spec += pow(max(dot(n, Hh), 0.0), 34.0) * 0.5 * mk * a;
			spec += smoothstep(0.6, 1.0, l) * max(0.0, d.y) * 0.08 * mk * a;
		}
	}
	vec3 col = textureLod(screen_tex, uv + off, blur * 2.2 + wet * 0.8).rgb;
	col *= (1.0 - dark) * (1.0 + lens * 0.12);
	col = mix(col, col * vec3(0.93, 0.97, 1.0) + 0.012, wet);
	col += vec3(0.95, 0.97, 1.0) * spec;
	COLOR = vec4(col, 1.0);
}
