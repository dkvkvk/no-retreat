shader_type canvas_item;

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	COLOR = vec4(mix(ink.rgb * tint.rgb, flash_color.rgb, strength), ink.a * tint.a);
}
