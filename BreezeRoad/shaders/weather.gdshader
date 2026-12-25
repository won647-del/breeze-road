shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// 카메라 둘레 상자 안에서 끝없이 도는 꽃잎·낙엽·눈·반딧불
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 cam;
uniform vec3 box = vec3(32.0, 16.0, 32.0);
uniform vec3 vel = vec3(1.2, -0.9, 0.4);
uniform float t = 0.0;
uniform float amount = 0.5;
uniform float size = 0.09;
uniform float tumble = 1.0;
uniform float swirl = 0.7;
uniform bool firefly = false;
uniform vec4 col_a : source_color = vec4(1.0);
uniform vec4 col_b : source_color = vec4(1.0);
uniform float light_amount = 1.0;
varying float fade; varying float seed;
void vertex() {
	vec4 s = INSTANCE_CUSTOM; seed = s.w;
	vec3 p = s.xyz * box + vel * t * (0.7 + 0.6 * s.w);
	p.x += sin(t * 0.9 + s.w * 40.0) * swirl; p.z += cos(t * 0.7 + s.w * 63.0) * swirl; p.y += sin(t * 1.3 + s.x * 30.0) * swirl * 0.35;
	vec3 c = cam + vec3(0.0, 1.5, 0.0);
	p = mod(p - c + box * 0.5, box) - box * 0.5;
	vec3 e = abs(p) / (box * 0.5); fade = (1.0 - smoothstep(0.75, 1.0, max(e.x, max(e.y, e.z)))) * smoothstep(0.5, 1.6, length(p + vec3(0.0, 1.5, 0.0))) * step(fract(s.w * 7.31), amount);
	float a = t * (1.5 + 2.0 * s.y) * tumble + s.w * 20.0; float b = t * (1.1 + 1.7 * s.x) * tumble + s.z * 20.0;
	vec3 v = VERTEX * size * (0.7 + 0.6 * s.z);
	if (tumble > 0.0) { v = vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), 0.0); v = vec3(v.x, v.y * cos(b), v.y * sin(b)); }
	else { v = (INV_VIEW_MATRIX * vec4(v, 0.0)).xyz; }
	VERTEX = p + c + v * step(0.001, fade);
}
void fragment() {
	vec4 q = texture(tex, UV); vec3 c = mix(col_a.rgb, col_b.rgb, seed) * q.rgb;
	if (firefly) { float bl = pow(0.5 + 0.5 * sin(TIME * (1.0 + seed) + seed * 50.0), 2.0); ALBEDO = c * 2.2; ALPHA = q.a * q.a * fade * bl; }
	else { ALBEDO = c * light_amount; ALPHA = q.a * fade; }
}
