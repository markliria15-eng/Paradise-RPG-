// Calcamento da praca em aneis de pedra (mosaico circular), cinzas quentes do Vale Selvagem:
// #685858, #786868, #887878, #585848. Rejunte escuro entre as pedras.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 pedra_a : source_color = vec4(0.408, 0.345, 0.345, 1.0); // #685858
uniform vec4 pedra_b : source_color = vec4(0.471, 0.408, 0.408, 1.0); // #786868
uniform vec4 pedra_c : source_color = vec4(0.533, 0.471, 0.471, 1.0); // #887878
uniform vec4 pedra_d : source_color = vec4(0.345, 0.345, 0.282, 1.0); // #585848
uniform vec4 rejunte : source_color = vec4(0.2, 0.18, 0.16, 1.0);
uniform float largura_anel = 0.55;

varying vec3 pos_local;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	pos_local = VERTEX;
}

void fragment() {
	vec2 p = pos_local.xz;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float anel = floor(r / largura_anel);
	float fr = fract(r / largura_anel);
	// numero de pedras no anel cresce com o raio (pedras de tamanho parecido)
	float n = max(6.0, floor((anel + 0.5) * largura_anel * 6.2831 / 0.6));
	float desloca = hash2(vec2(anel, 3.0));
	float s = (ang / 6.2831 + 0.5) * n + desloca;
	float id_pedra = floor(s);
	float fs = fract(s);
	float h = hash2(vec2(anel, id_pedra));
	vec3 c = h < 0.25 ? pedra_a.rgb : (h < 0.55 ? pedra_b.rgb : (h < 0.85 ? pedra_c.rgb : pedra_d.rgb));
	// abaulado da pedra (meio mais claro, borda mais escura)
	float borda = min(min(fr, 1.0 - fr), min(fs, 1.0 - fs) * 0.6);
	c *= 0.82 + 0.25 * smoothstep(0.0, 0.25, borda);
	float junta = smoothstep(0.03, 0.07, borda);
	c = mix(rejunte.rgb, c, junta);
	// centro: roseta
	if (r < largura_anel) {
		c = mix(pedra_c.rgb, pedra_a.rgb, smoothstep(0.1, 0.5, r));
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
