shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, fog_disabled;
// Lit carriage windows at night, with the people inside seen as soft dark shapes. Put on by
// CarriageWindows as the material_overlay of every mesh of a carriage whose name starts with "Windows",
// so it works on your own models too. It adds light to the glass under it: where someone is, less.
//
// The people are flat cut-outs standing where they are in the carriage, behind the glass, so they move
// against the window frames as the view goes by. (Not decals: those are not drawn in web builds.)

global uniform float night_lights;

const int MOST_PEOPLE = 12;

uniform vec3 warm_color : source_color = vec3(1.0, 0.66, 0.32);
uniform float brightness = 1.15;
// How much of the light a person near the glass keeps out.
uniform float person_dark : hint_range(0.0, 1.0) = 0.88;

// Set by CarriageWindows. The mesh's own space to the carriage's (metres, -Z the front).
uniform mat4 to_car = mat4(1.0);
// Lowest and highest glass (m above the rails).
uniform vec2 glass_span = vec2(2.8, 3.6);
// Each person: where they are in the carriage (x, z), the middle of their head (y) and their size (w).
uniform vec4 people[MOST_PEOPLE];
uniform int people_count = 0;

varying vec3 at_car;
varying vec3 eye_car;

void vertex() {
	at_car = (to_car * vec4(VERTEX, 1.0)).xyz;
	eye_car = (to_car * inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// How much of a point is covered by someone whose head is at the origin (metres, y up).
float person(vec2 p, float soft) {
	float head = length(p * vec2(1.0, 0.82)) - 0.105;
	// Shoulders and body, going on down.
	vec2 q = abs(p - vec2(0.0, -1.02)) - vec2(0.07, 0.7);
	float body = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.12;
	float neck = max(abs(p.x) - 0.05, abs(p.y + 0.14) - 0.09);
	return 1.0 - smoothstep(-soft, soft, min(min(head, body), neck));
}

void fragment() {
	float up = clamp((at_car.y - glass_span.x) / max(glass_span.y - glass_span.x, 0.01), 0.0, 1.0);
	vec3 way = normalize(at_car - eye_car);
	float light = mix(0.7, 1.1, up); // The lamps are in the ceiling.
	float dark = 0.0;
	float soft = 0.02 + length(fwidth(at_car)) * 0.7;
	if (abs(way.x) > 0.05) {
		for (int i = 0; i < people_count; i++) {
			vec4 who = people[i];
			float deep = (who.x - at_car.x) / way.x;
			if (deep < 0.0) {
				continue;
			}
			vec3 there = at_car + way * deep;
			// Softer and paler further in.
			float inside = abs(who.x - at_car.x);
			float covered = person((there.zy - who.zy) / who.w, soft + inside * 0.012);
			dark = max(dark, covered * mix(1.0, 0.55, clamp((inside - 0.4) / 1.8, 0.0, 1.0)));
		}
	}
	ALBEDO = warm_color * brightness * light * (1.0 - dark * person_dark) * smoothstep(0.1, 0.9, night_lights);
	ALPHA = 1.0;
}
