shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
#include "res://common.gdshaderinc"
uniform vec3 col : source_color = vec3(1.0, 0.5, 0.1);
uniform float intensity = 1.5;
uniform float seed = 0.0;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float n = fbm(wp * 2.2 + vec3(seed));
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.7);
	ALBEDO = col * (0.45 + n) * intensity;
	ALPHA = clamp(f * smoothstep(0.18, 0.6, n + 0.2), 0.0, 1.0);
}
