shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float k = smoothstep(0.30, 0.62, SCREEN_UV.y);
	c = mix(vec3(luma), c, mix(1.05, 1.32, k));
	c = (c - 0.5) * mix(1.03, 1.24, k) + 0.5;
	// cool shadows, warm highlights in the lower frame
	c += (vec3(-0.015, 0.0, 0.05) * (1.0 - luma) + vec3(0.04, 0.015, -0.03) * luma * luma) * k;
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 1.2);
	float v = smoothstep(0.38, 0.95, length(q));
	c *= 1.0 - v * 0.36;
	c = mix(c, c * vec3(0.82, 0.7, 1.0), v * 0.45);
	c *= 1.0 - 0.16 * smoothstep(0.85, 1.0, SCREEN_UV.y);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
