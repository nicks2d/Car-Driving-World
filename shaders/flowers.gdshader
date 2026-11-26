// Wiesenblumen (MultiMesh, GrassManager): Löwenzahn (gelb), Mohn (rot), Margerite (weiß, gelbe Mitte).
// INSTANCE_CUSTOM.r = Art (0, 0,5, 1), .g = Zufall 0–1. Je Jahreszeit blüht ein anderer Anteil jeder Art (Frühling
// viel Löwenzahn, Sommer Mohn und Margeriten, Herbst wenige, Winter unter Schnee keine); nicht blühende schrumpfen
// weg. Am Rand des Grasbereichs schrumpfen sie wie das Gras. COLOR.r = 1 am Blütenkopf (Form aus UV geschnitten).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float fade_start = 50.0;
uniform float fade_end = 65.0;
uniform vec3 stem_color : source_color = vec3(0.16, 0.3, 0.08);
uniform vec3 dandelion_color : source_color = vec3(1.0, 0.78, 0.08);
uniform vec3 poppy_color : source_color = vec3(0.86, 0.07, 0.04);
uniform vec3 daisy_color : source_color = vec3(0.95, 0.95, 0.9);
uniform vec3 daisy_center : source_color = vec3(1.0, 0.75, 0.1);

global uniform float season_spring;
global uniform float season_autumn;
global uniform float season_winter;
global uniform float snow_cover;
global uniform float weather_wind;
#include "res://shaders/cloud_shadow.gdshaderinc"

varying float kind;
varying float head;
varying float cloud;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	cloud = cloud_shade(origin.xz);
	kind = INSTANCE_CUSTOM.r;
	head = COLOR.r;
	float summer = clamp(1.0 - season_spring - season_autumn - season_winter, 0.0, 1.0);
	// Anteil, der gerade blüht: Löwenzahn, Mohn, Margerite
	vec3 spring_share = vec3(1.0, 0.15, 0.45);
	vec3 summer_share = vec3(0.5, 1.0, 1.0);
	vec3 share = spring_share * season_spring + summer_share * summer + vec3(0.12) * season_autumn;
	float blooming = kind < 0.25 ? share.x : (kind < 0.75 ? share.y : share.z);
	float show = 1.0 - smoothstep(blooming - 0.08, blooming, INSTANCE_CUSTOM.g);
	float distance = length(origin - CAMERA_POSITION_WORLD);
	show *= 1.0 - smoothstep(fade_start, fade_end, distance);
	show *= 1.0 - smoothstep(0.2, 0.5, snow_cover);
	VERTEX *= show;
	// Wind: der Kopf schwankt
	float sway = VERTEX.y * VERTEX.y * weather_wind * 0.05;
	VERTEX.x += sin(TIME * 2.6 + origin.z * 0.5) * sway;
	VERTEX.z += cos(TIME * 2.1 + origin.x * 0.5) * sway * 0.7;
	NORMAL = mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6);
}

void fragment() {
	vec3 color = stem_color;
	if (head > 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		// Blütenform: Löwenzahn rund und fransig, Mohn vier große Blätter, Margerite viele schmale Blätter
		float edge;
		if (kind < 0.25) {
			edge = 0.82 + 0.1 * sin(a * 18.0);
			color = dandelion_color;
		} else if (kind < 0.75) {
			edge = 0.72 + 0.25 * cos(a * 2.0) * cos(a * 2.0);
			color = poppy_color * mix(0.55, 1.0, smoothstep(0.1, 0.4, r));
		} else {
			edge = 0.6 + 0.35 * pow(abs(cos(a * 7.0)), 0.6);
			color = r < 0.28 ? daisy_center : daisy_color;
		}
		if (r > edge) {
			discard;
		}
	}
	ALBEDO = color * (1.0 - cloud * 0.5);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = color * 0.3 * head;
}
