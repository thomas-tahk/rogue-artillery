shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled;
#include "res://common.gdshaderinc"
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 u = wp.xy;
	float n = fbm(vec3(u.x * 0.012, u.y * 0.05, 3.0));
	float n2 = fbm(vec3(u.x * 0.03 + 9.0, u.y * 0.12, 1.0));
	float band = smoothstep(0.0, 0.25, u.y - 5.0) * (1.0 - smoothstep(30.0, 90.0, u.y));
	float c = smoothstep(0.42, 0.68, n * 0.7 + n2 * 0.4) * band;
	vec3 low = vec3(1.0, 0.55, 0.28);
	vec3 high = vec3(0.50, 0.38, 0.55);
	ALBEDO = mix(low, high, smoothstep(5.0, 60.0, u.y)) * (0.8 + 0.4 * n2);
	ALPHA = c * 0.85;
}
