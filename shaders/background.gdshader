shader_type canvas_item;
// Soft animated-free gradient backdrop with two glow blobs and a vignette.

uniform vec4 top_color : source_color = vec4(0.169, 0.133, 0.400, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.071, 0.055, 0.200, 1.0);
uniform vec4 glow_left : source_color = vec4(0.486, 0.361, 1.000, 1.0);
uniform vec4 glow_right : source_color = vec4(0.180, 0.659, 1.000, 1.0);
uniform float glow_strength = 0.22;

float blob(vec2 p, vec2 c, float r) {
	vec2 d = p - c;
	return exp(-dot(d, d) / (r * r));
}

void fragment() {
	vec2 uv = UV;
	float aspect = 0.75;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.0, 1.0, uv.y));
	vec2 p = vec2(uv.x * aspect, uv.y);
	float g1 = blob(p, vec2(0.05 * aspect, 0.08), 0.42);
	float g2 = blob(p, vec2(0.98 * aspect, 0.94), 0.46);
	col += glow_left.rgb * g1 * glow_strength;
	col += glow_right.rgb * g2 * glow_strength * 0.75;
	vec2 v = uv - vec2(0.5);
	float vig = clamp(1.0 - dot(v, v) * 1.35, 0.0, 1.0);
	col *= mix(0.72, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
