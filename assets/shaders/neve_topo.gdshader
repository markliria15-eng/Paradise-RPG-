shader_type canvas_item;
// Neve em cima de arvores, casas e objetos: pinta de branco a borda de cima do desenho
// (onde o pixel acima e transparente). Espessura em pixels do MUNDO.
uniform float cobertura : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor_neve : source_color = vec4(0.93, 0.96, 1.0, 1.0);
uniform float espessura = 16.0;
varying float escala_y;

void vertex() {
	escala_y = max(length(MODEL_MATRIX[1].xy), 0.0001);
}

void fragment() {
	vec4 c = COLOR;
	if (cobertura > 0.005) {
		// geada leve no objeto inteiro
		float l0 = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		c.rgb = mix(c.rgb, cor_neve.rgb * (0.7 + 0.4 * l0), 0.14 * cobertura);
	}
	if (cobertura > 0.005 && c.a > 0.5) {
		float passo = espessura * cobertura / escala_y * TEXTURE_PIXEL_SIZE.y;
		float acima = min(min(texture(TEXTURE, UV - vec2(0.0, passo * 0.34)).a,
			texture(TEXTURE, UV - vec2(0.0, passo * 0.67)).a), texture(TEXTURE, UV - vec2(0.0, passo)).a);
		float m = 1.0 - step(0.35, acima);
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		c.rgb = mix(c.rgb, cor_neve.rgb * (0.86 + 0.2 * lum), m);
	}
	COLOR = c;
}
