// Hülle eines Heißluftballons (HotAirBalloons): Farben aus der Punktfarbe (Bahnen und Muster aus dem Seed).
// Feuert der Brenner (burn 0–1, je Ballon), leuchtet die Hülle von innen: unten stark, nach oben schwächer, warm.
// Etwas durchscheinend gegen die Sonne (Stoff).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

instance uniform float burn = 0.0;
uniform vec3 flame_color : source_color = vec3(1.0, 0.62, 0.25);
uniform float envelope_height = 18.0;

varying float height;

void vertex() {
	height = clamp(VERTEX.y / envelope_height, 0.0, 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	// Licht des Brenners von innen: unten hell, oben schwach
	EMISSION = COLOR.rgb * flame_color * burn * mix(2.2, 0.35, height);
	BACKLIGHT = COLOR.rgb * 0.35;
}
