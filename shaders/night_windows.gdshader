shader_type spatial;
// Window panes: dark glass by day, most of them warmly lit at night. Used on the buildings'
// placeholder "Windows" meshes (tools/build_buildings.gd). COLOR.r is a different number for
// each window (0 to 1), so each lights up or stays dark as a whole.
//
// night_lights is a global shader parameter (Project Settings > Shader Globals), 0 by day to 1
// at night, set with the time of day (GameSettings.apply_time()).

global uniform float night_lights;

uniform vec3 glass_color : source_color = vec3(0.2, 0.28, 0.36);
uniform vec3 warm_color_a : source_color = vec3(1.0, 0.62, 0.28);
uniform vec3 warm_color_b : source_color = vec3(1.0, 0.82, 0.52);
uniform float lit_share : hint_range(0.0, 1.0) = 0.7;
uniform float brightness = 1.6;

varying flat float roll;

void vertex() {
	// Each building is turned its own way: mixed in, so two alike don't light the same windows.
	// (Its position would do too, but that jumps when the floating origin moves.)
	roll = fract(sin(COLOR.r * 78.233 + MODEL_MATRIX[0].x * 12.9898 + MODEL_MATRIX[0].z * 37.719) * 43758.5453);
}

void fragment() {
	// They come on one by one as it gets dark.
	float on = step(roll, lit_share * smoothstep(0.1, 0.9, night_lights));
	vec3 warm = mix(warm_color_a, warm_color_b, fract(roll * 17.0));
	ALBEDO = mix(glass_color, warm * 0.5, on);
	EMISSION = warm * on * brightness;
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
}
