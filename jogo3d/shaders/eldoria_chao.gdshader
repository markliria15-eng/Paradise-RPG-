// Chao da Eldoria 3D pintado pela mascara lida do minimapa do 2D (Mapa2DDados.textura_mascara):
// R = rua de pedra, G = terra, B = agua (descartada: a agua e um plano embaixo), A = grama.
// Verde-oliva escuro e calmo na grama, calcamento em cinza quente, terra batida marrom natural.
// Roda no Compatibility (celular): so uma textura e ruido por conta.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D mascara : filter_linear, repeat_disable;
uniform vec2 tamanho_mundo = vec2(200.0, 160.0); // metros

uniform vec4 grama_a : source_color = vec4(0.29, 0.35, 0.12, 1.0); // #485818
uniform vec4 grama_b : source_color = vec4(0.33, 0.39, 0.15, 1.0); // #586828
uniform vec4 pedra_a : source_color = vec4(0.37, 0.34, 0.31, 1.0); // cinza quente
uniform vec4 pedra_b : source_color = vec4(0.42, 0.38, 0.34, 1.0);
uniform vec4 pedra_c : source_color = vec4(0.32, 0.30, 0.27, 1.0);
uniform vec4 rejunte : source_color = vec4(0.24, 0.22, 0.19, 1.0);
uniform vec4 terra_a : source_color = vec4(0.40, 0.31, 0.20, 1.0); // terra batida
uniform vec4 terra_b : source_color = vec4(0.47, 0.37, 0.24, 1.0);
uniform vec4 terra_molhada : source_color = vec4(0.24, 0.22, 0.15, 1.0);
uniform float tamanho_pedra = 0.62;

varying vec3 pos_mundo;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 calcamento(vec2 p) {
	// pedras retangulares em fiadas desencontradas, com tamanho e cor variando
	vec2 q = p / tamanho_pedra;
	q.x *= 0.78;
	float fiada = floor(q.y);
	q.x += hash2(vec2(fiada, 7.0)) * 0.9 + fiada * 0.5;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float h = hash2(id);
	vec3 c = h < 0.35 ? pedra_a.rgb : (h < 0.75 ? pedra_b.rgb : pedra_c.rgb);
	float borda = min(min(f.x, 1.0 - f.x) * 1.3, min(f.y, 1.0 - f.y));
	c *= 0.9 + 0.14 * smoothstep(0.0, 0.3, borda);          // abaulado
	c *= 0.92 + 0.12 * ruido(p * 3.0);                       // desgaste
	return mix(rejunte.rgb, c, smoothstep(0.02, 0.06, borda));
}

void fragment() {
	vec2 p = pos_mundo.xz;
	// borda organica: desloca a leitura da mascara com ruido (~25 cm)
	vec2 desl = vec2(ruido(p * 1.7), ruido(p * 1.7 + 13.0)) - 0.5;
	vec2 uv = (p + desl * 0.5) / tamanho_mundo;
	// media de 5 leituras (~0,5 m): some com os fiapos de musgo/grama que o minimapa tem no calcamento
	vec2 o = vec2(0.45) / tamanho_mundo;
	vec4 m = texture(mascara, uv) * 0.2 + texture(mascara, uv + vec2(o.x, 0.0)) * 0.2 + texture(mascara, uv - vec2(o.x, 0.0)) * 0.2
		+ texture(mascara, uv + vec2(0.0, o.y)) * 0.2 + texture(mascara, uv - vec2(0.0, o.y)) * 0.2;
	// pesos mais "decididos": tira os fiapos de grama do minimapa no meio da rua
	m = m * m * m;
	float soma = max(m.r + m.g + m.b + m.a, 0.001);
	m /= soma;
	if (m.b > 0.5) {
		discard; // agua: aparece o plano de agua por baixo
	}
	// grama (chao embaixo dos tufos)
	float n = ruido(p * 0.12) * 0.6 + ruido(p * 0.36) * 0.3 + ruido(p * 1.1) * 0.1;
	vec3 grama = mix(grama_a.rgb, grama_b.rgb, smoothstep(0.35, 0.7, n)) * 0.8;
	// terra batida
	float nt = ruido(p * 0.8) * 0.7 + ruido(p * 4.0) * 0.3;
	vec3 terra = mix(terra_a.rgb, terra_b.rgb, nt) * (0.9 + 0.15 * ruido(p * 11.0));
	vec3 pedra = calcamento(p);
	float w_grama = m.a;
	float w_pedra = m.r;
	float w_terra = m.g;
	// transicao: entre rua e grama aparece um pouco de terra pisada
	float transicao = 4.0 * w_grama * (w_pedra + w_terra);
	vec3 c = grama * w_grama + pedra * w_pedra + terra * w_terra;
	c = mix(c, terra * 0.85, clamp(transicao, 0.0, 1.0) * 0.6);
	// margem molhada perto da agua
	c = mix(c, terra_molhada.rgb, smoothstep(0.1, 0.45, m.b));
	ALBEDO = c;
	ROUGHNESS = mix(1.0, 0.85, w_pedra);
}
