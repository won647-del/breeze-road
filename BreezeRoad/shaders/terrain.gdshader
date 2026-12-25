shader_type spatial;
render_mode specular_disabled;
global uniform float g_sea;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise_tex, wp.xz / 64.0).g;
	float b = texture(noise_tex, wp.xz / 16.0).r;
	float c = texture(noise_tex, wp.xz / 256.0).g;
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	float grass = COLOR.a;
	col *= mix(vec3(0.84, 0.90, 1.0), vec3(1.12, 1.06, 0.92), smoothstep(0.25, 0.75, a * 0.65 + c * 0.35));
	col *= mix(1.0, 0.86 + 0.28 * b, 0.35 + 0.65 * grass);
	// 바닷가 물결 거품
	float edge = wp.y - g_sea - 0.10 - 0.16 * sin(TIME * 0.8 + a * 9.0) - (b - 0.5) * 0.25;
	float shore = step(UV.x, 0.5);
	col = mix(col * 0.78, col, clamp(smoothstep(0.0, 0.55, edge) + shore, 0.0, 1.0));
	col = mix(col, vec3(0.96, 0.99, 1.0), (1.0 - shore) * smoothstep(0.16, 0.05, abs(edge)) * 0.85);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
void light() {
	DIFFUSE_LIGHT += smoothstep(-0.12, 0.95, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI * 1.05;
	float g = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * clamp(0.3 - dot(VIEW, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += g * ATTENUATION * LIGHT_COLOR * 0.10;
}
