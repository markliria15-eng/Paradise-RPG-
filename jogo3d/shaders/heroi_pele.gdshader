// Material do heroi do Tripo. Igual ao material do GLB, com duas mudancas:
// 1) sem o mapa de relevo (normal map), que dividia o rosto em duas metades;
// 2) o que nao e metal (pele, cabelo, pano, couro) fica fosco: a textura de rugosidade
//    do Tripo deixava o nariz e o pescoco com brilho de plastico. O metal da armadura continua igual.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D textura_cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D textura_metal_rugosidade : hint_default_white, filter_linear_mipmap, repeat_enable; // G = rugosidade, B = metal (padrao glTF)
uniform float fosco_minimo = 0.72;   // rugosidade minima do que nao e metal
uniform float especular = 0.3;

void fragment() {
	vec4 cor = texture(textura_cor, UV);
	vec4 mr = texture(textura_metal_rugosidade, UV);
	float metal = mr.b;
	float rug = mr.g;
	float nao_metal = 1.0 - smoothstep(0.3, 0.6, metal);
	ALBEDO = cor.rgb;
	METALLIC = metal;
	ROUGHNESS = mix(rug, max(rug, fosco_minimo), nao_metal);
	SPECULAR = especular;
}
