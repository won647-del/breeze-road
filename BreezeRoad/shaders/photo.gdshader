shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform int mode = 0;
uniform float vignette = 0.28;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb; float l = dot(c, vec3(0.3, 0.59, 0.11));
	if (mode == 1) { c = mix(vec3(l), c, 0.82); c = c * vec3(1.06, 1.0, 0.88) + vec3(0.035, 0.020, 0.030); }
	else if (mode == 2) { c = mix(vec3(l), c, 0.62); c = mix(c, vec3(0.98, 0.93, 0.95), 0.14); }
	else if (mode == 3) { c = vec3(l) * vec3(1.04, 1.0, 0.94); c = smoothstep(vec3(0.02), vec3(0.98), c); }
	vec2 q = UV - 0.5; c *= 1.0 - vignette * smoothstep(0.35, 0.85, length(q * vec2(1.15, 1.0)));
	COLOR = vec4(c, 1.0);
}
