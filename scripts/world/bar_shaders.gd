class_name BarShaders
extends RefCounted
## Shaders procedurais do cenário: piso de caquinhos vermelhos, pisos alternativos
## (ladrilho, tábua, areia), azulejo + parede pintada (com desgaste), tela da TV passando
## futebol e a vista lá de fora (bairro, centro da cidade ou praia).

const FLOOR := """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform vec3 tile_a : source_color = vec3(0.72, 0.16, 0.12);
uniform vec3 tile_b : source_color = vec3(0.62, 0.12, 0.1);
uniform vec3 tile_c : source_color = vec3(0.85, 0.75, 0.62);
uniform vec3 grout : source_color = vec3(0.86, 0.82, 0.74);
uniform float scale = 3.2;
varying vec3 wpos;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 uv = wpos.xz * scale;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float d1 = 8.0; float d2 = 8.0; vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(cell + o);
			vec2 r = o + h * 0.85 - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = cell + o; }
			else if (d < d2) { d2 = d; }
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	float g = smoothstep(0.035, 0.08, edge);
	float pick = hash2(id * 1.37).x;
	vec3 col = pick < 0.08 ? tile_c : mix(tile_a, tile_b, hash2(id).y);
	col *= 0.9 + 0.2 * hash2(id * 3.1).x;
	ALBEDO = mix(grout, col, g);
	ROUGHNESS = mix(0.9, 0.35, g);
	SPECULAR = 0.4;
}
"""

## Pisos alternativos: 1 = ladrilho hidráulico xadrez, 2 = tábuas de madeira, 3 = areia.
const FLOOR_ALT := """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform int pattern = 1;
uniform vec3 col_a : source_color = vec3(0.9, 0.88, 0.82);
uniform vec3 col_b : source_color = vec3(0.15, 0.15, 0.16);
uniform float grime = 0.0;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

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
"""

const WALL := """
shader_type spatial;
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

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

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
"""

