shader_type spatial;
#include "res://common.gdshaderinc"
uniform vec3 base_col : source_color = vec3(0.4);
uniform vec3 rust_col : source_color = vec3(0.45, 0.2, 0.08);
uniform float rust_amt = 0.35;
uniform float dirt_amt = 0.6;
uniform float ground_y = 0.0;
uniform float metal = 0.3;
uniform float seed = 0.0;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 p = wp + vec3(seed);
	float big = fbm(p * 1.5);
	float fine = fbm(p * 10.0);
	float mid = fbm(p * 4.0 + 7.0);
	vec3 col = base_col * (0.80 + 0.35 * fine);
	// paint chipped down to bare steel
	float chip = smoothstep(0.62, 0.70, mid * 0.75 + fine * 0.35);
	vec3 steel = vec3(0.50, 0.52, 0.55) * (0.65 + 0.5 * fine);
	col = mix(col, steel, chip);
	// scratches
	float scr = smoothstep(0.93, 1.0, sin(p.x * 41.0 + p.y * 13.0 + fine * 7.0) * sin(p.y * 29.0 - p.z * 17.0 + mid * 5.0));
	col = mix(col, steel * 1.25, scr * 0.6);
	// rust creeps up from the bottom and pools in patches
	float low = 1.0 - clamp((wp.y - ground_y) / 1.7, 0.0, 1.0);
	float rust = smoothstep(1.0 - rust_amt, 1.0 - rust_amt + 0.16, big * 0.8 + low * 0.30 + fine * 0.25 + chip * 0.15);
	col = mix(col, rust_col * (0.65 + 0.7 * fine), rust);
	// oil streaks running down
	float streak = fbm(vec3(p.x * 9.0, p.y * 0.7, p.z * 9.0));
	col *= 1.0 - 0.5 * smoothstep(0.6, 0.78, streak) * dirt_amt;
	// mud splash
	float mud = (1.0 - smoothstep(0.0, 0.75, (wp.y - ground_y) + (fine - 0.5) * 0.45)) * dirt_amt;
	col = mix(col, vec3(0.20, 0.135, 0.08), clamp(mud, 0.0, 0.92));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.5, 0.82, rust), 0.3, chip);
	METALLIC = metal * (1.0 - rust) * (0.4 + chip);
	SPECULAR = 0.5;
}
void light(){
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ramp(nl) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, h), 0.0), 36.0) * (1.0 - ROUGHNESS) * 0.35 * step(0.0, nl);
}
