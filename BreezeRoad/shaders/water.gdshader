shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform vec3 g_sun_dir;
global uniform vec4 g_sun_col : source_color;
global uniform vec4 g_sky_hor : source_color;
global uniform vec4 g_sky_top : source_color;
uniform vec4 deep : source_color = vec4(0.05, 0.30, 0.42, 1.0);
uniform vec4 shallow : source_color = vec4(0.24, 0.66, 0.68, 1.0);
uniform float light_amount = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float dist = length(wp - CAMERA_POSITION_WORLD);
	vec2 t = vec2(TIME * 0.012, TIME * 0.008);
	vec2 a = texture(noise_tex, wp.xz / 32.0 + t).rg - 0.5; vec2 b = texture(noise_tex, wp.zx / 16.0 - t * 1.7).rg - 0.5;
	vec2 w = (a + b) * mix(0.34, 0.10, clamp(dist / 260.0, 0.0, 1.0));
	vec3 n = normalize(vec3(w.x, 1.0, w.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = 0.04 + 0.96 * pow(1.0 - max(dot(n, v), 0.0), 4.0);
	vec3 body = mix(shallow.rgb, deep.rgb, smoothstep(0.0, 150.0, dist + a.x * 60.0)) * light_amount;
	vec3 r = reflect(-v, n);
	vec3 sky = mix(g_sky_hor.rgb, g_sky_top.rgb, clamp(r.y * 1.6, 0.0, 1.0));
	vec3 c = mix(body, sky, clamp(fr, 0.0, 0.88));
	float s = max(dot(r, g_sun_dir), 0.0);
	c += g_sun_col.rgb * (pow(s, 260.0) * 3.0 + pow(s, 24.0) * 0.28);
	float cap = smoothstep(0.80, 0.90, texture(noise_tex, wp.xz / 64.0 + t * 0.6).r * 0.6 + texture(noise_tex, wp.xz / 8.0 - t).r * 0.4);
	c = mix(c, vec3(1.0) * (0.35 + 0.6 * light_amount), cap * 0.35 * smoothstep(200.0, 20.0, dist));
	ALBEDO = c;
}
