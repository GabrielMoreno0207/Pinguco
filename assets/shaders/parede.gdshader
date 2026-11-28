shader_type spatial;
// Azulejo xadrez até `tile_top` e parede pintada acima, com uma faixa de acabamento.
// `grime` = desgaste (manchas de umidade e tinta descascando).
render_mode diffuse_toon, specular_toon;
uniform vec3 tile_a : source_color = vec3(0.93, 0.95, 0.92);
uniform vec3 tile_b : source_color = vec3(0.35, 0.7, 0.62);
uniform vec3 paint : source_color = vec3(0.98, 0.84, 0.45);
uniform vec3 stripe : source_color = vec3(0.16, 0.5, 0.36);
uniform float tile_top = 1.25;
uniform float tile_size = 0.16;
// 0 = parede nova; 1 = manchada e descascando
uniform float grime = 0.0;
varying vec3 wpos;
varying vec3 wnorm;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
	if (abs(wnorm.y) > 0.5) { u = wpos.x; }
	vec2 uv = vec2(u, wpos.y) / tile_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	// bordas suavizadas pela largura do pixel; de longe o xadrez vira a cor média
	// (senão o azulejo "ferve" quando a câmera mexe)
	vec2 fw = fwidth(uv);
	float far = smoothstep(0.3, 0.8, max(fw.x, fw.y));
	vec2 gd = abs(fract(uv - 0.5) - 0.5);
	vec2 gg = smoothstep(vec2(0.03) - fw, vec2(0.03) + fw, gd);
	float grout = mix(gg.x * gg.y, 0.88, far);
	bool checker = mod(cell.x + cell.y, 2.0) < 1.0;
	vec3 tile = checker ? tile_a : tile_b;
	tile *= 0.94 + 0.08 * hash(cell);
	tile = mix(tile, (tile_a + tile_b) * 0.5, far);
	vec3 tiled = mix(vec3(0.78, 0.78, 0.74), tile, grout);
	float npx = max(fwidth(u), fwidth(wpos.y)) * 6.0;
	float n = mix(hash(floor(vec2(u, wpos.y) * 6.0)), 0.5, smoothstep(0.3, 0.8, npx)) * 0.05;
	vec3 painted = paint * (0.95 + n);
	// desgaste: manchas de umidade e reboco aparecendo onde a tinta descascou
	vec2 wp = vec2(u, wpos.y);
	float blot = vnoise(wp * 1.6) * 0.65 + vnoise(wp * 5.0) * 0.35;
	float peel = smoothstep(0.66, 0.7, blot) * grime;
	painted *= 1.0 - grime * 0.22 * vnoise(wp * 0.7 + 3.0);
	painted = mix(painted, vec3(0.82, 0.76, 0.66), peel);
	painted = mix(painted, painted * 0.7, smoothstep(0.62, 0.66, blot) * (1.0 - smoothstep(0.66, 0.7, blot)) * grime);
	tiled *= 1.0 - grime * 0.18 * step(0.8, hash(cell * 1.7)) * (1.0 - far);
	float yw = fwidth(wpos.y);
	float band = smoothstep(tile_top - yw, tile_top + yw, wpos.y);
	vec3 col = mix(tiled, painted, band);
	// faixa de acabamento entre azulejo e pintura
	float trim = band * (1.0 - smoothstep(tile_top + 0.06 - yw, tile_top + 0.06 + yw, wpos.y));
	col = mix(col, stripe, trim);
	ALBEDO = col;
	ROUGHNESS = mix(0.25, 0.85, band);
	SPECULAR = mix(0.6, 0.2, band);
}
