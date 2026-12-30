// Rio do Paradise 3D. Cores do Vale Selvagem: fundo #082848, reflexos #183858 / #284868,
// espuma branca na beirada. Funciona no Compatibility (celular): sem textura de tela nem profundidade.
// UV.x = metros ao longo do rio, UV.y = 0 numa margem e 1 na outra.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

uniform vec4 cor_fundo : source_color = vec4(0.031, 0.157, 0.282, 1.0);   // #082848
uniform vec4 cor_raso : source_color = vec4(0.094, 0.22, 0.345, 1.0);     // #183858
uniform vec4 cor_reflexo : source_color = vec4(0.157, 0.282, 0.408, 1.0); // #284868
uniform vec4 cor_espuma : source_color = vec4(0.86, 0.9, 0.92, 1.0);
uniform float correnteza = 0.6;      // metros por segundo
uniform float altura_onda = 0.028;
uniform float largura_espuma = 0.06;
uniform float brilho = 0.55;        // a luz do ceu clareia demais a agua: escurece para chegar no #082848 da tela

varying vec2 uv_rio;
varying vec3 pos_mundo;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), u.x), u.y);
}

float ondas(vec2 p, float t) {
	return sin(p.x * 1.3 - t * 1.6 + sin(p.y * 2.1) * 0.8) * 0.5
		+ sin(p.x * 2.7 + p.y * 1.9 - t * 2.3) * 0.3
		+ sin(p.y * 3.3 - p.x * 0.7 - t * 1.1) * 0.2;
}

void vertex() {
	uv_rio = UV;
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float borda = smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y); // margem nao sobe
	VERTEX.y += ondas(pos_mundo.xz, TIME) * altura_onda * borda;
}

void fragment() {
	float t = TIME;
	vec2 fluxo = vec2(uv_rio.x - t * correnteza, uv_rio.y * 4.0);
	// fundo: mais escuro no meio (mais fundo), mais claro perto das margens
	float meio = 1.0 - abs(uv_rio.y - 0.5) * 2.0;
	vec3 c = mix(cor_raso.rgb, cor_fundo.rgb, smoothstep(0.0, 0.7, meio));
	// manchas de correnteza descendo o rio
	float n = ruido(fluxo * vec2(0.6, 0.9)) * 0.6 + ruido(fluxo * vec2(1.7, 2.3) + 5.0) * 0.4;
	c = mix(c, cor_reflexo.rgb, smoothstep(0.55, 0.85, n) * 0.55);
	// riscos de brilho (reflexo do ceu nas cristas)
	float risco = smoothstep(0.82, 0.95, ruido(fluxo * vec2(0.9, 6.0) + vec2(0.0, t * 0.3)));
	c += vec3(0.16, 0.2, 0.24) * risco * 0.6;
	// espuma: na margem, com borda recortada que corre junto
	float dist_margem = min(uv_rio.y, 1.0 - uv_rio.y);
	float recorte = ruido(vec2(uv_rio.x * 2.5 - t * correnteza * 1.2, uv_rio.y * 9.0)) * 0.07;
	float espuma = 1.0 - smoothstep(largura_espuma * 0.4, largura_espuma + recorte, dist_margem);
	espuma *= 0.55 + 0.45 * smoothstep(0.25, 0.6, ruido(vec2(uv_rio.x * 0.8 - t * correnteza, 3.0)));
	espuma = max(espuma, smoothstep(0.88, 0.96, n) * 0.4 * (1.0 - meio * 0.6));
	c *= brilho;
	c = mix(c, cor_espuma.rgb * 0.8, clamp(espuma, 0.0, 1.0) * 0.75);
	// normal das ondas (o sol brilha nelas)
	float e = 0.15;
	float h0 = ondas(pos_mundo.xz, t);
	float hx = ondas(pos_mundo.xz + vec2(e, 0.0), t);
	float hz = ondas(pos_mundo.xz + vec2(0.0, e), t);
	vec3 nm = normalize(vec3(-(hx - h0) / e * 0.18, 1.0, -(hz - h0) / e * 0.18));
	NORMAL = (VIEW_MATRIX * vec4(nm, 0.0)).xyz;
	ALBEDO = c;
	ROUGHNESS = mix(0.12, 0.8, espuma);
	SPECULAR = 0.35;
	METALLIC = 0.0;
}
