// Copa das arvores com vento: o balanco cresce com a altura acima do tronco.
// Cores do Vale Selvagem: copas #283808 / #384818, sombra #182818.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 cor_folha : source_color = vec4(0.2, 0.26, 0.1, 1.0);   // #384818
uniform vec4 cor_sombra : source_color = vec4(0.157, 0.22, 0.031, 1.0);  // #283808
uniform vec4 cor_luz : source_color = vec4(0.345, 0.408, 0.157, 1.0);    // #586828
uniform float altura_base = 1.4;   // abaixo disso nao mexe (tronco)
uniform float forca = 0.07;
uniform float velocidade = 0.9;
uniform vec2 direcao_vento = vec2(0.8, 0.35);
// Copa "abre" (pontilhado) quando esta entre a camera e o heroi, para ele nunca sumir.
uniform vec3 pos_heroi = vec3(0.0, -100.0, 0.0);
uniform float raio_abrir = 1.3;

varying vec3 normal_mundo;
varying float ruido;
varying vec3 pos_mundo;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	vec3 origem = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fase = hash3(floor(origem * 3.0)) * 6.2831;
	float h = max(mundo.y - origem.y - altura_base, 0.0);
	vec2 dir = normalize(direcao_vento);
	float balanco = sin(TIME * velocidade + fase) * 0.7 + sin(TIME * velocidade * 2.3 + fase * 1.3) * 0.3;
	float folhinha = sin(TIME * 5.0 + dot(mundo, vec3(3.1, 2.7, 4.3))) * 0.025; // folhas tremendo
	vec2 d = dir * (balanco * forca * h + 0.04 * h);
	vec3 dm = vec3(d.x, 0.0, d.y) + NORMAL * folhinha;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * dm;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ruido = hash3(floor(mundo * 2.5));
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// leva o ponto da copa ate a altura do heroi pela linha de visao da camera
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 raio = normalize(pos_mundo - cam);
	float subir = (pos_mundo.y - (pos_heroi.y + 0.9)) / max(-raio.y, 0.05);
	vec3 no_chao = pos_mundo + raio * subir;
	float d = length(no_chao.xz - pos_heroi.xz);
	float abrir = (1.0 - smoothstep(raio_abrir * 0.6, raio_abrir, d)) * step(0.0, subir);
	// pontilhado 4x4 (Bayer): some sem transparencia, barato no celular
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	int idx = f.x + f.y * 4;
	float bayer = float((idx * 7 + (idx / 4) * 3) % 16) / 16.0;
	if (abrir * 0.85 > bayer) {
		discard;
	}
	float cima = clamp(normal_mundo.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 c = mix(cor_sombra.rgb, cor_folha.rgb, smoothstep(0.2, 0.7, cima));
	c = mix(c, cor_luz.rgb, smoothstep(0.8, 1.0, cima) * 0.35);
	c *= 0.9 + ruido * 0.2; // manchas de folhagem pintada
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.12, 0.14, 0.04);
}
