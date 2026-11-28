shader_type spatial;
// Contorno preto do cartum: casca invertida (só as faces de trás, engordadas).
// Engorda pela normal SUAVE da peça, que o importador (tools/godot/toon_import.gd) grava
// na cor do vértice com alfa 0. Sem isso as quinas vivas dos modelos abririam a casca em
// pedaços. Malha sem essa cor (primitivas montadas em código) usa a normal comum.
render_mode unshaded, cull_front;

uniform vec4 cor : source_color = vec4(0.12, 0.07, 0.05, 1.0);
uniform float espessura = 0.012;

void vertex() {
	vec3 n = COLOR.a < 0.5 ? COLOR.rgb * 2.0 - 1.0 : NORMAL;
	VERTEX += normalize(n) * espessura;
}

void fragment() {
	ALBEDO = cor.rgb;
}
