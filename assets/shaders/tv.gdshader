shader_type spatial;
// Tela da TV: transmissão de futebol vista de cima. Gramado em faixas com todas as
// linhas (áreas, círculo central, gols), dois times de 10 que correm atrás da bola, placar
// no canto e selo AO VIVO piscando. `goal` (0..1) é a festa do gol; `crt` liga cantos
// redondos, linhas de varredura e escurecido de tubo.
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
