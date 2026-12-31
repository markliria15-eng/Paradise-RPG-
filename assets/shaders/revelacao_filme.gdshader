shader_type canvas_item;
// Revelacao de filme (passo 7 do guia "7 passos floresta"; aprovado pelo dono em 2026-12-31).
// NAO tira cor (licao de 2026-12-29): a curva mexe so no brilho e a cor e reaplicada na mesma
// proporcao, entao a saturacao fica como esta. O que faz:
// - curva de filme com "ombro" (os claros nao estouram, descem macio) e contraste leve (+10%);
// - sombras levemente frias (azul bem fraco so nos escuros), claros neutros;
// - brilho leve em volta das luzes fortes (so na qualidade Alta);
// - cantos um pouco mais escuros e grao fino de pelicula.
// Fica num CanvasLayer logo acima do mundo e abaixo da interface (DayNightCycle._criar_revelacao).

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform float forca : hint_range(0.0, 1.0) = 1.0;          // 0 = igual ao original
uniform float contraste : hint_range(0.8, 1.4) = 1.10;
uniform float ombro : hint_range(0.0, 1.0) = 0.55;         // quanto os claros sao "segurados"
uniform vec3 sombra_fria : source_color = vec3(0.86, 0.93, 1.08); // multiplica so os escuros
uniform float vinheta : hint_range(0.0, 0.6) = 0.18;
uniform float grao : hint_range(0.0, 0.08) = 0.022;
uniform float bloom : hint_range(0.0, 0.6) = 0.0;          // 0 desliga (Media)
uniform float bloom_limiar : hint_range(0.5, 1.0) = 0.78;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// curva em S suave com ombro: contraste em volta do meio-tom e compressao dos claros
float curva(float x) {
	x = clamp((x - 0.5) * contraste + 0.5, 0.0, 1.0);
	float joelho = 0.72;
	if (x > joelho) {
		float t = (x - joelho) / (1.0 - joelho);
		x = joelho + (1.0 - joelho) * mix(t, 1.0 - (1.0 - t) * (1.0 - t), ombro);
	}
	return x;
}

float ruido(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 orig = texture(tela, SCREEN_UV).rgb;
	vec3 c = orig;
	if (bloom > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE * 6.0;
		vec3 soma = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7853982;
			vec3 v = texture(tela, SCREEN_UV + vec2(cos(a), sin(a)) * px).rgb;
			soma += v * smoothstep(bloom_limiar, 1.0, lum(v));
		}
		c += soma / 8.0 * bloom;
	}
	float l = lum(c);
	float l2 = curva(l);
	// mesma cor, so muda o brilho: a saturacao nao cai
	c = l > 0.0001 ? c * (l2 / l) : c;
	// sombras frias: pesa so abaixo do meio-tom
	float escuro = 1.0 - smoothstep(0.0, 0.5, l2);
	c *= mix(vec3(1.0), sombra_fria, escuro * 0.6);
	float d = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - vinheta * smoothstep(0.35, 0.85, d);
	c += (ruido(FRAGCOORD.xy + vec2(TIME * 61.0, TIME * 37.0)) - 0.5) * grao;
	COLOR = vec4(mix(orig, clamp(c, 0.0, 1.0), forca), 1.0);
}
