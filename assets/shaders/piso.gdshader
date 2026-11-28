shader_type spatial;
// Pisos alternativos: 1 = ladrilho hidráulico xadrez, 2 = tábuas de madeira, 3 = areia.
render_mode diffuse_toon, specular_toon;
uniform int pattern = 1;
uniform vec3 col_a : source_color = vec3(0.9, 0.88, 0.82);
uniform vec3 col_b : source_color = vec3(0.15, 0.15, 0.16);
uniform float grime = 0.0;
varying vec3 wpos;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	vec3 col;
	float rough = 0.6;
	if (pattern == 1) {
		vec2 uv = p / 0.4;
		vec2 cell = floor(uv);
		vec2 f = fract(uv);
		// largura de um pixel em unidades do ladrilho: suaviza as bordas e, de longe
		// (ladrilho menor que o pixel), troca o desenho pela cor média. Sem isso o
		// xadrez fica "fervendo" quando a câmera mexe.
		vec2 fw = fwidth(uv);
		float far = smoothstep(0.3, 0.8, max(fw.x, fw.y));
		bool checker = mod(cell.x + cell.y, 2.0) < 1.0;
		col = checker ? col_a : col_b;
		// florzinha do ladrilho no centro de cada peça
		float r = length(f - 0.5);
		col = mix(col, checker ? col_b : col_a, (1.0 - smoothstep(0.1, 0.13, r)) * 0.6);
		vec2 d = abs(fract(uv - 0.5) - 0.5); // distância até o rejunte mais perto
		vec2 gg = smoothstep(vec2(0.015) - fw, vec2(0.015) + fw, d);
		col = mix(vec3(0.7, 0.68, 0.62), col, gg.x * gg.y);
		col = mix(col, (col_a + col_b) * 0.5, far);
		rough = 0.3;
	} else if (pattern == 2) {
		vec2 uv = vec2(p.x / 1.6, p.y / 0.18);
		float row = floor(uv.y);
		uv.x += hash(vec2(row, 3.0)) * 3.0;
		vec2 cell = vec2(floor(uv.x), row);
		vec2 f = fract(uv);
		float grain = 0.5 + 0.5 * sin(p.x * 18.0 + hash(cell) * 6.0 + sin(p.y * 40.0) * 0.5);
		col = mix(col_a, col_b, hash(cell) * 0.7 + grain * 0.3);
		col *= 0.92 + 0.12 * hash(cell * 2.3);
		vec2 fw = fwidth(uv);
		float far = smoothstep(0.3, 0.8, fw.y);
		float gap = smoothstep(0.03 - fw.y, 0.03 + fw.y, abs(fract(uv.y - 0.5) - 0.5))
			* smoothstep(0.004 - fw.x, 0.004 + fw.x, abs(fract(uv.x - 0.5) - 0.5));
		col = mix(col * 0.55, col, mix(gap, 0.9, far));
		col = mix(col, mix(col_a, col_b, 0.5) * 0.95, far * 0.7);
		rough = 0.45;
	} else {
		// grãos da areia: cada camada some (vira a média) quando fica menor que o pixel
		float px = max(fwidth(p.x), fwidth(p.y));
		float fine = mix(hash(floor(p * 40.0)), 0.5, smoothstep(0.3, 0.8, px * 40.0));
		float coarse = mix(hash(floor(p * 9.0)), 0.5, smoothstep(0.3, 0.8, px * 9.0));
		float n = fine * 0.5 + coarse * 0.5;
		col = mix(col_a, col_b, n);
		float ripple = 0.5 + 0.5 * sin(p.x * 3.0 + sin(p.y * 2.0) * 2.0);
		col *= 0.94 + ripple * 0.08;
		rough = 0.95;
	}
	float gpx = max(fwidth(p.x), fwidth(p.y)) * 2.0;
	col *= 1.0 - grime * 0.25 * mix(hash(floor(p * 2.0)), 0.5, smoothstep(0.3, 0.8, gpx));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
