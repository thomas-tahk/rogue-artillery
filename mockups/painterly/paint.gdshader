shader_type canvas_item;
// Painterly pass: directional brush smear, wobbling edges, canvas weave + paper grain, graded vignette.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D grain_tex : repeat_enable, filter_linear;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = vec2(1.0 / 1280.0, 1.0 / 720.0);
	vec2 sz = vec2(1280.0, 720.0);
	// edge breakup: low-frequency warp plus finer warp for ragged dry-brush edges
	vec2 w1 = vec2(texture(noise_tex, uv * 2.2).r, texture(noise_tex, uv * 2.2 + 0.41).r) - 0.5;
	vec2 w2 = vec2(texture(noise_tex, uv * 9.0).r, texture(noise_tex, uv * 9.0 + 0.23).r) - 0.5;
	vec2 p = uv + (w1 * 5.0 + w2 * 3.2) * px;
	// stroke direction field
	float a = texture(noise_tex, uv * 1.7 + 0.7).r * 6.2832 * 1.5;
	vec2 dir = vec2(cos(a), sin(a)) * px;
	vec3 c = vec3(0.0);
	float tw = 0.0;
	for (int i = -3; i <= 3; i++) {
		float wt = 1.0 - abs(float(i)) * 0.22;
		c += texture(screen_tex, p + dir * float(i) * 0.8).rgb * wt;
		tw += wt;
	}
	c /= tw;
	vec3 sharp = texture(screen_tex, p).rgb;
	c = mix(c, sharp, 0.5);
	// canvas weave + paper grain
	vec2 fp = uv * sz;
	float weave = 0.5 + 0.25 * sin(fp.x * 2.1) * sin(fp.y * 2.1 + 1.0) + 0.25 * sin(fp.x * 0.9 + fp.y * 0.4);
	float grain = texture(grain_tex, fp / 256.0 * 1.3).r;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	float k = mix(0.11, 0.05, smoothstep(0.1, 0.8, lum));
	c *= 1.0 + (grain - 0.5) * k * 1.6 + (weave - 0.5) * k * 0.9;
	// grade: warm light, cool plum shadow, gentle contrast
	float l2 = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(vec3(l2), c, 1.04);
	c += vec3(0.028, 0.004, -0.02) * l2 - vec3(0.012, 0.0, -0.025) * (1.0 - l2);
	c = (c - 0.5) * 1.08 + 0.5;
	vec2 q = (uv - vec2(0.5, 0.46)) * vec2(1.1, 1.25);
	float v = smoothstep(0.30, 0.95, length(q));
	c *= 1.0 - v * 0.55;
	c = mix(c, c * vec3(0.78, 0.72, 0.9), v * 0.5);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
