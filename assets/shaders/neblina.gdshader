shader_type canvas_item;
// Neblina: duas camadas de ruido rolando devagar, presas ao MUNDO (a camera passa por elas).
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform float densidade : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor : source_color = vec4(0.86, 0.89, 0.93, 1.0);
uniform vec2 vento = vec2(22.0, 6.0);
uniform float escala = 0.0012;
uniform bool detalhe = true;
varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = mundo * escala;
	float n = texture(ruido, p + TIME * vento * escala * 0.6).r;
	if (detalhe) {
		float b = texture(ruido, p * 2.3 - TIME * vento.yx * escala * 1.1 + vec2(0.37, 0.11)).r;
		n = n * 0.62 + b * 0.38;
	}
	float alfa = clamp(densidade * 0.5 + (n - 0.45) * densidade * 1.5, 0.0, 0.9);
	COLOR = vec4(cor.rgb, alfa * step(0.002, densidade));
}
