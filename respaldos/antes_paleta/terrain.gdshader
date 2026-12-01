shader_type spatial;
// Terreno de la mina en una sola malla: roca en muros/techo, tierra suelta en el piso y barro donde corresponde.
// Las transiciones usan mascaras suaves + ruido (sin cortes de celda) y la roca se moja pegada al nivel real del agua.
render_mode cull_disabled;

uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock2_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock2_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_rgh : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D shot_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shot_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;      // R barro, G cercania del agua, B cavidad natural, A hormigon proyectado
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 mask_origin = vec2(-1.5, -1.5);
uniform vec2 mask_size = vec2(156.0, 156.0);
uniform float water_y = -0.32;
uniform float rock_scale = 0.28;
uniform float ground_scale = 0.33;
uniform float mud_scale = 0.4;
// filtraciones: x, z, radio, altura donde nace el agua (escurre por el muro hasta un charco al pie)
uniform vec4 seeps[16];
uniform int seep_n = 0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

// triplanar que solo lee los ejes con peso real (con pesos ^4 casi siempre domina uno o dos)
vec4 tri_col(sampler2D t, vec3 p, vec3 w, float s) {
	vec4 c = vec4(0.0);
	float ws = 0.0;
	if (w.x > 0.03) { c += texture(t, p.zy * s) * w.x; ws += w.x; }
	if (w.y > 0.03) { c += texture(t, p.xz * s) * w.y; ws += w.y; }
	if (w.z > 0.03) { c += texture(t, p.xy * s) * w.z; ws += w.z; }
	return c / max(ws, 0.0001);
}

// normal triplanar en espacio mundo (mezcla "whiteout")
vec3 tri_nrm(sampler2D t, vec3 p, vec3 n, vec3 w, float s) {
	vec3 acc = vec3(0.0);
	if (w.x > 0.03) {
		vec3 tx = texture(t, p.zy * s).xyz * 2.0 - 1.0;
		tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
		acc += tx.zyx * w.x;
	}
	if (w.y > 0.03) {
		vec3 ty = texture(t, p.xz * s).xyz * 2.0 - 1.0;
		ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
		acc += ty.xzy * w.y;
	}
	if (w.z > 0.03) {
		vec3 tz = texture(t, p.xy * s).xyz * 2.0 - 1.0;
		tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
		acc += tz.xyz * w.z;
	}
	return normalize(acc + n * 0.0001);
}

