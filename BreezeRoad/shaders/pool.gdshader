shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;
// 밤에 가로등 아래 바닥을 물들이는 불빛
global uniform float g_night;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.72, 0.36) * pow(max(1.0 - r, 0.0), 1.35) * g_night * 1.25;
}
