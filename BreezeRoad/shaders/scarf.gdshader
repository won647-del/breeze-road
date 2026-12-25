shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float wind = 0.5;   // 속도에 따라 펄럭임
uniform float side = 0.0;
void vertex() {
	float t = UV.x; float k = 1.0 - UV.y;
	float ph = TIME * (5.0 + 5.0 * wind) - t * 7.0 + k * 1.9;
	float droop = mix(0.62, 0.10, clamp(wind, 0.0, 1.0));
	VERTEX.y += -t * t * droop + sin(ph) * 0.055 * t * (0.4 + wind) + 0.03 * t;
	VERTEX.x += cos(ph * 0.8 + 1.0) * 0.045 * t * (0.4 + wind) + side * t * t * 0.25 + (k - 0.5) * 0.10 * t;
	VERTEX.z *= mix(0.62, 1.0, clamp(wind, 0.0, 1.0));
	NORMAL = normalize(vec3(0.25 * cos(ph), 1.0, 0.55 * cos(ph)));
}
void fragment() { ALBEDO = COLOR.rgb * tint.rgb; NORMAL = FRONT_FACING ? NORMAL : -NORMAL; ROUGHNESS = 1.0; }
void light() {
	DIFFUSE_LIGHT += smoothstep(-0.4, 0.8, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += pow(clamp(-dot(VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0) * 0.4 * LIGHT_COLOR / PI;
}
