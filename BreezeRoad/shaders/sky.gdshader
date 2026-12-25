shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform vec3 g_sun_dir;
global uniform vec4 g_sun_col : source_color;
global uniform vec4 g_sky_hor : source_color;
global uniform vec4 g_sky_top : source_color;
global uniform float g_night;
uniform vec4 mid : source_color = vec4(1.0);
uniform vec4 cloud_lit : source_color = vec4(1.0);
uniform vec4 cloud_dark : source_color = vec4(0.8, 0.8, 0.9, 1.0);
uniform vec4 hill_far : source_color = vec4(0.6, 0.7, 0.8, 1.0);
uniform vec3 moon_dir = vec3(-0.4, 0.5, -0.7);
uniform float sea = 0.0;
uniform float snow = 0.0;
uniform float cover = 0.5;
uniform float drift = 0.0;
varying vec3 dir;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.545); }
void vertex() { dir = VERTEX; }
float cl(vec2 p) { return texture(noise_tex, p * 0.8).b * 0.72 + texture(noise_tex, p * 2.7 + 0.3).g * 0.24 + texture(noise_tex, p * 7.0).g * 0.04; }
void fragment() {
	vec3 d = normalize(dir); float y = d.y;
	vec3 c = mix(g_sky_hor.rgb, mid.rgb, smoothstep(0.0, 0.20, y)); c = mix(c, g_sky_top.rgb, smoothstep(0.10, 0.62, y));
	float s = max(dot(d, g_sun_dir), 0.0);
	float day = 1.0 - g_night;
	c += g_sun_col.rgb * (pow(s, 6.0) * 0.16 + pow(s, 48.0) * 0.30) * day;
	c = mix(c, vec3(1.0, 0.97, 0.86) * 1.7, smoothstep(0.99885, 0.9992, s) * day);
	// 별과 은하수
	if (g_night > 0.02 && y > 0.0) {
		vec2 sp = vec2(atan(d.x, -d.z) * 60.0, asin(y) * 60.0); vec2 id = floor(sp); vec2 f = fract(sp) - 0.5;
		float h = hash(id); vec2 o = vec2(hash(id + 5.0), hash(id + 9.0)) * 0.6 - 0.3; f.x *= sqrt(1.0 - y * y);
		float st = smoothstep(0.10 * (0.4 + h), 0.0, length(f - o)) * step(0.80, h) * (0.55 + 0.45 * sin(TIME * (1.0 + 3.0 * h) + h * 50.0));
		float mw = exp(-pow(dot(d, normalize(vec3(0.55, -0.42, 0.62))) * 3.6, 2.0)) * texture(noise_tex, d.xz * 0.6).b;
		c += (vec3(1.0, 0.96, 0.88) * st * (1.0 + 1.6 * step(0.96, h)) + vec3(0.30, 0.32, 0.55) * mw * 0.42) * g_night * smoothstep(0.0, 0.25, y);
		float m = dot(d, normalize(moon_dir));
		c = mix(c, vec3(1.0, 0.96, 0.84) * (1.05 + 0.25 * texture(noise_tex, d.xy * 5.0).g), smoothstep(0.99845, 0.99865, m) * g_night);
		c += vec3(0.45, 0.50, 0.75) * pow(max(m, 0.0), 60.0) * 0.40 * g_night;
		float au = texture(noise_tex, vec2(d.x * 0.35 + TIME * 0.004, 0.2)).g; float band = smoothstep(0.10, 0.0, abs(y - 0.30 - (au - 0.5) * 0.5)) + 0.55 * smoothstep(0.34, 0.0, y - 0.30 - (au - 0.5) * 0.5) * step(0.30 + (au - 0.5) * 0.5, y);
		c += mix(vec3(0.15, 0.95, 0.65), vec3(0.55, 0.35, 0.95), smoothstep(0.25, 0.62, y)) * band * snow * g_night * 0.42 * (0.5 + texture(noise_tex, vec2(d.x * 3.0 - TIME * 0.01, 0.6)).g);
	}
	// 뭉게구름
	if (y > 0.015) {
		vec2 p = d.xz / (y + 0.22) * 0.105 + vec2(drift, drift * 0.4);
		float n = cl(p); float th = mix(0.74, 0.50, cover);
		float a = smoothstep(th, th + 0.17, n) * smoothstep(0.015, 0.14, y);
		float n2 = cl(p + normalize(g_sun_dir.xz + vec2(0.001)) * 0.018 + vec2(0.0, 0.004));
		float lit = clamp(0.60 + (n - n2) * 5.0 - (n - th) * 0.9, 0.0, 1.0);
		vec3 cc = mix(cloud_dark.rgb, cloud_lit.rgb, lit) + g_sun_col.rgb * pow(s, 10.0) * 0.30 * (1.0 - a * 0.6) * day;
		c = mix(c, cc, a * 0.93);
	}
	// 겹겹이 멀어지는 산
	float az = atan(d.x, -d.z);
	float open_sea = sea * smoothstep(0.02, 0.35, az) * (1.0 - smoothstep(2.7, 3.1, az));
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float r = texture(noise_tex, vec2(az * 0.1591549 * (1.0 + fi) + fi * 0.37, 0.13 + fi * 0.29)).g * 0.75 + texture(noise_tex, vec2(az * 0.6366198 + fi * 0.2, 0.71)).b * 0.25;
		float hh = (0.030 + r * (0.150 - 0.036 * fi)) * mix(1.0, 1.35, snow) * (1.0 - open_sea * (0.93 - 0.05 * fi)) - 0.012;
		vec3 hc = mix(hill_far.rgb, g_sky_hor.rgb, 0.68 - 0.20 * fi);
		hc = mix(hc, mix(g_sky_hor.rgb, vec3(0.95, 0.97, 1.0) * (0.25 + 0.75 * day), 0.5), snow * smoothstep(0.45, 0.9, y / max(hh, 0.001)) * 0.8);
		hc = mix(hc, g_sky_hor.rgb, smoothstep(0.05, -0.01, y) * 0.75);
		c = mix(c, hc, smoothstep(0.0025, -0.0025, y - hh));
	}
	c = mix(c, g_sky_hor.rgb, smoothstep(0.012, -0.02, y));
	ALBEDO = c * mix(1.30, 1.0, g_night);
}
