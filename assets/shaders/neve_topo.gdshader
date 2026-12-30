shader_type canvas_item;
// Neve em cima de arvores, casas e objetos: pinta de branco a borda de cima do desenho
// (onde o pixel acima e transparente). Espessura em pixels do MUNDO.
uniform float cobertura : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor_neve : source_color = vec4(0.93, 0.96, 1.0, 1.0);
uniform float espessura = 16.0;
// Vento nas folhas (passo 5 do guia da floresta, 2026-12-30): so na vegetacao (balanco = 1).
// A base fica presa e a copa vai mais; uma rajada lenta + um balanco menor e mais rapido;
// cada planta comeca num momento diferente (fase pela posicao). Discreto: poucos pixels.
uniform float balanco = 0.0;
uniform vec2 vento = vec2(1.0, 0.0);   // direcao * forca (0..1), vem do clima
uniform float tempo_rajada = 0.0;     // relogio do clima (nao usa TIME para pausar junto com o jogo)
varying float escala_y;
varying float copa;
varying vec4 cor_vertice;

void vertex() {
	escala_y = max(length(MODEL_MATRIX[1].xy), 0.0001);
	copa = 0.0;
	cor_vertice = COLOR;
	if (balanco > 0.0) {
		float escala_x = max(length(MODEL_MATRIX[0].xy), 0.0001);
		vec2 origem = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
		float fase = dot(origem, vec2(0.0131, 0.0217));
		float forca = clamp(length(vento), 0.0, 1.0);
		float topo = 1.0 - UV.y;          // 1 no topo do desenho, 0 no pe
		float peso = topo * topo;
		float rajada = sin(tempo_rajada * 0.85 + fase) * 0.65 + sin(tempo_rajada * 2.1 + fase * 1.7) * 0.25;
		// inclinacao pelo vento + balanco; em pixels do MUNDO (divide pela escala do sprite)
		float px = (vento.x * 2.2 + rajada * (0.9 + forca * 2.4)) * balanco * peso;
		VERTEX.x += px / escala_x;
		copa = topo;
	}
}

void fragment() {
	vec4 c = COLOR;
	if (balanco > 0.0 && copa > 0.45) {
		// tremor pequeno das folhas: a copa ondula meio pixel, uma onda descendo pela folhagem
		float forca = clamp(length(vento), 0.0, 1.0);
		float onda = sin(tempo_rajada * 3.3 + UV.y * 22.0 + UV.x * 7.0) * (0.25 + forca * 0.45) * (copa - 0.45);
		vec2 uv2 = UV + vec2(onda * TEXTURE_PIXEL_SIZE.x, 0.0);
		c = texture(TEXTURE, uv2) * cor_vertice;
	}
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
