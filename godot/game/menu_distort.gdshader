shader_type canvas_item;
// (23-11) Fondo del menu: la galeria se ve como a traves de un lente sucio y con el aire caliente de la mina.
// Distorsion de barril, ondulacion lenta, aberracion cromatica, desenfoque hacia los bordes y halo de las luces.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 duv = 0.5 + c * (1.0 - 0.09 * r2 * strength);
	duv += vec2(sin(uv.y * 9.0 + TIME * 0.7), cos(uv.x * 7.0 + TIME * 0.5)) * 0.0022 * strength;
	float lod = smoothstep(0.03, 0.3, r2) * 3.2 * strength;
	vec2 ca = c * 0.006 * strength;
	vec3 col;
	col.r = textureLod(screen, duv + ca, lod).r;
	col.g = textureLod(screen, duv, lod).g;
	col.b = textureLod(screen, duv - ca, lod).b;
	vec3 glow = textureLod(screen, duv, 4.5).rgb;
	col += max(glow - 0.25, 0.0) * 0.9 * strength;
	col *= 1.0 - r2 * 0.9;
	COLOR = vec4(col, 1.0);
}
