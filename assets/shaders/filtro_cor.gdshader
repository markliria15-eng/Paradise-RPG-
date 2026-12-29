shader_type canvas_item;
// Filtro de cor do mundo. Fica num CanvasLayer logo acima do mundo e abaixo da interface (DayNightCycle.anexar).
// 2026-12-29 "Natural com contraste" (escolhido pelo dono): a arte base e muito saturada e infantil;
// tira mais cor dos verdes e do rosa/magenta (flores), puxa o verde para oliva, sobe o contraste,
// luz quente e sombra fria, vinheta mais forte. A interface nao passa por aqui.

uniform sampler2D tela : hint_screen_texture, filter_nearest;
uniform float saturacao : hint_range(0.0, 1.5) = 0.62;
uniform float fator_verde : hint_range(0.0, 1.5) = 0.75;   // multiplica a saturacao dos verdes
uniform float fator_rosa : hint_range(0.0, 1.5) = 0.45;    // multiplica a saturacao de rosa/magenta forte
uniform float puxar_oliva : hint_range(0.0, 0.5) = 0.2;    // gira o verde em direcao ao amarelo
uniform float contraste : hint_range(0.5, 1.6) = 1.22;
uniform float gama : hint_range(0.6, 1.6) = 1.12;
uniform vec3 tinta_luz : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 tinta_sombra : source_color = vec3(0.02, 0.03, 0.06);
uniform float vinheta : hint_range(0.0, 1.0) = 0.36;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec3 c = texture(tela, SCREEN_UV).rgb;
	vec3 hsv = rgb2hsv(c);
	float graus = hsv.x * 360.0;
	float k = saturacao;
	float e_verde = smoothstep(55.0, 70.0, graus) * (1.0 - smoothstep(165.0, 180.0, graus));
	float e_rosa = clamp(smoothstep(270.0, 290.0, graus) + 1.0 - smoothstep(10.0, 25.0, graus), 0.0, 1.0) * step(0.35, hsv.y);
	k *= mix(1.0, fator_verde, e_verde);
	k *= mix(1.0, fator_rosa, e_rosa);
	// verde -> oliva (folha de verdade nao e verde-limao)
	float faixa = smoothstep(80.0, 95.0, graus) * (1.0 - smoothstep(150.0, 165.0, graus));
	graus -= (graus - 80.0) * puxar_oliva * faixa;
	hsv.x = graus / 360.0;
	hsv.y = clamp(hsv.y * k, 0.0, 1.0);
	c = hsv2rgb(hsv);
	c = pow(max(c, vec3(0.0)), vec3(gama));
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = (c - 0.45) * contraste + 0.45;
	c = c * tinta_luz + tinta_sombra * (1.0 - l);
	float d = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - vinheta * smoothstep(0.28, 0.78, d);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
