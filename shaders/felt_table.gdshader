shader_type canvas_item;

uniform vec3 center_color : source_color = vec3(0.12, 0.44, 0.24);
uniform vec3 edge_color : source_color = vec3(0.02, 0.10, 0.05);
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.0, 0.9);
	float dist = clamp(length(d) * 1.45, 0.0, 1.0);
	vec3 base = mix(center_color, edge_color, smoothstep(0.0, 1.0, dist));
	float n = hash12(floor(FRAGCOORD.xy)) - 0.5;
	COLOR = vec4(base + vec3(n * grain_strength), 1.0);
}
