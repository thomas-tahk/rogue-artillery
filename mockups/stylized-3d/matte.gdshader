shader_type spatial;
#include "res://common.gdshaderinc"
uniform vec3 base_col : source_color = vec3(0.4);
uniform vec3 alt_col : source_color = vec3(0.3);
uniform float freq = 3.0;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float n = fbm(wp * freq);
	ALBEDO = mix(base_col, alt_col, smoothstep(0.35, 0.7, n)) * (0.85 + 0.3 * fbm(wp * 12.0));
	ROUGHNESS = 0.95;
}
void light(){ DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ramp(dot(NORMAL, LIGHT)) / PI; }
