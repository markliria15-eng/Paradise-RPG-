shader_type canvas_item;
render_mode blend_add;
// Raios de sol diagonais (god rays). Faixas presas ao mundo, mexendo devagar.
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform float forca : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform vec2 direcao = vec2(0.5, 0.866);
uniform float largura = 0.0028;
varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 d = normalize(direcao);
	vec2 n = vec2(-d.y, d.x);
	float atravessa = dot(mundo, n) * largura;
	float ao_longo = dot(mundo, d) * 0.0007;
	float faixa = texture(ruido, vec2(atravessa + TIME * 0.006, 0.31)).r;
	faixa = smoothstep(0.5, 0.7, faixa);
	float variacao = texture(ruido, vec2(atravessa * 0.37 + 0.5, ao_longo - TIME * 0.015)).r;
	float alfa = faixa * (0.35 + 0.9 * variacao) * forca * mix(1.0, 0.35, SCREEN_UV.y);
	COLOR = vec4(cor.rgb * alfa * 0.9, alfa * 0.9);
}
