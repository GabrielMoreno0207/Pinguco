shader_type spatial;
// Texturas desenhadas por conta (sem imagem) para o cenário de fora do bar. Cada peça
// escolhe o `tipo` e a `cor` pelo NOME do material (ver ToonKey: "tex_reboco_RRGGBB_o1").
//   0 reboco    parede pintada: manchas de tinta, sujeira subindo do chão, escorridos
//   1 telha     telhado de barro: fileiras de telha em canal
//   2 madeira   tábuas em pé com veios (portas, barcos, deques)
//   3 portao    chapa ondulada (portão de enrolar, porta de aço)
//   4 lataria   pintura de carro: faixa de brilho e poeira embaixo
//   5 calcada   placas de concreto com junta, manchas e pedrisco
//   6 folhagem  copa de árvore: tufos claros e escuros
//   7 casca     tronco: sulcos em pé
//   8 areia     areia: ondinhas do vento e grãos
// As contas usam a posição da própria peça (não a do mundo), então a textura anda junto
// com o que se mexe (o carro que passa).
render_mode diffuse_toon, specular_toon;

uniform vec3 cor : source_color = vec3(0.8, 0.8, 0.8);
uniform int tipo = 0;

varying vec3 lpos;
varying vec3 lnorm;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 7.3) * 0.3 + vnoise(p * 4.3 + 1.7) * 0.15;
}

