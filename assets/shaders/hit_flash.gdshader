shader_type canvas_item;

// Flash de golpe: pinta o desenho de uma cor (branco) mantendo a silhueta. Usado pelo HitFeedback.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 c = COLOR; // no Godot 4, COLOR ja vem com a textura e o modulate
	COLOR = vec4(mix(c.rgb, flash_color.rgb, flash), c.a);
}
