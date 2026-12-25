shader_type spatial;
// 주인공 전용 : 피부, 천, 머리카락, 가죽, 광택 재질을 한 번에 처리
// UV.x = 색칠 마스크, 1-UV.y = 재질 번호(0 피부 .2 천 .4 머리 .6 가죽 .8 광택 1 얼굴)
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D face_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float blink = 0.0;
uniform float wind = 0.5;
uniform float side = 0.0;
varying float mat_id;
varying float v_mat;
varying float v_gloss;
varying vec3 v_tan;
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void vertex() {
	mat_id = 1.0 - UV.y;
	if (abs(mat_id - 0.4) < 0.05) {
		float a = clamp(1.0 - UV2.y, 0.0, 1.0); a *= a;
		float ph = TIME * (4.0 + 4.0 * wind) + UV2.x * 3.0 - a * 2.5;
		VERTEX.z += a * (0.035 * wind + 0.016 * sin(ph) * (0.35 + wind));
		VERTEX.y += a * (0.022 * wind + 0.010 * sin(ph + 1.3) * wind);
		VERTEX.x += a * (side * 0.05 + 0.008 * cos(ph * 0.8));
	}
}
void fragment() {
	vec3 c = lin(COLOR.rgb) * mix(vec3(1.0), tint.rgb, UV.x);
	float gl = 0.0; float rough = 1.0;
	if (mat_id > 0.95 || mat_id < 0.05) {
		if (mat_id > 0.95) {
			vec4 f = texture(face_tex, vec2(UV2.x * 0.5 + step(0.5, blink) * 0.5, UV2.y));
			c = mix(c, f.rgb, f.a); gl = 0.10;
		}
	} else if (abs(mat_id - 0.2) < 0.05) {
		float w = texture(noise_tex, UV2 * vec2(9.0, 9.0)).r; float k = sin(UV2.x * 900.0 + sin(UV2.y * 900.0) * 1.2) * 0.5 + 0.5;
		float fade = clamp(1.0 - fwidth(UV2.y) * 260.0, 0.0, 1.0);
		c *= 0.94 + 0.10 * w; c *= 1.0 - 0.10 * k * fade;
	} else if (abs(mat_id - 0.4) < 0.05) {
		c *= 0.90 + 0.16 * texture(noise_tex, vec2(UV2.x * 3.0, UV2.y * 0.10)).r;
	} else if (abs(mat_id - 0.6) < 0.05) { gl = 0.22; c *= 0.90 + 0.18 * texture(noise_tex, UV2 * 4.0).r; }
	else if (abs(mat_id - 0.8) < 0.05) { gl = 0.75; }
	v_mat = (mat_id > 0.95 || mat_id < 0.05) ? 0.0 : mat_id;
	v_gloss = gl;
	v_tan = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = rough;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	bool skin = v_mat < 0.05; bool hair = abs(v_mat - 0.4) < 0.05;
	float w = smoothstep(-0.22, 0.62, ndl);
	vec3 dif = vec3(w);
	// 피부는 그늘 경계가 붉게 비쳐 보이도록
	if (skin) dif = mix(vec3(w), vec3(smoothstep(-0.42, 0.55, ndl), smoothstep(-0.24, 0.62, ndl), smoothstep(-0.18, 0.66, ndl)), 0.85);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	if (hair) {
		float th = dot(normalize(v_tan - NORMAL * 0.35), h); float s = pow(sqrt(max(1.0 - th * th, 0.0)), 70.0);
		SPECULAR_LIGHT += s * 0.16 * vec3(1.0, 0.80, 0.62) * ATTENUATION * LIGHT_COLOR / PI * smoothstep(-0.1, 0.5, ndl);
	} else if (v_gloss > 0.0) {
		float s = pow(max(dot(NORMAL, h), 0.0), mix(22.0, 110.0, v_gloss)); SPECULAR_LIGHT += s * v_gloss * ATTENUATION * LIGHT_COLOR / PI * 0.9;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6) * clamp(0.45 - dot(VIEW, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += rim * ATTENUATION * LIGHT_COLOR * 0.60;
}
