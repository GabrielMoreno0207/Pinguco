shader_type spatial;
// Mar da praia: plano enorme com ondas chegando, espuma na beira da areia e o brilho
// da lua. A areia é o retângulo sand_min..sand_max (x, z) e a espuma acompanha a borda.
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
