shader_type canvas_item;

// Magia base (um efeito, varios elementos): ruido rolando com TIME em coordenadas polares (gira e sobe),
// distorcao, brilho nas bordas e silhueta em disco/anel. Cor, velocidade e forma vem do MagiaPreset.
uniform sampler2D ruido : repeat_enable, filter_nearest;
uniform vec4 cor : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 cor_borda : source_color = vec4(1.0, 0.9, 0.4, 1.0);
uniform float velocidade = 1.0;      // o ruido corre para fora (+) ou para dentro (-)
uniform float rotacao = 0.3;         // giro do ruido (voltas por segundo)
uniform float torcao = 0.6;          // quanto o ruido se enrola em espiral
uniform float distorcao = 0.2;       // quanto um segundo ruido entorta o primeiro
uniform vec2 escala_ruido = vec2(2.0, 1.0);
uniform float limiar = 0.45;         // acima disto aparece; mais alto = mais "rasgado"
uniform float largura_borda = 0.12;  // faixa clara em volta das partes visiveis
uniform float brilho = 1.4;
uniform float raio_interno = 0.0;    // 0 = disco cheio; 0.5 = anel
uniform float progresso = 1.0;       // 0..1: explosao crescendo (o efeito "abre" do centro)
uniform float sumir = 0.0;           // 0..1: some (o limiar sobe e tudo se desfaz)
uniform float pixels = 64.0;         // resolucao do efeito (pixel art); 0 = liso
uniform int forma = 0;               // 0 = disco/anel (explosao, aura); 1 = tornado (funil que gira)

void fragment() {
	vec2 uv = UV;
	if (pixels > 0.0) {
		uv = (floor(uv * pixels) + 0.5) / pixels;
	}
	vec2 p = uv * 2.0 - 1.0;
	vec2 coord;
	float fora;
	float centro;
	if (forma == 1) {
		// funil: fino embaixo, largo em cima; o ruido gira em volta da coluna e sobe
		float alto = (1.0 - p.y) * 0.5;                       // 0 embaixo, 1 em cima
		float largura = mix(0.22, 1.0, pow(alto, 0.8)) * max(progresso, 0.001);
		float x = p.x / largura;
		coord = vec2(x * 0.5 + TIME * rotacao + alto * torcao, alto * escala_ruido.y * 2.0 - TIME * velocidade);
		fora = (1.0 - smoothstep(0.55, 1.0, abs(x))) * smoothstep(0.0, 0.12, alto) * (1.0 - smoothstep(0.85, 1.0, alto));
		centro = 1.0 - abs(x);
	} else {
		float r = length(p) / max(progresso, 0.001);
		float a = atan(p.y, p.x) / 6.2831853 + 0.5;
		coord = vec2(a * escala_ruido.x + TIME * rotacao + r * torcao, r * escala_ruido.y - TIME * velocidade);
		fora = 1.0 - smoothstep(0.55, 1.0, r);
		fora *= raio_interno > 0.0 ? smoothstep(raio_interno - 0.15, raio_interno + 0.12, r) : 1.0;
		centro = 1.0 - r;
	}
	vec2 torto = (texture(ruido, coord * vec2(1.0, 0.5) + vec2(0.0, TIME * 0.21)).rg - 0.5) * distorcao;
	float n = texture(ruido, coord + torto).r;
	float v = n * fora + centro * fora * 0.35;
	float corte = limiar + sumir * (1.0 - limiar);
	// 4 faixas de cor (pixel art): contorno escuro, cor, cor viva e nucleo quente/brilhante na borda clara
	float aparece = step(corte, v);
	float meio = step(corte + largura_borda * 0.5, v);
	float quente = step(corte + largura_borda * 2.2, v);
	vec3 c = cor.rgb * 0.45;
	c = mix(c, cor.rgb, meio);
	c = mix(c, mix(cor.rgb, cor_borda.rgb, 0.65) * brilho, quente);
	float alfa = aparece * mix(0.75, 1.0, meio);
	COLOR = vec4(c, alfa * cor.a * COLOR.a);
}