void fragment() {
	vec3 n = normalize(wnrm) * (FRONT_FACING ? 1.0 : -1.0);
	// pesos del triplanar con la normal real de la cara (no la suavizada): en la union muro-techo la normal
	// suavizada elegia la proyeccion desde arriba para una cara vertical y la textura salia estirada en rayas
	vec3 w = tri_w(normalize(cross(dFdx(wpos), dFdy(wpos))));
	float nz = texture(noise_tex, wpos.xz * 0.11).r;
	float nz2 = texture(noise_tex, wpos.xz * 0.47 + vec2(0.3, 0.7)).r;
	vec2 muv = (wpos.xz - mask_origin) / mask_size;
	vec4 mk = texture(mask, muv);
	// piso vs muro: borde irregular, la tierra sube un poco por la base de la roca
	float floor_w = smoothstep(0.45, 0.8, n.y + (nz - 0.5) * 0.45 + (nz2 - 0.5) * 0.2);
	// en las labores con hormigon proyectado el piso esta en y = 0: la tierra no trepa por los salientes del muro
	// (antes cada saliente inclinado se pintaba como piso y quedaba una franja oscura chorreada a media altura)
	float base_n = texture(noise_tex, wpos.xz * 0.9 + vec2(wpos.y * 1.3, wpos.y * 0.7)).r;      // con altura: sin rayas verticales
	floor_w *= 1.0 - smoothstep(0.5, 0.75, mk.a) * smoothstep(0.02 + base_n * 0.1, 0.1 + base_n * 0.14, wpos.y);
	float mud_w = clamp(smoothstep(0.25, 0.75, mk.r + (nz - 0.5) * 0.5 + (nz2 - 0.5) * 0.25) * smoothstep(0.3, 0.75, n.y), 0.0, 1.0);
	// roca excavada (labores) vs cavidad natural (lavada, mas gris); transicion suave
	float natural = smoothstep(0.3, 0.7, mk.b + (nz - 0.5) * 0.3);
	// lejos (mas de ~18 m) el relieve del mapa de normales no se distingue: se usa la normal de la malla
	float near_k = 1.0 - smoothstep(16.0, 20.0, length(VERTEX));
	// solo se lee la roca que aporta (en la caverna o en las labores no hace falta leer las dos)
	vec3 rock;
	vec3 nr;
	if (natural < 0.01) {
		rock = tri_col(rock_alb, wpos, w, rock_scale).rgb;
		nr = near_k > 0.0 ? normalize(mix(n, tri_nrm(rock_nrm, wpos, n, w, rock_scale), near_k)) : n;
	} else if (natural > 0.99) {
		rock = tri_col(rock2_alb, wpos, w, rock_scale * 0.8).rgb;
		nr = near_k > 0.0 ? normalize(mix(n, tri_nrm(rock2_nrm, wpos, n, w, rock_scale * 0.8), near_k)) : n;
	} else {
		rock = mix(tri_col(rock_alb, wpos, w, rock_scale).rgb, tri_col(rock2_alb, wpos, w, rock_scale * 0.8).rgb, natural);
		nr = near_k > 0.0 ? normalize(mix(n, normalize(mix(tri_nrm(rock_nrm, wpos, n, w, rock_scale), tri_nrm(rock2_nrm, wpos, n, w, rock_scale * 0.8), natural)), near_k)) : n;
	}
	// variacion grande (pedido 18-11, calidad): una segunda lectura de la roca a escala ~3,5x mas una mancha
	// de tono de baja frecuencia; de lejos ya no se ve la repeticion en cuadricula de la textura
	float macro = texture(noise_tex, wpos.xz * 0.023 + vec2(wpos.y * 0.017, 0.0)).r;
	if (natural < 0.99) {
		vec3 rock_big = tri_col(rock_alb, wpos, w, rock_scale * 0.29).rgb;
		rock = mix(rock, rock_big, 0.3 * (1.0 - natural));
	}
	rock *= (0.86 + macro * 0.28) * mix(vec3(1.0), vec3(1.04, 0.99, 0.93), smoothstep(0.4, 0.7, nz));
	// mineralizacion: manchas ocre de hierro que chorrean desde fracturas (solo en muros)
	float wall_w = 1.0 - smoothstep(0.35, 0.7, n.y);
	float iron_src = smoothstep(0.66, 0.78, texture(noise_tex, wpos.xz * 0.05 + vec2(wpos.y * 0.01, 0.37)).r);
	float iron_run = smoothstep(0.45, 0.8, texture(noise_tex, vec2((wpos.x - wpos.z) * 0.9, wpos.y * 0.08)).r);
	float iron = iron_src * mix(0.55, 1.0, iron_run) * wall_w * (1.0 - natural * 0.5);
	rock = mix(rock, rock * vec3(1.25, 0.72, 0.42) + vec3(0.06, 0.02, 0.0), iron * 0.75);
	// HORMIGON PROYECTADO (rework -640): gris tibio, grumoso, con malla electrosoldada y manchas de agua.
	// Arranca a ~35 cm del piso (abajo queda la roca y el barro salpicado), irregular como lo deja el pitón.
	float shot = smoothstep(0.35, 0.65, mk.a + (nz - 0.5) * 0.15);
	float wire = 0.0;
	float foot = 0.0;
	float above_g = 0.0;
	if (shot > 0.01) {
		// el proyectado llega casi al piso; abajo queda barro salpicado sobre el hormigon
		// el corte se mide por altura y no por la normal: la malla del zocalo tiene triangulos inclinados y al
		// cortar por normal salia una franja dentada (pedido 18-11). Solo las caras planas bajas son piso.
		float edge_y = 0.05 + (nz2 - 0.5) * 0.06;
		float above = smoothstep(edge_y - 0.02, edge_y + 0.05, wpos.y - texture(noise_tex, wpos.xz * 0.2).r * 0.05);
		float sk = shot * above * (1.0 - smoothstep(0.86, 0.97, n.y) * (1.0 - smoothstep(0.3, 0.6, wpos.y)));
		sk = max(sk, shot * smoothstep(-0.4, -0.75, n.y));            // el techo siempre proyectado
		// pie del muro bajo el proyectado: barro pisado, no roca viva (antes quedaba una franja anaranjada
		// dentada a lo largo de todo el zocalo, pedido 18-11)
		above_g = above * (1.0 - smoothstep(0.86, 0.97, n.y));
		foot = shot * (1.0 - sk) * (1.0 - smoothstep(0.45, 0.75, wpos.y));
		if (sk > 0.001) {
			vec3 sc = tri_col(shot_alb, wpos, w, 0.42).rgb;
			float blot = texture(noise_tex, wpos.xy * 0.07 + wpos.zy * 0.05).r;
			sc *= vec3(1.04, 1.0, 0.94) * (0.82 + 0.3 * blot);
			// chorreos de oxido bajo cada perno y suciedad de diesel en la parte baja
			float drip = smoothstep(0.72, 0.9, texture(noise_tex, vec2((wpos.x + wpos.z) * 2.3, wpos.y * 0.06)).r);
			drip *= smoothstep(0.35, 0.65, texture(noise_tex, wpos.xz * 0.31 + wpos.y * 0.17).r);      // en manchones, no en una franja pareja
			sc = mix(sc, sc * vec3(0.78, 0.6, 0.45), drip * 0.4 * wall_w);
			// fisuras del proyectado con eflorescencia (pedido 18-11): linea fina oscura y, alrededor, la sal
			// blanca que deja el agua al secarse, chorreada hacia abajo. Solo en manchones, no en todo el muro.
			float fn = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 1.6) * 0.35).r;
			float fw2 = max(fwidth(fn), 0.002);
			float fline = 1.0 - smoothstep(0.0, fw2 * 1.5 + 0.004, abs(fn - 0.5));
			// la sal baja por debajo de la fisura (chorreo vertical) y se corta con un borde irregular
			float below = 1.0 - smoothstep(0.0, 0.09, abs(texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 1.6 + 0.12) * 0.35).r - 0.5));
			float halo = max(1.0 - smoothstep(0.0, 0.035, abs(fn - 0.5)), below * 0.6);
			float vert = 1.0 - smoothstep(0.35, 0.65, abs(n.y));
			float fpatch = smoothstep(0.7, 0.8, texture(noise_tex, wpos.xz * 0.031 + wpos.y * 0.05 + vec2(0.61, 0.23)).r) * vert;
			float grain = texture(noise_tex, wpos.xy * 3.1 + wpos.zy * 2.7).r;
			float salt = halo * fpatch * smoothstep(0.3, 0.7, grain);
			sc = mix(sc, vec3(0.8, 0.79, 0.74), clamp(salt, 0.0, 1.0) * 0.4);
			sc = mix(sc, sc * 0.45, fline * fpatch * 0.7);
			// salpicadura de barro de los neumaticos en el primer medio metro
			float splash = (1.0 - smoothstep(0.05, 0.7 + (nz - 0.5) * 0.5, wpos.y)) * (0.6 + 0.4 * texture(noise_tex, wpos.xz * 1.7 + wpos.y).r);
			sc = mix(sc, sc * vec3(0.6, 0.5, 0.41), splash * 0.85);
			vec3 sn = near_k > 0.0 ? normalize(mix(n, tri_nrm(shot_nrm, wpos, n, w, 0.42), near_k * 0.9)) : n;
			rock = mix(rock, sc, sk);
			nr = normalize(mix(nr, sn, sk));
			// malla electrosoldada de 10 cm (alambre de 4 mm), solo de cerca; en el plano dominante del muro
			float dist = length(VERTEX);
			if (dist < 7.0) {
				vec2 q = (w.x > w.z) ? wpos.zy : wpos.xy;
				if (w.y > max(w.x, w.z)) { q = wpos.xz; }
				q += vec2(nz, nz2) * 0.04;                                   // la malla se adapta al relieve
				vec2 gq = abs(fract(q * 10.0) - 0.5);
				vec2 fw = fwidth(q * 10.0);
				float lw = 0.028;
				float lx = 1.0 - smoothstep(lw, lw + fw.x * 1.2, gq.x);
				float ly = 1.0 - smoothstep(lw, lw + fw.y * 1.2, gq.y);
				wire = max(lx, ly) * sk * (1.0 - smoothstep(3.0, 7.0, dist)) * 0.55;
				// planchas de malla traslapadas cada 2,4 m (se ven las costuras)
				wire *= 0.75 + 0.25 * step(0.06, abs(fract(q.x / 2.4) - 0.5));
			}
		}
	}
	vec3 alb = mix(rock, vec3(0.24, 0.21, 0.18), wire * 0.7);
	floor_w = max(floor_w * (1.0 - shot * above_g), foot * 0.92);
	vec3 nn = nr;
	if (floor_w > 0.001) {
		// en pendiente la proyeccion plana estira la tierra en rayas verticales: ahi se lee en triplanar
		vec3 ground = (n.y < 0.9) ? tri_col(ground_alb, wpos, w, ground_scale).rgb : texture(ground_alb, wpos.xz * ground_scale).rgb;
		vec3 ng = normalize(vec3(0.0, 1.0, 0.0) + (texture(ground_nrm, wpos.xz * ground_scale).xzy * 2.0 - 1.0) * vec3(1.0, 0.0, 1.0));
		alb = mix(alb, ground, floor_w);
		nn = mix(nr, mix(n, ng, 0.8), floor_w);
	}
	float rough = mix(0.92, 0.95, floor_w);
	if (mud_w > 0.001) {
		vec3 mud = (n.y < 0.9) ? tri_col(mud_alb, wpos, w, mud_scale).rgb : texture(mud_alb, wpos.xz * mud_scale).rgb;
		vec3 nm = normalize(vec3(0.0, 1.0, 0.0) + (texture(mud_nrm, wpos.xz * mud_scale).xzy * 2.0 - 1.0) * vec3(1.6, 0.0, 1.6));
		alb = mix(alb, mud, mud_w);
		nn = mix(nn, mix(n, nm, 0.8), mud_w);
		rough = mix(rough, texture(mud_rgh, wpos.xz * mud_scale).r, mud_w);
	}
	nn = normalize(nn);
	// humedad: franja irregular sobre el nivel del agua + escurrimientos verticales, solo cerca del agua
	float streak = texture(noise_tex, vec2((wpos.x + wpos.z) * 1.7, wpos.y * 0.25)).r;
	float line = water_y + 0.28 + (nz - 0.5) * 0.35 + (nz2 - 0.5) * 0.12;
	float wet = smoothstep(line + 0.25, line - 0.05, wpos.y);
	wet = max(wet, smoothstep(0.62, 0.8, streak) * smoothstep(line + 1.4, line, wpos.y) * 0.8);
	wet *= smoothstep(0.05, 0.5, mk.g);
	// barro siempre algo humedo
	wet = max(wet, mud_w * 0.5);
	float cavity = smoothstep(0.35, 0.65, dot(alb, vec3(0.33)));
	// costra de calcita blanca: en la franja de salpicadura sobre el agua y en coladas de goteo, solo cerca del agua
	float calc_line = smoothstep(line + 0.55, line + 0.3, wpos.y) * smoothstep(line - 0.1, line + 0.15, wpos.y);
	float calc = max(calc_line * smoothstep(0.5, 0.7, nz2), smoothstep(0.78, 0.9, streak) * smoothstep(line + 1.8, line + 0.4, wpos.y)) * smoothstep(0.25, 0.6, mk.g) * wall_w;
	calc *= 1.0 - shot;                       // el hormigon proyectado no forma costras de calcita
	alb = mix(alb, vec3(0.8, 0.78, 0.71) * (0.85 + 0.15 * nz), calc * 0.7);
	alb *= mix(1.0, 0.5 + 0.1 * cavity, wet * (1.0 - calc * 0.6));
	rough = mix(rough, 0.2, wet * 0.9);
	// humedad general (pedido 18-11): a -640 m el aire va saturado y el agua condensa. Muros con manchones
	// humedos que devuelven brillo a la lampara y charcos de poca agua en el piso (surcos de los equipos) que
	// reflejan las luminarias. Solo cambia rugosidad/color: no es agua jugable.
	float dmp_n = texture(noise_tex, wpos.xz * 0.06 + vec2(wpos.y * 0.05 + 0.17, 0.41)).r;
	float damp = smoothstep(0.48, 0.7, dmp_n) * wall_w * (1.0 - calc);
	damp *= 0.55 + 0.45 * smoothstep(2.4, 0.4, wpos.y);              // mas mojado abajo, donde escurre
	alb *= mix(1.0, 0.8, damp * 0.75);
	rough = mix(rough, 0.38 + 0.22 * nz2, damp * 0.85);
	float pn = texture(noise_tex, wpos.xz * 0.05 + vec2(0.53, 0.11)).r + (nz2 - 0.5) * 0.1;
	float fpud = smoothstep(0.67, 0.71, pn) * smoothstep(0.92, 0.98, n.y) * floor_w;
	float fwet = smoothstep(0.58, 0.67, pn) * floor_w * (1.0 - fpud);    // borde mojado alrededor del charco
	alb *= mix(1.0, 0.62, fwet * 0.8);
	alb *= mix(1.0, 0.45, fpud);
	rough = mix(rough, 0.35, fwet * 0.8);
	rough = mix(rough, 0.05, fpud);
	nn = normalize(mix(nn, n, fpud * 0.9));                          // el agua quieta queda plana
	wet = max(wet, max(damp * 0.6, max(fwet * 0.7, fpud)));
	// filtracion de agua: pelicula liquida que baja por el muro en hilos, con mancha de oxido alrededor
	float seep = 0.0;
	float stain = 0.0;
	float pud = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= seep_n) break;
		vec4 sp = seeps[i];
		float dd = length(wpos.xz - sp.xy);
		if (dd > sp.z * 1.6) continue;
		float core = 1.0 - smoothstep(sp.z * 0.3, sp.z, dd + (nz - 0.5) * 0.5);
		float below = smoothstep(sp.w + 0.3, sp.w - 0.7, wpos.y + (nz2 - 0.5) * 1.1 + (nz - 0.5) * 0.8);
		seep = max(seep, core * below);
		stain = max(stain, (1.0 - smoothstep(sp.z * 0.5, sp.z * 1.5, dd)) * smoothstep(sp.w + 0.8, sp.w - 0.8, wpos.y));
		pud = max(pud, 1.0 - smoothstep(sp.z * 0.25, sp.z * 0.9, dd + (nz2 - 0.5) * 0.6));
	}
	float liquid = 0.0;
	vec3 flow_n = vec3(0.0);
	if (seep + pud > 0.001) {
		float hu = (wpos.x + wpos.z) * 1.1 + nz * 1.6 + nz2 * 0.6;
		// hilos verticales que serpentean (no rectos) y se juntan hacia abajo
		float riv = smoothstep(0.38, 0.66, texture(noise_tex, vec2(hu + sin(wpos.y * 1.7 + nz * 6.0) * 0.12, wpos.y * 0.035)).r);
		float mv = texture(noise_tex, vec2(hu * 0.7, wpos.y * 0.5 + TIME * 0.32)).r;          // agua que baja
		float mv2 = texture(noise_tex, vec2(hu * 0.7 + 0.13, wpos.y * 0.5 + TIME * 0.32)).r;
		liquid = seep * wall_w * mix(0.55, 1.0, riv) + pud * floor_w * 0.9;
		liquid = clamp(liquid, 0.0, 1.0);
		flow_n = vec3(mv - mv2, mv - 0.5, mv2 - mv) * 0.9 * wall_w + vec3(mv - 0.5, 0.0, mv2 - 0.5) * 0.25 * floor_w;
		// costra ocre/oxido que deja el agua mineralizada alrededor de la filtracion
		alb = mix(alb, alb * vec3(1.12, 0.78, 0.52), stain * wall_w * 0.55);
		alb *= mix(1.0, 0.4, liquid);
		rough = mix(rough, 0.03, liquid);
		nn = normalize(nn + flow_n * liquid);
	}
	ALBEDO = alb;
	rough = mix(rough, 0.45, wire);
	METALLIC = wire * 0.6;
	ROUGHNESS = rough;
	SPECULAR = mix(mix(0.25, 0.5, wet), 0.75, liquid);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
