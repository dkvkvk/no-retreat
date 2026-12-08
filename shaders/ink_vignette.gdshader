shader_type canvas_item;

uniform vec3 ink_color : source_color = vec3(0.035, 0.075, 0.074);
uniform float strength : hint_range(0.0, 1.0) = 0.44;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 d = abs(UV - vec2(0.5)) * vec2(1.45, 1.0);
	float fiber = grain(floor(UV * vec2(320.0, 240.0)));
	float edge = smoothstep(0.40, 0.86, length(d) + (fiber - 0.5) * 0.035);
	COLOR = vec4(ink_color, edge * strength);
}
