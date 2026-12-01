shader_type canvas_item;
// Fondo de la mochila y de las notas: el mundo desenfocado, apagado y con niebla que se mueve lenta,
// mas espesa abajo, y una vineta oscura. amount = 0..1 (aparece y se va con un fundido).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D fog_noise : repeat_enable, filter_linear_mipmap;
uniform float amount = 1.0;
uniform float darken = 0.32;

void fragment() {
	vec2 uv = SCREEN_UV;
	float lod = 4.0 * amount;
	vec2 px = SCREEN_PIXEL_SIZE * 10.0 * amount;
	vec3 b = textureLod(screen_tex, uv, lod).rgb * 0.4;
	b += textureLod(screen_tex, uv + vec2(px.x, 0.0), lod).rgb * 0.15;
	b += textureLod(screen_tex, uv - vec2(px.x, 0.0), lod).rgb * 0.15;
	b += textureLod(screen_tex, uv + vec2(0.0, px.y), lod).rgb * 0.15;
	b += textureLod(screen_tex, uv - vec2(0.0, px.y), lod).rgb * 0.15;
	float lum = dot(b, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(b, vec3(lum) * vec3(1.0, 0.94, 0.86), 0.55) * darken;
	float f1 = texture(fog_noise, UV * vec2(1.4, 0.8) + vec2(TIME * 0.010, TIME * 0.003)).r;
	float f2 = texture(fog_noise, UV * vec2(2.9, 1.6) - vec2(TIME * 0.017, -TIME * 0.005)).r;
	float fog = smoothstep(0.38, 0.9, f1 * 0.6 + f2 * 0.4);
	float low = smoothstep(0.25, 1.0, UV.y);
	col += vec3(0.62, 0.6, 0.57) * fog * (0.05 + 0.14 * low);
	vec2 d = UV - 0.5;
	float v = smoothstep(0.95, 0.25, length(d * vec2(1.15, 1.0)));
	col *= mix(0.25, 1.0, v);
	vec3 orig = texture(screen_tex, uv).rgb;
	COLOR = vec4(mix(orig, col, amount), 1.0);
}
