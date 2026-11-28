shader_type sky;
// Céu de noite em volta do bar (aparece pelas portas, pelo quiosque e no terraço).
// 0 = bairro, 1 = centro (brilho laranja da cidade no horizonte), 2 = praia.
uniform int scene = 0;

// hash sem seno: o fract(sin()) perde precisão em algumas placas (NVIDIA/Vulkan) e vira blocos
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 zen = vec3(0.015, 0.02, 0.07);
	vec3 hor = scene == 1 ? vec3(0.2, 0.12, 0.26) : (scene == 2 ? vec3(0.1, 0.12, 0.28) : vec3(0.14, 0.1, 0.24));
	vec3 col = mix(hor, zen, smoothstep(-0.02, 0.55, h));
	if (scene == 1) {
		col += vec3(0.55, 0.28, 0.1) * exp(-max(h, 0.0) * 12.0) * 0.3;
	}
	// estrelas (menos no centro, por causa da luz da cidade), piscando de leve
	vec2 uv = d.xz / (abs(d.y) + 1.0);
	vec2 sc = uv * 150.0;
	vec2 g = floor(sc);
	// estrela redondinha no meio da célula (não um quadrado)
	float dot_ = 1.0 - smoothstep(0.08, 0.22, length(fract(sc) - 0.5));
	float star = dot_ * step(0.985, hash(g)) * smoothstep(0.04, 0.3, h) * (scene == 1 ? 0.35 : 1.0);
	col += star * (0.55 + 0.45 * sin(TIME * 1.7 + hash(g + 3.0) * 40.0));
	// lua cheia na frente do bar, com halo
	vec3 md = normalize(vec3(-0.35, 0.32, 1.0));
	float m = dot(d, md);
	col += vec3(0.35, 0.4, 0.6) * pow(max(m, 0.0), 120.0) * 0.6;
	col = mix(col, vec3(1.0, 0.97, 0.86), smoothstep(0.99935, 0.99965, m));
	// abaixo do horizonte: mar escuro na praia, chão da cidade nos outros
	if (h < 0.0) {
		col = scene == 2 ? vec3(0.02, 0.07, 0.14) : hor * 0.45;
	}
	COLOR = col;
}
