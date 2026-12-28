shader_type spatial;
// One mesh, one material, one atlas for all 136 tiles.
// Vertex colour: R = jade back, G = printed face.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D engraving : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 ivory : source_color = vec3(0.90, 0.845, 0.735);
uniform vec3 jade_dark : source_color = vec3(0.012, 0.20, 0.115);
uniform vec3 jade_light : source_color = vec3(0.07, 0.42, 0.26);
uniform vec3 glow_color : source_color = vec3(1.0, 0.70, 0.26);

instance uniform float face = 34.0;
instance uniform float glow = 0.0;
instance uniform float dim = 0.0;
instance uniform float rack = 0.0; // 1 on the player's own tiles: even, glare-free light

varying vec3 local_pos;
varying vec4 mask;
varying vec3 home;

void vertex() {
	local_pos = VERTEX;
	mask = COLOR;
	home = NODE_POSITION_WORLD;
}

float veins(vec3 p) {
	vec3 q = p * 6.0 + vec3(home.x * 2.3, 0.0, home.z * 2.9);
	float n = sin(q.x + 1.7 * sin(q.z * 1.3 + q.y)) + 0.6 * sin(q.z * 2.1 + 1.3 * sin(q.x * 1.9));
	return smoothstep(-1.6, 1.6, n) * 0.55;
}

void fragment() {
	vec2 cell = vec2(mod(face, 8.0), floor(face / 8.0));
	vec2 grid = vec2(8.0, 6.0);
	vec2 uv = (cell + clamp(UV, 0.004, 0.996)) / grid;
	vec4 ink = texture(faces, uv);
	float printed = step(0.5, mask.g);
	float jade = step(0.5, mask.r);
	float a = ink.a * printed;
	vec3 body = mix(ivory, mix(jade_dark, jade_light, veins(local_pos)), jade);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(body, ink.rgb, a) * (1.0 - 0.45 * dim);
	if (printed > 0.5) {
		vec3 n = texture(engraving, uv).xyz * 2.0 - 1.0;
		// Tangent frame of the flat face: +X right, -Z up, +Y out.
		vec3 obj = normalize(vec3(n.x * 0.9, max(n.z, 0.35), -n.y * 0.9));
		vec3 flat_n = (VIEW_MATRIX * MODEL_MATRIX * vec4(obj, 0.0)).xyz;
		NORMAL = normalize(mix(NORMAL, normalize(flat_n), step(0.02, abs(n.x) + abs(n.y))));
	}
	ROUGHNESS = mix(mix(0.26, 0.17, jade), 0.75, a);
	SPECULAR = mix(0.5, 0.12, a) * (1.0 - 0.75 * rack * printed);
	ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.5), rack * printed);
	// Thin material lets a little light through at grazing angles.
	vec3 through = mix(vec3(0.30, 0.20, 0.10), vec3(0.03, 0.22, 0.12), jade) * rim * 0.35;
	float edge = max(smoothstep(0.40, 0.5, abs(UV.x - 0.5)), smoothstep(0.42, 0.5, abs(UV.y - 0.5)));
	EMISSION = through * (1.0 - dim) + glow_color * glow * (0.10 + 0.9 * mix(0.5, edge, printed));
}
