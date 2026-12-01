shader_type canvas_item;
// Filtro estilo PS2 "de buena resolucion": color de 18 bits con tramado fino (casi invisible),
// grano suave, vineta leve y tinte de dano. El 3D se dibuja a la resolucion real de la ventana.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float hurt = 0.0;
uniform float fear = 0.0;
const int B[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = (uv - 0.5) * fear * 0.012;
	vec3 c = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	float n = fract(sin(dot(FRAGCOORD.xy + TIME * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * 0.018 * (1.0 - smoothstep(0.0, 0.6, dot(c, vec3(0.33))));
	float v = smoothstep(1.05, 0.3, length(uv - 0.5));
	c *= mix(0.55, 1.0, v);
	ivec2 p = ivec2(FRAGCOORD.xy);
	float d = float(B[(p.x % 4) + (p.y % 4) * 4]) / 16.0 - 0.5;
	c = floor(c * 63.0 + 0.5 + d * 0.8) / 63.0;
	c = mix(c, vec3(0.45, 0.0, 0.0), clamp(hurt, 0.0, 1.0) * (1.0 - v * 0.75));
	COLOR = vec4(c, 1.0);
}
