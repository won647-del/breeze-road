shader_type spatial;
render_mode cull_disabled, specular_disabled;
// 나뭇잎·풀·꽃 : 바람에 흔들리고 역광이 비친다
global uniform float g_night;
global uniform float g_wind;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform float sway = 0.012;
uniform float sway_pow = 1.6;
uniform float flutter = 0.03;
uniform float translucency = 0.45;
varying vec4 inst;
varying vec3 wn;
varying float up;
void vertex() {
	inst = INSTANCE_CUSTOM;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = pow(max(VERTEX.y, 0.0), sway_pow);
	float gust = 0.55 + 0.45 * sin(TIME * 0.6 + o.x * 0.049 + o.z * 0.0614);
	vec2 s = vec2(sin(TIME * 1.35 + o.x * 0.21 + o.z * 0.13), cos(TIME * 1.1 + o.z * 0.19)) * h * sway * gust * g_wind;
	s += vec2(h * sway * 0.8 * gust * g_wind, 0.0);
	vec3 f = vec3(sin(TIME * 4.1 + wp.x * 2.3 + wp.y * 3.1), cos(TIME * 3.7 + wp.z * 2.7), sin(TIME * 4.6 + wp.y * 2.0)) * flutter * g_wind * min(h, 1.0);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(s.x, 0.0, s.y)) + f;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	up = VERTEX.y;
}
void fragment() {
	float l = 1.0;
	if (UV.x < 2.0) { vec4 t = texture(leaf_tex, UV); l = t.r * 1.15; ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.42; }
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * inst.rgb * l;
	c = mix(c * vec3(0.90, 0.96, 1.10), c * vec3(1.06, 1.03, 0.90), COLOR.g);
	c = mix(c, vec3(0.90, 0.94, 1.0) * (0.75 + 0.25 * l), inst.a * smoothstep(0.05, 0.75, wn.y + (l - 0.8)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += smoothstep(-0.45, 0.85, ndl) * ATTENUATION * LIGHT_COLOR / PI;
	float back = pow(clamp(-dot(VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += back * translucency * mix(0.35, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
