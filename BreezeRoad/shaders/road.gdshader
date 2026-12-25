shader_type spatial;
render_mode specular_disabled;
// UV.x = 도로 폭(m, 중앙 0) UV.y = 진행거리(m) / UV2.x = 벽돌길 정도 / COLOR = 떨어진 꽃잎·낙엽 색(a=양)
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D petal_tex : repeat_enable, filter_linear_mipmap;
global uniform float g_night;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 scatter(vec2 p, float amount, float size, vec3 col, vec3 base) {
	vec2 g = p / size; vec2 id = mod(floor(g), 64.0); vec2 f = fract(g) - 0.5;
	float r = hash(id); float a = r * 6.283; vec2 o = (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.5;
	f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (f - o) / 0.55;
	float m = (abs(f.x) < 0.5 && abs(f.y) < 0.5) ? texture(petal_tex, f + 0.5).a : 0.0;
	m *= step(1.0 - amount, hash(id + 11.3));
	return mix(base, col * (0.78 + 0.4 * r), m);
}
void fragment() {
	vec3 PC = pow(COLOR.rgb, vec3(2.2));
	vec2 p = UV; float br = UV2.x;
	float n1 = texture(noise_tex, p / 16.0).g; float n2 = texture(noise_tex, p / 2.0).r;
	vec3 asphalt = mix(vec3(0.225, 0.222, 0.245), vec3(0.315, 0.300, 0.305), n1) * (0.86 + 0.28 * n2);
	float x = abs(p.x);
	float worn = smoothstep(0.20, 0.62, n2 * 0.55 + n1 * 0.5);
	float ln = smoothstep(0.075, 0.055, abs(x - 2.62));
	float dash = smoothstep(0.065, 0.045, x) * step(fract(p.y / 8.0), 0.42);
	asphalt = mix(asphalt, vec3(0.86, 0.83, 0.76), max(ln, dash) * worn * 0.85);
	// 벽돌길
	vec2 q = vec2(p.x / 0.5, p.y / 0.25); q.x += 0.5 * mod(floor(q.y), 2.0); vec2 id = vec2(floor(q.x), mod(floor(q.y), 256.0)); vec2 f = fract(q);
	vec2 aa = fwidth(vec2(p.x / 0.5, p.y / 0.25));
	float e = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y));
	float mort = smoothstep(0.03, 0.10 + max(aa.x, aa.y), e);
	vec3 brick = mix(vec3(0.56, 0.44, 0.38), vec3(0.70, 0.60, 0.50), hash(id)) * (0.88 + 0.24 * n2);
	brick = mix(vec3(0.42, 0.37, 0.33), brick, mix(mort, 0.85, clamp(max(aa.x, aa.y) * 1.6, 0.0, 1.0)));
	float curb = smoothstep(2.60, 2.64, x);
	brick = mix(brick, vec3(0.70, 0.67, 0.62) * (0.9 + 0.2 * n2) * mix(0.75, 1.0, smoothstep(0.02, 0.06, fract(p.y / 0.8))), curb);
	vec3 c = mix(asphalt, brick, smoothstep(0.35, 0.65, br + (n1 - 0.5) * 0.4));
	float side = smoothstep(0.6, 3.0, x + (n1 - 0.5) * 2.0);
	float am = COLOR.a * (0.10 + 0.90 * side);
	c = scatter(p, am * 0.8, 0.20, PC, c);
	c = scatter(p + 3.7, am * 0.6, 0.31, PC * 0.94, c);
	c = mix(c, PC, smoothstep(0.55, 0.95, UV2.y * (0.35 + 0.9 * side) * (0.6 + 0.8 * n1)));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	ALPHA = smoothstep(3.12, 2.92, x + (n2 - 0.5) * 0.30 * (1.0 - br));
}
void light() { DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.9 + 0.12, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI; }
