shader_type canvas_item;
void fragment(){
	vec2 uv = UV - 0.5; uv.x *= 1.25;
	float v = smoothstep(0.35, 0.95, length(uv));
	COLOR = vec4(0.02, 0.01, 0.03, v * 0.55);
}