## Tela da TV: transmissão de futebol vista de cima. Gramado em faixas com todas as
## linhas (áreas, círculo central, gols), dois times de 10 que correm atrás da bola, placar
## no canto e selo AO VIVO piscando. `goal` (0..1) é a festa do gol; `crt` liga cantos
## redondos, linhas de varredura e escurecido de tubo.
const TV := """
shader_type spatial;
render_mode unshaded;
uniform float goal = 0.0;
uniform float crt = 0.0;
uniform float aspect = 1.6;

float line(float d, float w, float px) { return 1.0 - smoothstep(w - px, w + px, abs(d)); }
float fill(float d, float px) { return 1.0 - smoothstep(-px, px, d); }
float box(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return max(q.x, q.y); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float px = fwidth(p.y) * 1.2;
	// gramado em faixas e fora de campo
	vec2 fh = vec2(aspect * 0.44, 0.36);
	vec2 q = p - vec2(0.0, 0.03);
	vec3 col = mix(vec3(0.13, 0.5, 0.2), vec3(0.17, 0.58, 0.24), step(0.5, fract(q.x / fh.x * 4.0)));
	float inside = fill(box(q, vec2(0.0), fh + 0.03), px);
	col = mix(vec3(0.08, 0.3, 0.14), col, inside);
	// linhas do campo
	float lw = 0.004;
	float lines = line(box(q, vec2(0.0), fh), lw, px);
	lines = max(lines, line(q.x, lw, px) * fill(abs(q.y) - fh.y, px));
	lines = max(lines, line(length(q) - 0.1, lw, px));
	lines = max(lines, fill(length(q) - 0.012, px));
	for (int s = -1; s <= 1; s += 2) {
		float sg = float(s);
		float e = sg * fh.x;
		lines = max(lines, line(box(q, vec2(e - sg * 0.085, 0.0), vec2(0.085, 0.2)), lw, px));
		lines = max(lines, line(box(q, vec2(e - sg * 0.035, 0.0), vec2(0.035, 0.09)), lw, px));
		lines = max(lines, fill(length(q - vec2(e - sg * 0.12, 0.0)) - 0.008, px));
		// gol (rede clara para fora do campo)
		col = mix(col, vec3(0.92), fill(box(q, vec2(e + sg * 0.018, 0.0), vec2(0.018, 0.06)), px) * 0.75);
	}
	col = mix(col, vec3(0.96), lines * 0.9);
	// bola e jogadores (cada um tem a posição dele e é puxado pela bola)
	float t = TIME * 0.45;
	vec2 ball = vec2(sin(t * 1.3) * 0.82 * fh.x, sin(t * 2.1 + 1.0) * 0.8 * fh.y);
	for (int i = 0; i < 20; i++) {
		float fi = float(i);
		float team = step(10.0, fi);
		float side = team * 2.0 - 1.0;
		float k = mod(fi, 10.0);
		float row = floor(k / 3.4);
		vec2 home = vec2((0.75 - row * 0.3) * fh.x * side, (fract(k * 0.37 + row * 0.21) - 0.5) * 1.6 * fh.y);
		vec2 pos = home + vec2(sin(t * 2.0 + fi * 2.1), cos(t * 1.6 + fi * 1.3)) * 0.035 + (ball - home) * (0.22 + 0.1 * sin(fi));
		float d = length(q - pos);
		col = mix(col, vec3(0.06), fill(d - 0.024, px));
		col = mix(col, team < 0.5 ? vec3(1.0, 0.84, 0.1) : vec3(0.15, 0.3, 0.9), fill(d - 0.018, px));
	}
	float bd = length(q - ball);
	col = mix(col, vec3(0.06), fill(bd - 0.015, px));
	col = mix(col, vec3(1.0), fill(bd - 0.01, px));
	// placar no canto: tarja escura, as cores dos dois times e o tempo de jogo
	vec2 u = UV;
	float sb = fill(box(u, vec2(0.17, 0.085), vec2(0.13, 0.04)), 0.004);
	col = mix(col, vec3(0.06, 0.07, 0.12), sb * 0.92);
	col = mix(col, vec3(1.0, 0.84, 0.1), fill(box(u, vec2(0.07, 0.085), vec2(0.018, 0.025)), 0.004));
	col = mix(col, vec3(0.15, 0.3, 0.9), fill(box(u, vec2(0.27, 0.085), vec2(0.018, 0.025)), 0.004));
	col = mix(col, vec3(0.95), fill(box(u, vec2(0.135, 0.085), vec2(0.012, 0.02)), 0.004));
	col = mix(col, vec3(0.95), fill(box(u, vec2(0.205, 0.085), vec2(0.012, 0.02)), 0.004));
	col = mix(col, vec3(0.95), fill(box(u, vec2(0.17, 0.085), vec2(0.006, 0.004)), 0.003));
	// AO VIVO piscando
	float live = fill(length((u - vec2(0.93, 0.085)) * vec2(aspect, 1.0)) - 0.022, 0.004) * step(0.35, fract(TIME * 0.8));
	col = mix(col, vec3(1.0, 0.15, 0.12), live);
	// festa do gol
	float bands = step(0.5, fract(u.x * 4.0 - u.y * 2.0 + TIME * 3.0));
	vec3 party = mix(vec3(0.1, 0.75, 0.2), vec3(1.0, 0.85, 0.1), bands);
	col = mix(col, party, goal * (0.55 + 0.45 * step(0.5, fract(TIME * 5.0))));
	// reflexo diagonal do vidro
	col += vec3(0.07) * smoothstep(0.35, 0.0, abs(u.x + u.y * 0.6 - 0.55)) * (1.0 - goal);
	// tubo: cantos redondos, varredura e bordas escurecidas
	vec2 c2 = pow(abs(u - 0.5) * 2.0, vec2(5.0));
	float corner = 1.0 - smoothstep(0.92, 1.0, length(c2)) * crt;
	float scan = mix(1.0, 0.9 + 0.1 * sin(u.y * 240.0 + TIME * 8.0), crt);
	float vig = 1.0 - (0.15 + 0.3 * crt) * dot(u - 0.5, u - 0.5) * 2.0;
	col *= scan * vig * corner;
	ALBEDO = col;
	EMISSION = col * (0.6 + goal * 1.2);
}
"""

