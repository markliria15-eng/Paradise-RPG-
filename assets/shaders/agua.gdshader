shader_type canvas_item;
// Agua viva: ondulacao (desloca a textura) e brilhos do sol que piscam e andam.
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform float brilho : hint_range(0.0, 1.0) = 1.0;
uniform float ondas = 1.0;
varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 desl = vec2(sin(mundo.y * 0.045 + TIME * 1.6), cos(mundo.x * 0.038 + TIME * 1.3)) * 1.5 * ondas;
	vec4 c = texture(TEXTURE, UV + desl * TEXTURE_PIXEL_SIZE);
	c.a *= COLOR.a;
	c.rgb *= 1.0 + 0.07 * sin(mundo.x * 0.021 + mundo.y * 0.016 + TIME * 1.2) * ondas;
	float s = texture(ruido, mundo * 0.0042 + vec2(TIME * 0.016, TIME * 0.011)).r
		* texture(ruido, mundo * 0.0057 - vec2(TIME * 0.013, -TIME * 0.018)).r;
	float faisca = smoothstep(0.33, 0.39, s) * brilho;
	c.rgb += vec3(0.92, 0.96, 1.0) * faisca * 0.6;
	COLOR = c;
}
