shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_opaque;

uniform vec4 dry_color : source_color = vec4(0.70, 0.53, 0.28, 1.0);
uniform vec4 meadow_color : source_color = vec4(0.31, 0.54, 0.24, 1.0);
uniform float fade_far = 105.0;
global uniform float snow_amount;
global uniform float wetness;
global uniform vec4 foliage_tint : source_color;
global uniform float foliage_tint_amount;
global uniform vec3 player_pos;
global uniform vec3 sun_dir;
global uniform vec4 sun_tint : source_color;
global uniform float sun_amount;

varying vec3 v_world;
varying vec3 v_tint;
varying float v_height;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_tint = COLOR.rgb;
	v_height = UV.y;
	float dist = distance(CAMERA_POSITION_WORLD, v_world);
	float fade = 1.0 - smoothstep(fade_far * 0.76, fade_far, dist);
	vec2 bend = v_world.xz - player_pos.xz;
	float player_dist = length(bend);
	float wind = sin(TIME * 1.8 + v_world.x * 0.35 + v_world.z * 0.24);
	VERTEX.x += wind * 0.13 * v_height * v_height;
	VERTEX.z += cos(TIME * 1.2 + v_world.z * 0.38) * 0.06 * v_height;
	// Pliure locale : transformer la direction monde en axes locaux normalisés.
	if (player_dist > 0.001 && player_dist < 1.4) {
		vec3 push = vec3(bend.x, 0.0, bend.y) / player_dist;
		vec2 local_push = vec2(dot(push, normalize(MODEL_MATRIX[0].xyz)), dot(push, normalize(MODEL_MATRIX[2].xyz)));
		VERTEX.xz += local_push * (1.0 - smoothstep(0.2, 1.4, player_dist)) * v_height * 0.28;
	}
	VERTEX *= fade;
}

void fragment() {
	vec3 base = mix(dry_color.rgb, meadow_color.rgb, v_tint.g);
	base = mix(base, foliage_tint.rgb * 0.66, foliage_tint_amount * 0.35);
	base *= v_tint.r * (0.50 + v_height * 0.65);
	base = mix(base, base * vec3(1.13, 1.07, 0.85), v_tint.b * 0.5);
	base = mix(base, vec3(0.86, 0.91, 0.96), snow_amount * smoothstep(0.45, 1.0, v_height) * 0.8);
	base *= 1.0 - 0.18 * wetness;
	float back = max(dot(normalize(CAMERA_POSITION_WORLD - v_world), -sun_dir), 0.0);
	ALBEDO = base;
	EMISSION = sun_tint.rgb * back * back * sun_amount * v_height * 0.075 * (1.0 - snow_amount);
	// Les brins partagent une normale de prairie, pour rester lumineux sous tous les angles.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