const STREET := """
shader_type spatial;
render_mode unshaded;
// 0 = rua do bairro, 1 = prédios do centro, 2 = praia à noite
uniform int scene = 0;

float h1(float x) { return fract(sin(x * 91.7) * 43758.5); }

vec3 city(vec2 uv) {
	vec3 sky = mix(vec3(0.08, 0.06, 0.16), vec3(0.3, 0.14, 0.22), 1.0 - uv.y);
	float bx = floor(uv.x * 9.0);
	float top = 0.45 + h1(bx) * 0.5;
	float b = step(uv.y, top);
	vec3 bcol = mix(vec3(0.1, 0.1, 0.14), vec3(0.16, 0.14, 0.2), h1(bx + 4.0));
	vec2 w = vec2(fract(uv.x * 54.0), fract(uv.y * 40.0));
	float win = step(0.35, w.x) * step(0.4, w.y) * step(0.5, h1(floor(uv.x * 54.0) * 3.1 + floor(uv.y * 40.0) * 7.7));
	bcol = mix(bcol, mix(vec3(1.0, 0.85, 0.5), vec3(0.6, 0.85, 1.0), h1(bx + 9.0)), win * step(0.16, uv.y));
	vec3 col = mix(sky, bcol, b);
	// rua com faróis passando
	col = mix(col, vec3(0.18, 0.18, 0.2), step(uv.y, 0.12));
	float car = step(abs(fract(uv.x * 2.0 - TIME * 0.15) - 0.5), 0.03) * step(uv.y, 0.07) * step(0.03, uv.y);
	return mix(col, vec3(1.0, 0.9, 0.6), car);
}

vec3 beach(vec2 uv) {
	vec3 sky = mix(vec3(0.03, 0.05, 0.14), vec3(0.16, 0.12, 0.3), 1.0 - uv.y);
	float stars = step(0.996, fract(sin(dot(floor(uv * 160.0), vec2(12.9, 78.2))) * 43758.5));
	vec3 col = sky + stars * uv.y;
	vec2 moon = vec2(0.72, 0.78);
	col = mix(col, vec3(1.0, 0.97, 0.85), 1.0 - smoothstep(0.045, 0.05, length((uv - moon) * vec2(2.2, 1.0))));
	// mar com o reflexo da lua
	float sea = step(uv.y, 0.42);
	vec3 water = mix(vec3(0.02, 0.1, 0.2), vec3(0.05, 0.2, 0.32), uv.y / 0.42);
	float shimmer = step(0.75, fract(uv.y * 60.0 + sin(uv.x * 30.0 + TIME) * 0.6)) * (1.0 - smoothstep(0.0, 0.07, abs(uv.x - moon.x)));
	water += shimmer * 0.5;
	col = mix(col, water, sea);
	// faixa de areia e espuma
	col = mix(col, vec3(0.75, 0.66, 0.48), step(uv.y, 0.14));
	col = mix(col, vec3(0.85, 0.92, 0.95), step(abs(uv.y - 0.145 - sin(uv.x * 20.0 + TIME) * 0.006), 0.006));
	// coqueiros em silhueta
	for (int i = 0; i < 3; i++) {
		float px = 0.12 + float(i) * 0.38;
		float trunk = step(abs(uv.x - px - (uv.y - 0.14) * 0.15), 0.008) * step(uv.y, 0.62) * step(0.14, uv.y);
		vec2 c = vec2(px + 0.07, 0.62);
		float leaves = 0.0;
		for (int k = 0; k < 5; k++) {
			float a = float(k) * 1.25 + 0.3;
			vec2 d = (uv - c) * vec2(1.8, 1.0);
			vec2 dir = vec2(cos(a), sin(a) * 0.5);
			float along = clamp(dot(d, dir), 0.0, 0.12);
			leaves += step(length(d - dir * along), 0.012 + along * 0.05);
		}
		col = mix(col, vec3(0.02, 0.03, 0.05), clamp(trunk + leaves, 0.0, 1.0));
	}
	return col;
}

vec3 street(vec2 uv) {
	vec3 sky = mix(vec3(0.05, 0.06, 0.16), vec3(0.12, 0.1, 0.25), uv.y);
	float stars = step(0.997, fract(sin(dot(floor(uv * 160.0), vec2(12.9, 78.2))) * 43758.5));
	vec3 col = sky + stars * (1.0 - uv.y) * 0.8;
	// casas do outro lado da rua
	float houses = step(uv.y, 0.55 + 0.08 * step(0.5, fract(uv.x * 3.0)));
	vec3 house_col = mix(vec3(0.12, 0.08, 0.12), vec3(0.18, 0.1, 0.1), step(0.5, fract(uv.x * 1.5)));
	float win = step(0.6, fract(uv.x * 14.0)) * step(0.7, fract(uv.y * 9.0)) * step(uv.y, 0.5) * step(0.25, uv.y);
	house_col = mix(house_col, vec3(1.0, 0.8, 0.4), win * step(0.5, fract(sin(floor(uv.x * 14.0) * 7.0) * 99.0)));
	col = mix(col, house_col, houses);
	col = mix(col, vec3(0.2, 0.2, 0.22), step(uv.y, 0.12));
	return col;
}

void fragment() {
	if (scene == 1) {
		ALBEDO = city(UV);
	} else if (scene == 2) {
		ALBEDO = beach(UV);
	} else {
		ALBEDO = street(UV);
	}
}
"""


## Céu de noite em volta do bar (aparece pelas portas, pelo quiosque e no terraço).
## 0 = bairro, 1 = centro (brilho laranja da cidade no horizonte), 2 = praia.
const SKY := """
shader_type sky;
uniform int scene = 0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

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
"""

