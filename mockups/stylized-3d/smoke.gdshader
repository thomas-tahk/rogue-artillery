shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
#include "res://common.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.2);
uniform float heat = 0.0;
uniform float seed = 0.0;
uniform float opacity = 0.9;
uniform vec2 yrange = vec2(0.0, 6.0);
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 p = wp * 0.8 + vec3(seed);
	float n = fbm(p * 1.9);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float body = smoothstep(0.30, 0.62, n + 0.22) * smoothstep(0.0, 0.85, facing);
	// self-shadow look: lower and inner parts sit darker, tops catch light
	float h = clamp((wp.y - yrange.x) / (yrange.y - yrange.x), 0.0, 1.0);
	vec3 col = tint * (0.55 + 0.9 * n) * mix(0.5, 1.15, h);
	ALBEDO = col;
	EMISSION = heat * vec3(1.0, 0.45, 0.1) * pow(n, 1.6) * 2.4 * (1.0 - h * 0.6);
	ALPHA = opacity * body;
}
void light(){
	float nl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.15 + 0.85 * smoothstep(0.3, 0.9, nl)) / PI;
}
