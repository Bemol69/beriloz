shader_type canvas_item;
// Acabado de camara (pedido 18-11, calidad realista): reemplaza el filtro PS2 de 18 bits, que en la penumbra
// dejaba escalones de color. Ahora: tramado fino solo para romper bandas, grano de sensor que se nota en lo
// oscuro, aberracion leve del lente en los bordes, vineta suave y tinte de dano / miedo como antes.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float hurt = 0.0;
uniform float fear = 0.0;
uniform float grade_mix = 0.55;
uniform float grade_sat = 0.82;
uniform float grade_crush = 0.006;
// (23-11) sin agua (barra de sed vacia): vista borrosa que va y viene, imagen doble y bordes que se cierran
uniform float thirst_blur = 0.0;

float h12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 cd = uv - 0.5;
	float r2 = dot(cd, cd);
	// lente: los canales se separan un poco hacia los bordes (casi nada al centro); el miedo lo agranda
	vec2 off = cd * (r2 * 0.0015 + fear * 0.012);
	vec3 c = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	vec2 px = 1.0 / vec2(textureSize(screen, 0));
	vec3 blur = (texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb
			+ texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb) * 0.25;
	c = max(c + (c - blur) * 0.45, vec3(0.0));      // nitidez (pedido 23-11)
	if (thirst_blur > 0.001) {
		// el enfoque se pierde a oleadas (como un mareo): radio de 3 a 11 px que respira cada ~3 s
		float wave = 0.55 + 0.45 * sin(TIME * 1.9) * sin(TIME * 0.73 + 1.3);
		float rad = mix(3.0, 11.0, wave) * thirst_blur;
		vec3 acc = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236 + TIME * 0.4;
			float rr = rad * (0.55 + 0.45 * float(i % 2));
			acc += texture(screen, uv + vec2(cos(a), sin(a)) * rr * px).rgb;
		}
		acc /= 12.0;
		// imagen doble: un fantasma corrido que se separa y se junta
		vec2 gh = vec2(sin(TIME * 0.83), cos(TIME * 0.61)) * (6.0 + 6.0 * wave) * thirst_blur * px;
		vec3 ghost = texture(screen, uv + gh).rgb;
		vec3 bl = mix(acc, ghost, 0.35);
		c = mix(c, bl, clamp(thirst_blur * (0.55 + 0.45 * wave), 0.0, 1.0));
		// la vista se cierra por los bordes
		c *= 1.0 - thirst_blur * smoothstep(0.08, 0.45, r2) * (0.45 + 0.2 * wave);
	}
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// (23-11) gradacion "pelicula de terror" (referencias del usuario: Outlast, Amnesia): color apagado,
	// sombras hundidas hacia un oliva frio, medios sepia sucio y altas luces calidas que no llegan a blanco puro
	// (24-11) paleta "no tan naranja": sombras gris acero, medios neutros y altas luces blanco frio. Ademas
	// los naranjas/ambar (barro, luz de lamparas viejas, oxido) pierden saturacion; los rojos (berilo,
	// alarmas, sangre) quedan intactos.
	vec3 g_c = mix(vec3(lum), c, grade_sat);
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat0 = (mx - mn) / max(mx, 1e-4);
	float orange = step(c.b, c.g) * step(c.g, c.r) * smoothstep(0.12, 0.42, (c.g - c.b) / max(c.r - c.b, 1e-4));
	g_c = mix(g_c, vec3(lum), orange * smoothstep(0.08, 0.4, sat0) * 0.55);
	vec3 sh = vec3(0.9, 0.96, 1.0);
	vec3 mid = vec3(0.99, 1.0, 1.0);
	vec3 hi = vec3(0.98, 0.99, 1.01);
	float w_sh = 1.0 - smoothstep(0.0, 0.3, lum);
	float w_hi = smoothstep(0.45, 1.0, lum);
	vec3 tint = sh * w_sh + hi * w_hi + mid * max(0.0, 1.0 - w_sh - w_hi);
	g_c *= tint;
	g_c = max(g_c - grade_crush, vec3(0.0)) / (1.0 - grade_crush);   // negros firmes
	c = mix(c, g_c, grade_mix);
	lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// grano de sensor: grueso de 2 px, cambia cada cuadro, mas visible en sombras medias que en el negro puro
	vec2 gp = floor(FRAGCOORD.xy * 0.5);
	float g = h12(gp + fract(TIME * 7.3) * 113.0) + h12(gp * 1.7 + fract(TIME * 5.1) * 71.0) - 1.0;
	float gk = smoothstep(0.0, 0.08, lum) * (1.0 - smoothstep(0.25, 0.8, lum));
	c += g * 0.008 * gk * (0.6 + 0.4 * c / max(lum, 0.001));
	// vineta optica (cos^4 aproximado): suave, sin borde
	float v = 1.0 - r2 * 0.9;
	c *= mix(0.7, 1.0, clamp(v * v, 0.0, 1.0));
	// tramado de 1/255 (triangular) para que los degradados de la niebla y la lampara no hagan bandas
	float d = h12(FRAGCOORD.xy + 0.37) + h12(FRAGCOORD.xy * 1.13 + 5.1) - 1.0;
	c += d / 255.0;
	c = mix(c, vec3(0.45, 0.0, 0.0), clamp(hurt, 0.0, 1.0) * (1.0 - clamp(v, 0.0, 1.0) * 0.75));
	COLOR = vec4(c, 1.0);
}