## Mar da praia: plano enorme com ondas chegando, espuma na beira da areia e o brilho
## da lua. A areia é o retângulo sand_min..sand_max (x, z) e a espuma acompanha a borda.
const SEA := """
shader_type spatial;
render_mode unshaded;
uniform vec2 sand_min = vec2(-12.5, -8.0);
uniform vec2 sand_max = vec2(12.5, 15.0);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 c = (sand_min + sand_max) * 0.5;
	vec2 hs = (sand_max - sand_min) * 0.5;
	vec2 q = abs(p - c) - hs;
	float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	vec3 shallow = vec3(0.07, 0.36, 0.44);
	vec3 deep = vec3(0.02, 0.09, 0.2);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 28.0, dist));
	// cristas das ondas vindo para a praia (suavizadas pela derivada: sem serrilhado)
	float ph = dist * 0.32 - TIME * 0.28 + sin(p.x * 0.21 + p.y * 0.13) * 0.4;
	float fw = fwidth(ph) + 0.001;
	float crest = smoothstep(0.82 - fw, 0.82 + fw, fract(ph)) * (1.0 - smoothstep(2.0, 40.0, dist));
	col += crest * vec3(0.2, 0.28, 0.3);
	// espuma na beira, indo e voltando
	float edge = 0.7 + 0.45 * sin(TIME * 1.1 + p.x * 0.45 + p.y * 0.4);
	float foam = 1.0 - smoothstep(edge - 0.15, edge + 0.15, dist);
	col = mix(col, vec3(0.86, 0.95, 1.0), foam * 0.9);
	// caminho de brilho da lua (a lua fica em +z, meio para -x)
	float lane = exp(-abs(p.x + p.y * 0.35) * 0.09) * smoothstep(12.0, 40.0, p.y);
	float glit = step(0.9, fract(sin(dot(floor(p * vec2(1.5, 0.6)), vec2(12.9, 78.2))) * 43758.5 + TIME * 0.6));
	glit *= 1.0 - smoothstep(0.3, 0.8, max(fwidth(p.x) * 1.5, fwidth(p.y) * 0.6));
	col += lane * (0.12 + glit * 0.5) * vec3(0.9, 0.9, 0.8);
	ALBEDO = col;
}
"""

## Fachada de prédio com janelas (uma por "sala" de 1,8 x 3,2 m), umas acesas e outras
## não. Usa a posição no mundo (os .glb vêm sem UV). Longe, onde as janelas ficariam
## menores que um pixel, o desenho vira a cor média para não piscar (antisserrilhado).
const BUILDING := """
shader_type spatial;
uniform vec3 wall : source_color = vec3(0.26, 0.27, 0.36);
uniform float seed = 0.0;
uniform float lit_ratio = 0.45;
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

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
"""

## Asfalto da rua: faixa amarela tracejada no meio, faixas brancas na beira e a faixa
## de pedestre na frente do bar. Rua ao longo de x, entre z_min e z_max.
const ROAD := """
shader_type spatial;
uniform float z_min = 9.0;
uniform float z_max = 15.0;
uniform float cross_x = 3.0;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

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
"""


static func material(code: String, params := {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Versão pré-calculada do piso de caquinhos (mesmo algoritmo do shader FLOOR), para
## GPUs fracas: uma textura 256² que repete a cada 2,5 m (8 células, bordas cíclicas).
static func floor_texture_material() -> StandardMaterial3D:
	var cells := 8
	var res := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var pts := []
	var cols := []
	for y in cells:
		for x in cells:
			pts.append(Vector2(x + rng.randf_range(0.08, 0.92), y + rng.randf_range(0.08, 0.92)))
			var c := Color(0.72, 0.16, 0.12).lerp(Color(0.6, 0.11, 0.09), rng.randf())
			if rng.randf() < 0.08:
				c = Color(0.85, 0.75, 0.62)
			cols.append(c * rng.randf_range(0.9, 1.1))
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var grout := Color(0.86, 0.82, 0.74)
	for py in res:
		for px in res:
			var uv := Vector2(px, py) * cells / float(res)
			var cx := int(uv.x)
			var cy := int(uv.y)
			var d1 := 99.0
			var d2 := 99.0
			var id := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var gx := posmod(cx + ox, cells)
					var gy := posmod(cy + oy, cells)
					var p: Vector2 = pts[gy * cells + gx] + Vector2(cx + ox - gx, cy + oy - gy)
					var d := uv.distance_squared_to(p)
					if d < d1:
						d2 = d1
						d1 = d
						id = gy * cells + gx
					elif d < d2:
						d2 = d
			var edge := sqrt(d2) - sqrt(d1)
			img.set_pixel(px, py, grout.lerp(cols[id], smoothstep(0.035, 0.08, edge)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_world_triplanar = true
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * (3.2 / cells)
	m.roughness = 0.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	return m
