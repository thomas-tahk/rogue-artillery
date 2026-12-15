shader_type spatial;
#include "res://common.gdshaderinc"
uniform float crater_x = 99.0;
varying vec3 wp;
varying float surf;
varying vec3 wn;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; surf = UV.x; wn = NORMAL; }
vec3 strata(float d, float x, float z){
	d += (fbm(vec3(x * 0.55, 1.7, z * 0.5)) - 0.5) * 1.1;
	vec3 soil = vec3(0.17, 0.10, 0.06);
	vec3 clay = vec3(0.45, 0.24, 0.14);
	vec3 ochre = vec3(0.58, 0.44, 0.26);
	vec3 gravel = vec3(0.44, 0.38, 0.32);
	vec3 rock = vec3(0.27, 0.29, 0.33);
	vec3 c = soil;
	c = mix(c, clay, smoothstep(0.50, 0.58, d));
	c = mix(c, ochre, smoothstep(1.55, 1.63, d));
	c = mix(c, gravel, smoothstep(2.55, 2.63, d));
	c = mix(c, rock, smoothstep(3.7, 3.8, d));
	return c;
}
void fragment(){
	float fine = fbm(wp * 9.0);
	float n = fbm(wp * 1.3);
	vec3 col;
	if (wn.y > 0.5) {
		vec3 g1 = vec3(0.16, 0.34, 0.07);
		vec3 g2 = vec3(0.50, 0.55, 0.13);
		col = mix(g1, g2, smoothstep(0.35, 0.75, fbm(vec3(wp.x * 0.8, 0.0, wp.z * 1.3))));
		col *= 0.75 + 0.5 * fine;
		float sc = 1.0 - smoothstep(1.0, 4.2, abs(wp.x - crater_x));
		vec3 burnt = mix(vec3(0.05, 0.04, 0.035), vec3(0.26, 0.15, 0.08), fine);
		col = mix(col, burnt, sc * smoothstep(0.25, 0.6, n + sc * 0.5));
	} else {
		float depth = surf - wp.y;
		col = strata(depth, wp.x, wp.z);
		// embedded stones
		vec2 q = wp.xy * 1.8;
		vec2 id = floor(q); vec2 f = fract(q) - 0.5;
		float rnd = h31(vec3(id, 1.0));
		vec2 off = (vec2(h31(vec3(id, 2.0)), h31(vec3(id, 3.0))) - 0.5) * 0.4;
		float r = 0.13 + 0.14 * h31(vec3(id, 4.0));
		float dd = length((f - off) * vec2(1.0, 1.25));
		float on = step(0.80, rnd) * step(0.5, depth);
		vec3 sc = mix(vec3(0.36, 0.33, 0.31), vec3(0.25, 0.24, 0.26), h31(vec3(id, 5.0)));
		col = mix(col, col * 0.4, on * smoothstep(r + 0.07, r, dd));
		col = mix(col, sc * (0.7 + 0.5 * fine) * 0.9, on * smoothstep(r, r - 0.03, dd));
		// grass lip
		float lip = 0.20 + 0.25 * fbm(vec3(wp.x * 5.0, 0.0, 3.0));
		col = mix(col, vec3(0.18, 0.36, 0.08) * (0.8 + 0.4 * fine), 1.0 - smoothstep(lip - 0.04, lip, depth));
		col *= 0.85 + 0.3 * fine;
		col *= mix(1.0, 0.55, smoothstep(0.0, 6.0, depth));
		// scorch where the crater cuts the face
		float cs = (1.0 - smoothstep(0.0, 1.3, depth)) * (1.0 - smoothstep(1.5, 3.8, abs(wp.x - crater_x)));
		col = mix(col, col * 0.3, cs * 0.8);
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
void light(){ DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ramp(dot(NORMAL, LIGHT)) / PI; }
