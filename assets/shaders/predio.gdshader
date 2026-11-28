shader_type spatial;
// Fachada de prédio com janelas (uma por "sala" de 1,8 x 3,2 m), umas acesas e outras
// não. Usa a posição no mundo (os .glb vêm sem UV). Longe, onde as janelas ficariam
// menores que um pixel, o desenho vira a cor média para não piscar (antisserrilhado).
uniform vec3 wall : source_color = vec3(0.26, 0.27, 0.36);
uniform float seed = 0.0;
uniform float lit_ratio = 0.45;
varying vec3 wpos;
varying vec3 wnorm;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 uv = n.x > n.z ? wpos.zy : wpos.xy;
	vec2 cell = uv / vec2(1.8, 3.2);
	vec2 f = fract(cell);
	vec2 id = floor(cell) + floor(wnorm.xz * 2.0 + 2.0) * 31.0;
	vec2 fw = fwidth(cell) + 0.0001;
	float win = smoothstep(0.18 - fw.x, 0.18 + fw.x, f.x) * (1.0 - smoothstep(0.82 - fw.x, 0.82 + fw.x, f.x))
		* smoothstep(0.28 - fw.y, 0.28 + fw.y, f.y) * (1.0 - smoothstep(0.82 - fw.y, 0.82 + fw.y, f.y));
	float lit = step(1.0 - lit_ratio, hash(id + seed));
	vec3 warm = mix(vec3(1.0, 0.8, 0.45), vec3(0.6, 0.85, 1.0), step(0.7, hash(id * 1.7 + seed)));
	vec3 glass = mix(vec3(0.05, 0.07, 0.12), warm, lit);
	vec3 col = mix(wall, glass, win);
	vec3 emi = warm * lit * win * 1.6;
	// longe: média das janelas
	float far = smoothstep(0.25, 0.6, max(fw.x, fw.y));
	vec3 avg = mix(wall, mix(vec3(0.05, 0.07, 0.12), warm, lit_ratio), 0.33);
	col = mix(col, avg, far);
	emi = mix(emi, warm * lit_ratio * 0.5, far);
	float top = step(0.7, n.y);
	ALBEDO = mix(col, wall * 0.55, top);
	EMISSION = emi * (1.0 - top);
	ROUGHNESS = 0.85;
}
