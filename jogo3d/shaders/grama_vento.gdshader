// Grama do Paradise 3D: tufos low-poly com vento no vertice.
// A base fica presa no chao (UV.y = 0) e a ponta mexe (UV.y = 1).
// Movimento = rajada lenta que atravessa o campo + tremor pequeno,
// com fase diferente por tufo (pela posicao de cada tufo no mundo).
// Cores medidas no Vale Selvagem: #485818 (base/sombra), #586828, #687828 (ponta).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 cor_base : source_color = vec4(0.30, 0.36, 0.13, 1.0);  // perto de #485818, igual ao chao
uniform vec4 cor_meio : source_color = vec4(0.37, 0.43, 0.19, 1.0);  // perto de #586828
uniform vec4 cor_ponta : source_color = vec4(0.45, 0.51, 0.21, 1.0); // ponta: na tela vira ~#687828
uniform float forca_vento = 0.22;     // quanto a ponta deita (metros por metro de altura)
uniform float velocidade_rajada = 0.55;
uniform float escala_rajada = 0.09;   // tamanho das ondas de rajada no campo
uniform vec2 direcao_vento = vec2(0.8, 0.35);
uniform float tremor = 0.045;
uniform float escurecer_base = 0.82;  // "oclusao" falsa no pe do tufo (o celular nao tem SSAO)
// Empurrao pelo heroi (para o trigal e a grama abrirem quando ele passa)
uniform vec3 pos_heroi = vec3(0.0, -100.0, 0.0);
uniform float raio_empurrao = 0.9;

varying float altura;
varying vec3 cor_tufo;

void vertex() {
	altura = UV.y;
	vec3 origem = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float fase = fract(sin(dot(origem.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.2831;
	vec2 dir = normalize(direcao_vento);
	// rajada: onda larga e lenta que corre na direcao do vento
	float onda = sin(dot(origem.xz, dir) * escala_rajada * 6.2831 - TIME * velocidade_rajada * 2.0);
	float rajada = 0.55 + 0.45 * onda;
	// tremor: rapido e pequeno, fase propria do tufo
	float tre = sin(TIME * 3.1 + fase) * 0.6 + sin(TIME * 4.7 + fase * 1.7) * 0.4;
	float h2 = altura * altura; // a curva: quase nada no pe, muito na ponta
	vec2 desloc = dir * (rajada * forca_vento + tre * tremor) * h2;
	// empurrao do heroi
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dh = mundo.xz - pos_heroi.xz;
	float dist = length(dh);
	float emp = (1.0 - smoothstep(0.0, raio_empurrao, dist)) * h2;
	if (dist > 0.001) {
		desloc += normalize(dh) * emp * 0.45;
	}
	// deslocamento em espaco de mundo convertido para o local do tufo
	vec3 desloc_mundo = vec3(desloc.x, -length(desloc) * 0.35, desloc.y);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * desloc_mundo);
	cor_tufo = COLOR.rgb;
	// normal virada para cima: a grama acende como um tapete, sem faces pretas
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	vec3 c = mix(cor_base.rgb, cor_meio.rgb, smoothstep(0.0, 0.55, altura));
	c = mix(c, cor_ponta.rgb, smoothstep(0.5, 1.0, altura));
	c *= cor_tufo; // variacao por tufo (vem do MultiMesh)
	c *= mix(escurecer_base, 1.0, smoothstep(0.0, 0.45, altura));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.18, 0.2, 0.06) * altura; // luz atravessando a folha
}