// Risco fino em `v` (0..1 dentro de cada faixa), sem serrilhar de longe.
float line(float v, float width) {
	float w = fwidth(v);
	float d = min(fract(v), 1.0 - fract(v));
	return (1.0 - smoothstep(width, width + w * 1.5, d)) * (1.0 - smoothstep(0.25, 0.6, w));
}

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(lnorm));
	// coordenada "de lado" numa parede: a que corre ao longo dela
	float u = n.x > n.z ? lpos.z : lpos.x;
	vec2 wall = vec2(u, lpos.y);
	vec2 top = lpos.xz;
	float detail = 1.0 - smoothstep(0.02, 0.12, max(fwidth(lpos.x), max(fwidth(lpos.y), fwidth(lpos.z))));
	vec3 c = cor;
	float rough = 0.9;
	if (tipo == 0) {
		// reboco
		float blot = fbm(wall * 0.55);
		c *= 0.9 + 0.2 * blot;
		c = mix(c, c * vec3(1.06, 1.04, 0.98), smoothstep(0.55, 0.75, fbm(wall * 1.7 + 11.0)) * 0.5);
		// sujeira que sobe do chão e escorridos de chuva descendo do alto
		float dirt = (1.0 - smoothstep(0.0, 0.9 + 0.5 * vnoise(vec2(u * 1.3, 0.0)), lpos.y));
		c = mix(c, c * vec3(0.62, 0.58, 0.52), dirt * 0.55);
		float drip = smoothstep(0.62, 0.9, vnoise(vec2(u * 3.5, 3.0))) * vnoise(vec2(u * 9.0, lpos.y * 0.6));
		c = mix(c, c * 0.8, drip * 0.45 * detail);
		c *= 0.97 + 0.06 * hash(floor(wall * 28.0)) * detail;
	} else if (tipo == 1) {
		// telha de barro em canal: colunas ao longo da queda, fileiras sobrepostas
		float col_w = 0.24;
		float row_h = 0.42;
		float k = u / col_w;
		float row = lpos.y / (row_h * 0.6) + (n.y > 0.9 ? lpos.z / row_h : 0.0);
		float tone = hash(vec2(floor(k), floor(row)));
		c *= 0.82 + 0.3 * tone;
		float round_shade = 0.5 + 0.5 * cos(fract(k) * 6.2831);
		c *= mix(1.0, 0.72 + 0.4 * round_shade, detail);
		c *= 1.0 - 0.3 * line(row, 0.06);
		c = mix(c, c * vec3(0.7, 0.75, 0.6), smoothstep(0.6, 0.85, fbm(wall * 0.8)) * 0.35);
	} else if (tipo == 2) {
		// tábuas em pé
		float k = u / 0.19;
		float plank = hash(vec2(floor(k), 3.0));
		c *= 0.85 + 0.25 * plank;
		float grain = vnoise(vec2(u * 38.0, lpos.y * 2.2 + plank * 9.0));
		c *= 1.0 - 0.14 * grain * detail;
		c *= 1.0 - 0.45 * line(k, 0.04);
		float knot = smoothstep(0.93, 0.97, vnoise(vec2(u * 3.0, lpos.y * 1.6 + plank * 5.0)));
		c = mix(c, c * 0.6, knot * detail);
	} else if (tipo == 3) {
		// chapa ondulada deitada
		float k = lpos.y / 0.11;
		float wave = 0.5 + 0.5 * sin(fract(k) * 6.2831);
		c *= mix(0.92, 0.72 + 0.4 * wave, detail);
		c = mix(c, c * vec3(0.75, 0.62, 0.5), smoothstep(0.6, 0.9, fbm(wall * 1.3 + 4.0)) * 0.4);
		c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.35, lpos.y));
		rough = 0.55;
	} else if (tipo == 4) {
		// lataria: faixa de brilho na cintura e poeira da rua embaixo
		float band = smoothstep(0.62, 0.72, lpos.y) * (1.0 - smoothstep(0.78, 0.9, lpos.y));
		c = mix(c, c + vec3(0.18), band * 0.6);
		float dust = 1.0 - smoothstep(0.18, 0.5 + 0.12 * vnoise(vec2(u * 4.0, 1.0)), lpos.y);
		c = mix(c, vec3(0.42, 0.36, 0.3), dust * 0.5);
		c *= 0.96 + 0.08 * fbm(wall * 2.5);
		rough = 0.3;
	} else if (tipo == 5) {
		// calçada de placas de concreto
		vec2 g = top / 1.1;
		vec2 id = floor(g);
		c *= 0.86 + 0.22 * hash(id);
		c *= 1.0 - 0.5 * max(line(g.x, 0.02), line(g.y, 0.02));
		c *= 0.93 + 0.14 * fbm(top * 1.4);
		c *= 0.96 + 0.08 * hash(floor(top * 22.0)) * detail;
		// rachadura numa ou outra placa
		float crack = step(0.82, hash(id + 5.0)) * (1.0 - smoothstep(0.0, 0.03, abs(fract(g.y) - 0.5 - 0.25 * sin(g.x * 6.0 + hash(id) * 6.0))));
		c *= 1.0 - 0.45 * crack * detail;
	} else if (tipo == 6) {
		// folhagem
		vec2 p = vec2(lpos.x + lpos.z * 0.7, lpos.y + lpos.z * 0.4) * 2.6;
		float tuft = fbm(p);
		c = mix(c * 0.72, c * 1.22, smoothstep(0.35, 0.65, tuft));
		c = mix(c, c * vec3(1.15, 1.2, 0.7), smoothstep(0.7, 0.85, vnoise(p * 2.3 + 4.0)) * 0.5 * detail);
	} else if (tipo == 7) {
		// casca de tronco
		float a = atan(lpos.z, lpos.x);
		float groove = vnoise(vec2(a * 5.0, lpos.y * 1.1));
		c *= 0.72 + 0.45 * groove;
		c *= 1.0 - 0.25 * smoothstep(0.6, 0.8, vnoise(vec2(a * 14.0, lpos.y * 3.0))) * detail;
	} else if (tipo == 8) {
		// areia
		float ripple = sin(top.y * 5.5 + 2.5 * vnoise(top * 0.6) + top.x * 0.6);
		c *= 0.95 + 0.06 * ripple * (1.0 - smoothstep(0.05, 0.3, fwidth(top.y) * 5.5));
		c *= 0.92 + 0.14 * fbm(top * 0.35);
		c *= 0.97 + 0.06 * hash(floor(top * 30.0)) * detail;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = tipo == 4 ? 0.6 : 0.25;
}
