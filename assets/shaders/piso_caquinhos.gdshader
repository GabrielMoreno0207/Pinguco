shader_type spatial;
// Piso de caquinhos vermelhos (o chão original do boteco).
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
