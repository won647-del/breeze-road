shader_type spatial;
render_mode specular_disabled;
// 집·소품·캐릭터 공용 : UV.x = 색칠 마스크, UV.y = 불빛 마스크
global uniform float g_night;
uniform bool use_instance = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow_day = 0.0;     // 1 이면 낮에도 빛남(음표, 바람 고리)
uniform float glow_power = 1.5;
uniform float spin = 0.0;
uniform float sway = 0.0;
varying vec4 inst;
varying vec3 wn;
void vertex() {
	inst = use_instance ? INSTANCE_CUSTOM : vec4(tint.rgb, 0.0);
	if (spin != 0.0) {
		float ph = MODEL_MATRIX[3].z * 0.35;
		float a = TIME * spin + ph; mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xz = r * VERTEX.xz; NORMAL.xz = r * NORMAL.xz;
		VERTEX.y += sin(TIME * 2.2 + ph * 2.0) * 0.07;
	}
	if (sway != 0.0) { VERTEX.y += sin(TIME * 0.9 + MODEL_MATRIX[3].x) * sway; VERTEX.x += sin(TIME * 0.7 + MODEL_MATRIX[3].x) * VERTEX.y * sway * 0.25; }
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 vc = pow(COLOR.rgb, vec3(2.2));
	if (glow_day > 0.5 && length(VERTEX) < 2.2) discard;
	vec3 c = vc * mix(vec3(1.0), inst.rgb, UV.x);
	float e = 1.0 - UV.y;   // glTF 는 V 가 뒤집혀 저장된다
	float lit = max(g_night, glow_day);
	c = mix(c, mix(vec3(0.20, 0.33, 0.42), c, lit), step(0.95, e) * (1.0 - glow_day));
	c = mix(c, vec3(0.90, 0.94, 1.0), inst.a * smoothstep(0.35, 0.72, wn.y));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = vc * e * lit * glow_power;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += smoothstep(-0.18, 0.75, ndl) * ATTENUATION * LIGHT_COLOR / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * clamp(0.35 - dot(VIEW, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += rim * ATTENUATION * LIGHT_COLOR * 0.55;
}
