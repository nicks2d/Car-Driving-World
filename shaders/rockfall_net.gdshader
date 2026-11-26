// Steinschlagschutznetz (RockfallNets): Drahtgeflecht als Rautenmuster, dazu Stahlseile längs und quer.
// UV = Meter (längs, hangaufwärts) für das Geflecht, UV2 = Seilraster (ganze Zahlen = Seil).
// Das Muster wird geglättet (fwidth): in der Ferne bleibt statt flimmernder Linien ein leichter Metallschleier.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 wire_color : source_color = vec3(0.4, 0.41, 0.42);
uniform vec3 cable_color : source_color = vec3(0.26, 0.27, 0.28);
// Maschenweite (m) und halbe Drahtstärke (Anteil der Masche)
uniform float cell = 0.32;
uniform float wire = 0.035;
// Halbe Seilstärke (Anteil des Seilabstands)
uniform float cable = 0.004;

global uniform float snow_cover;

// Deckung einer Linienschar bei ganzen Zahlen von x (halbe Breite hw), geglättet
float lines(float x, float hw) {
	float d = abs(fract(x + 0.5) - 0.5);
	float w = fwidth(x);
	float c = 1.0 - smoothstep(hw - w, hw + w, d);
	// Sehr weit weg (mehrere Linien pro Pixel): mittlere Deckung statt Flimmern
	return mix(c, 2.0 * hw, smoothstep(0.3, 0.6, w));
}

void fragment() {
	float mesh_a = lines((UV.x + UV.y) / cell, wire);
	float mesh_b = lines((UV.x - UV.y) / cell, wire);
	float wires = max(mesh_a, mesh_b);
	float cables = max(lines(UV2.x, cable), lines(UV2.y, cable * 1.3));
	float a = max(wires * 0.75, cables * 0.9);
	if (a < 0.01) {
		discard;
	}
	vec3 color = mix(wire_color, cable_color, step(wires * 0.75, cables * 0.9));
	// Im Winter etwas Schnee in den Maschen
	color = mix(color, vec3(0.9), snow_cover * 0.35);
	ALBEDO = color;
	METALLIC = 0.35;
	ROUGHNESS = 0.6;
	ALPHA = a;
}
