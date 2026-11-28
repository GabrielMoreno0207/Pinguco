shader_type spatial;
// Asfalto da rua: faixa amarela tracejada no meio, faixas brancas na beira e a faixa
// de pedestre na frente do bar. Rua ao longo de x, entre z_min e z_max.
uniform float z_min = 9.0;
uniform float z_max = 15.0;
uniform float cross_x = 3.0;
varying vec3 wpos;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

float band(float v, float a, float b) {
	float w = fwidth(v) + 0.0001;
	return smoothstep(a - w, a + w, v) * (1.0 - smoothstep(b - w, b + w, v));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float mid = (z_min + z_max) * 0.5;
	float npx = max(fwidth(p.x), fwidth(p.y)) * 6.0;
	vec3 col = vec3(0.17, 0.17, 0.19) + (hash(floor(p * 6.0)) - 0.5) * 0.025 * (1.0 - smoothstep(0.3, 0.8, npx));
	float dash = band(fract(p.x / 3.0), 0.0, 0.55);
	float center = (band(p.y, mid - 0.13, mid - 0.04) + band(p.y, mid + 0.04, mid + 0.13)) * dash;
	col = mix(col, vec3(0.95, 0.75, 0.15), center);
	float edges = band(p.y, z_min + 0.25, z_min + 0.37) + band(p.y, z_max - 0.37, z_max - 0.25);
	col = mix(col, vec3(0.85, 0.85, 0.8), edges);
	float zebra = band(p.x, cross_x - 1.5, cross_x + 1.5) * band(fract(p.y / 0.9), 0.0, 0.5)
		* band(p.y, z_min + 0.6, z_max - 0.6);
	col = mix(col, vec3(0.9, 0.9, 0.86), zebra);
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
