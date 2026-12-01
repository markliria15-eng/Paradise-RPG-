shader_type canvas_item;
// Neve acumulando no chao (Clima). Ruido em coordenadas do mundo: a neve nao "anda" com a camera.
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform float cobertura : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor_neve : source_color = vec4(0.92, 0.95, 1.0, 1.0);
uniform float escala = 0.0016;
varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	if (cobertura > 0.005) {
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		float n = texture(ruido, mundo * escala).r * 0.6 + texture(ruido, mundo * escala * 3.7).r * 0.28 + texture(ruido, mundo * escala * 11.0).r * 0.12;
		float limiar = 1.0 - cobertura * 1.2;
		float m = smoothstep(limiar - 0.025, limiar + 0.025, n + lum * 0.07);
		vec3 neve = cor_neve.rgb * (0.74 + 0.42 * lum);
		c.rgb = mix(c.rgb, neve, m);
	}
	COLOR = c;
}
