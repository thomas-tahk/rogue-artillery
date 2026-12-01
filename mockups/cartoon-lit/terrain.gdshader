shader_type canvas_item;
// Dirt: layered strata (warped, flattening with depth), grain, embedded pebbles,
// scorched crater, ambient occlusion under the grass. R = surface y, G = smoothed slope light.
uniform sampler2D prof : filter_nearest;
uniform vec2 crater = vec2(-1000.0, 0.0);
uniform float crater_r = 82.0;
uniform vec2 sun_dir = vec2(0.75, -0.66);
varying vec2 wp;

void vertex() { wp = VERTEX; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 17.3)); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + 11.7; a *= 0.5; }
	return s;
}

vec3 strata_color(int k, float lit) {
	vec3 warm[6] = vec3[](vec3(1.0, 0.69, 0.25), vec3(0.95, 0.5, 0.24), vec3(0.80, 0.33, 0.30), vec3(0.58, 0.22, 0.42), vec3(0.36, 0.15, 0.40), vec3(0.18, 0.09, 0.30));
	vec3 cool[6] = vec3[](vec3(0.82, 0.42, 0.36), vec3(0.66, 0.28, 0.42), vec3(0.48, 0.22, 0.48), vec3(0.32, 0.15, 0.40), vec3(0.22, 0.10, 0.34), vec3(0.14, 0.07, 0.25));
	return mix(cool[k], warm[k], lit);
}

void fragment() {
	float x = clamp(wp.x, 0.0, 1279.0);
	vec2 pr = texelFetch(prof, ivec2(int(x), 0), 0).rg;
	float depth = wp.y - pr.r;
	float lit = pr.g;
	// strata follow the surface near the top, flatten with depth, wobble with noise
	float warp = (fbm(vec2(wp.x * 0.010, wp.y * 0.016)) - 0.5) * 46.0 + sin(wp.x * 0.009 + wp.y * 0.01) * 8.0;
	float sd = wp.y - mix(pr.r, 520.0, clamp(depth / 240.0, 0.0, 1.0)) + warp;
	float edges[7] = float[](-60.0, 36.0, 90.0, 150.0, 215.0, 300.0, 520.0);
	int k = 0;
	for (int i = 1; i < 6; i++) { if (sd > edges[i]) k = i; }
	float lo = edges[k]; float hi = edges[k + 1];
	float t = clamp((sd - lo) / (hi - lo), 0.0, 1.0);
	float lit_k = clamp(0.5 + (lit - 0.5) * (1.0 - float(k) * 0.16), 0.0, 1.0);
	vec3 col = strata_color(k, lit_k);
	// each stratum: lighter on top, darker at the bottom, with a crisp dark seam and a lit lip beneath it
	col *= mix(1.12, 0.84, t);
	float seam = smoothstep(2.6, 0.0, sd - lo) * step(0.5, float(k));
	float lip = smoothstep(7.0, 2.6, sd - lo) * (1.0 - smoothstep(2.6, 0.0, sd - lo)) * step(0.5, float(k));
	col = mix(col, vec3(0.16, 0.06, 0.24), seam * 0.8);
	col += vec3(1.0, 0.6, 0.3) * lip * 0.16 * (0.5 + lit);
	// grain: fine speckle + faint horizontal fibres
	float g = fbm(wp * 0.35);
	col *= 0.9 + g * 0.22;
	col *= 0.94 + 0.12 * vnoise(vec2(wp.x * 0.04, sd * 0.7));
	// pebbles
	if (depth > 16.0) {
		vec2 cell = floor(wp / 30.0);
		for (int oy = -1; oy <= 1; oy++) {
			for (int ox = -1; ox <= 1; ox++) {
				vec2 c = cell + vec2(float(ox), float(oy));
				vec2 h = hash2(c);
				if (h.x < 0.74) continue;
				vec2 ctr = (c + 0.15 + 0.7 * hash2(c + 3.1)) * 30.0;
				float r = 3.5 + 9.0 * hash(c + 9.7);
				vec2 d = (wp - ctr) / vec2(1.0, 0.72);
				float dist = length(d);
				if (dist < r) {
					float shade = dot(d / r, normalize(sun_dir * vec2(1.0, 1.0)));
					vec3 stone = mix(vec3(0.46, 0.30, 0.52), vec3(0.80, 0.55, 0.50), hash(c + 5.0));
					stone *= 0.7 + 0.5 * smoothstep(-0.6, 0.9, shade);
					stone = mix(stone, col, 0.35);
					if (dist > r - 1.2) stone = col * 0.55;
					col = stone;
				}
			}
		}
	}
	// ambient occlusion under the grass lip, and deep-earth darkening
	col *= mix(0.55, 1.0, smoothstep(10.0, 46.0, depth));
	col *= mix(1.0, 0.55, smoothstep(140.0, 330.0, depth));
	// scorched crater
	float dc = length(vec2((wp.x - crater.x) / (crater_r * 1.5), (wp.y - crater.y) / (crater_r * 0.95)));
	float burn = smoothstep(1.0, 0.25, dc);
	col = mix(col, vec3(0.20, 0.08, 0.2), burn * 0.62);
	float ember = smoothstep(0.55, 0.0, dc) * smoothstep(0.3, 0.0, depth - 60.0 + 0.0 * dc);
	col += vec3(1.0, 0.42, 0.12) * smoothstep(0.5, 0.0, dc) * 0.30;
	COLOR = vec4(col, 1.0);
}
