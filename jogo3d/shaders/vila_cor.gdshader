// Casas, moinho, carroca e cercas da vila: cor por vertice (uma malha por peca) e,
// como nas copas, o trecho que fica entre a camera e o heroi "abre" em pontilhado.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 pos_heroi = vec3(0.0, -100.0, 0.0);
uniform float raio_abrir = 1.6;
uniform float rugosidade = 0.9;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 raio = normalize(pos_mundo - cam);
	float subir = (pos_mundo.y - (pos_heroi.y + 0.9)) / max(-raio.y, 0.05);
	vec3 no_chao = pos_mundo + raio * subir;
	float d = length(no_chao.xz - pos_heroi.xz);
	// so abre o que esta mais perto da camera que o heroi (na frente dele)
	float na_frente = step(0.3, subir) * step(0.0, dot(pos_mundo.xz - pos_heroi.xz, cam.xz - pos_heroi.xz));
	float abrir = (1.0 - smoothstep(raio_abrir * 0.6, raio_abrir, d)) * na_frente;
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	int idx = f.x + f.y * 4;
	float bayer = float((idx * 7 + (idx / 4) * 3) % 16) / 16.0;
	if (abrir * 0.85 > bayer) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = rugosidade;
}
