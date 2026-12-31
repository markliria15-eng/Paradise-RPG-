shader_type canvas_item;
// Sombra de cenario (scripts/atmosfera.gd): canal R = contato no pe, canal G = copa projetada.
// Cor fria unica para todas; forca_copa cai a noite (sem sol, sem sombra projetada).
uniform vec4 cor : source_color = vec4(0.07, 0.09, 0.19, 1.0);
uniform float forca_contato = 0.58;
uniform float forca_copa = 0.35;
varying float transparencia;
void vertex() {
	transparencia = COLOR.a;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float a = max(t.r * forca_contato, t.g * forca_copa);
	COLOR = vec4(cor.rgb, a * transparencia);
}
