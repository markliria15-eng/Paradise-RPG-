// Chao embaixo da grama: verde-oliva escuro com manchas largas (terra e grama mais escura),
// para os vaos entre os tufos nao aparecerem como buracos.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 cor_a : source_color = vec4(0.29, 0.35, 0.12, 1.0); // #485818
uniform vec4 cor_b : source_color = vec4(0.33, 0.39, 0.15, 1.0); // #586828
uniform vec4 cor_terra : source_color = vec4(0.38, 0.33, 0.2, 1.0);
uniform float escala = 0.12;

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

void fragment() {
	vec2 p = pos_mundo.xz * escala;
	float n = ruido(p) * 0.6 + ruido(p * 3.0) * 0.3 + ruido(p * 9.0) * 0.1;
	vec3 c = mix(cor_a.rgb, cor_b.rgb, smoothstep(0.35, 0.7, n));
	float terra = smoothstep(0.74, 0.86, ruido(p * 1.7 + 7.0));
	c = mix(c, cor_terra.rgb, terra * 0.5);
	ALBEDO = c * 0.8;
	ROUGHNESS = 1.0;
}
