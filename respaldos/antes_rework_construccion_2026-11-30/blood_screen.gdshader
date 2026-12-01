shader_type canvas_item;
// Sangre en la pantalla tras el primer golpe (pedido 18-11): manchones en los bordes con gotas que escurren
// hacia abajo, rojo oscuro casi negro en lo grueso; amount baja de 1 a 0 mientras se seca.
uniform float amount = 0.0;
uniform float seed = 0.0;
uniform float t0 = 0.0;

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += vn(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	if (amount <= 0.001) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	float el = TIME - t0;
	// borde: mas sangre cerca de las orillas y en una esquina (el lado del golpe)
	float edge = max(max(1.0 - smoothstep(0.0, 0.32, uv.x), smoothstep(0.68, 1.0, uv.x)), max(1.0 - smoothstep(0.0, 0.3, uv.y), smoothstep(0.75, 1.0, uv.y)));
	float n = fbm(uv * vec2(6.0, 4.0));
	float splat = smoothstep(0.66, 0.72, n * 0.75 + edge * 0.5) * (0.35 + 0.65 * edge);
	// gotas que escurren: columnas que bajan con el tiempo desde los manchones de arriba
	float col = h(vec2(floor(uv.x * 40.0), 3.0));
	float len = clamp(el * 0.06 * (0.4 + col), 0.0, 0.5);
	float drip = step(0.82, col) * (1.0 - smoothstep(0.0, 0.004, abs(fract(uv.x * 40.0) - 0.5) / 40.0 - 0.003)) * step(uv.y, 0.2 + len) * step(0.05, uv.y);
	float m = clamp(max(splat, drip * 0.9), 0.0, 1.0) * amount;
	vec3 c = mix(vec3(0.28, 0.0, 0.0), vec3(0.08, 0.0, 0.0), smoothstep(0.6, 0.8, n));
	COLOR = vec4(c, m * 0.85);
}
