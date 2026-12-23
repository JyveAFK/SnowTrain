shader_type spatial;
// The broadleaf trees near the line (Broadleaf, game/scenery/broadleaf.gd). Vertex alpha says
// what is trunk (0) and what is leaf or blossom (1); the leaves take each tree's own colour (the
// instance colour, which Godot multiplies into COLOR).
// Trees shrink away before the distance they are taken down at.

uniform float fade_start = 700.0;
uniform float fade_end = 850.0;
uniform vec3 trunk_color : source_color = vec3(0.3, 0.23, 0.18);

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, distance(base.xz, CAMERA_POSITION_WORLD.xz));
	// A little movement in the crown.
	float sway = VERTEX.y * VERTEX.y * 0.012;
	VERTEX.xz += sway * vec2(sin(TIME * 1.1 + base.x), cos(TIME * 0.9 + base.z));
}

void fragment() {
	ALBEDO = mix(trunk_color, COLOR.rgb, step(0.5, COLOR.a));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
