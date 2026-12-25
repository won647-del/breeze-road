class_name Sky3D
extends Node3D
## 하늘, 해와 달, 안개, 날씨. hour(0~24)가 흐르면 모든 색이 따라 바뀐다.

# 시각: [하늘위, 중간, 지평선, 햇빛색, 햇빛세기, 그늘색, 그늘세기, 밤, 구름밝은면, 구름그늘, 먼산]
const KEYS: Array[Array] = [
	[0.0, "0c1538", "1a2a5c", "35497e", "8fa8e8", 0.42, "5a6cae", 0.62, 1.0, "4a5a90", "202c5a", "141f4a"],
	[4.6, "0f1a42", "24356c", "4d5f96", "8fa8e8", 0.40, "5f70b0", 0.62, 1.0, "55659c", "26335f", "18244e"],
	[5.9, "4f6cb0", "b9a2c8", "ffc3a2", "ffb48c", 0.55, "a59cc8", 0.70, 0.45, "ffd2c4", "9a90bc", "6b74a8"],
	[7.4, "4f98dc", "9fd0ee", "f6ead2", "ffe6bc", 1.10, "b4c4e0", 0.68, 0.0, "fffaf0", "b8c8e0", "7ba0c4"],
	[12.0, "3a8ade", "86c4f0", "d4ecf4", "fff4de", 1.30, "b6cbe8", 0.70, 0.0, "ffffff", "b9cde6", "6f9cc6"],
	[15.8, "4a96dc", "a0d0ea", "ffecc8", "ffe2ae", 1.28, "bcc8e0", 0.68, 0.0, "fffaee", "c0c6dc", "7a9cc0"],
	[17.4, "5a8ace", "e8c4b4", "ffd08c", "ffc684", 1.28, "c0b4d0", 0.66, 0.0, "fff0d6", "c8a8b8", "8f86ae"],
	[18.5, "4f62a8", "e58f8c", "ffaa62", "ff9a58", 1.12, "ac98c4", 0.64, 0.18, "ffc89a", "a0709a", "7a6296"],
	[19.3, "303a80", "9a6aa4", "f0897a", "f08a78", 0.55, "8278b8", 0.62, 0.62, "f0a0a0", "5c4c88", "4a4482"],
	[20.3, "121c4c", "2c3a78", "5a5a96", "8fa4e4", 0.36, "606fb4", 0.62, 1.0, "5c6698", "27315f", "1c2654"],
	[24.0, "0c1538", "1a2a5c", "35497e", "8fa8e8", 0.42, "5a6cae", 0.62, 1.0, "4a5a90", "202c5a", "141f4a"]]
const HOURS_PER_SEC := 1.0 / 27.0

var hour := 16.7
var fixed := false
var env := Environment.new()
var sun := DirectionalLight3D.new()
var night := 0.0
var dome: MeshInstance3D
var dome_mat := ShaderMaterial.new()
var sea: MeshInstance3D
var sea_mat := ShaderMaterial.new()
var weather: MultiMeshInstance3D
var flies: MultiMeshInstance3D
var _t := 0.0
var _region := Vector3.ZERO
var _keys: Array[Array] = []


func _ready() -> void:
	for k in KEYS:
		var r: Array = []
		for v: Variant in k: r.append(Color(v as String) if v is String else v)
		_keys.append(r)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_exposure = 1.28
	env.tonemap_white = 2.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 1.35
	env.fog_density = 0.94
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.18
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.6
	add_child(sun)
	var noise: Texture2D = load("res://textures/noise.png")
	dome = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 900.0
	sp.height = 1800.0
	sp.radial_segments = 48
	sp.rings = 32
	dome.mesh = sp
	dome_mat.shader = load("res://shaders/sky.gdshader")
	dome_mat.set_shader_parameter("noise_tex", noise)
	dome.material_override = dome_mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	add_child(dome)
	sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1700, 1700)
	sea.mesh = pm
	sea_mat.shader = load("res://shaders/water.gdshader")
	sea_mat.set_shader_parameter("noise_tex", noise)
	sea.material_override = sea_mat
	sea.position.y = Road.SEA
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	weather = _swarm(420, load("res://textures/petal.png"))
	flies = _swarm(90, load("res://textures/dot.png"))
	_wp(flies, {"firefly": true, "tumble": 0.0, "size": 0.16, "box": Vector3(32, 6, 32), "vel": Vector3(0.12, 0.05, -0.1), "swirl": 1.6, "col_a": Color("ffe98a"), "col_b": Color("c9ff9a")})


func _swarm(n: int, tex: Texture2D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = n
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/weather.gdshader")
	m.set_shader_parameter("tex", tex)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)
	add_child(mi)
	return mi


func _wp(n: MultiMeshInstance3D, p: Dictionary) -> void:
	for k: String in p: (n.material_override as ShaderMaterial).set_shader_parameter(k, p[k])


func sun_dir() -> Vector3:
	## 해는 뒤에서 떠서 달리는 앞쪽(바다 쪽)으로 진다
	var h := clampf((hour - 5.6) / 13.6, 0.0, 1.0)
	var az := lerpf(-2.5, 0.42, h)
	var el := maxf(sin(h * PI) * 1.02, 0.075)
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)).normalized()


func step(delta: float, cam: Vector3, u: float, speed: float) -> void:
	_t += delta
	if not fixed:
		var slow := 0.62 if hour > 16.4 and hour < 19.6 else (1.5 if hour > 21.5 or hour < 4.5 else 1.0)
		hour = fposmod(hour + delta * HOURS_PER_SEC * slow, 24.0)
	var i := 0
	while i < _keys.size() - 2 and hour >= _keys[i + 1][0]: i += 1
	var a := _keys[i]
	var b := _keys[i + 1]
	var f := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
	var c := func(k: int) -> Color: return (a[k] as Color).lerp(b[k], f)
	var n := func(k: int) -> float: return lerpf(a[k], b[k], f)
	night = n.call(8)
	var hor: Color = c.call(3)
	var top: Color = c.call(1)
	var lit: Color = c.call(4)
	var snow := Road.region_weight(u, 4)
	var coast := Road.region_weight(u + 40.0, 1)
	var forest := Road.region_weight(u, 3)
	hor = hor.lerp(Color(hor.v * 0.93, hor.v * 0.95, hor.v), snow * 0.45)
	var sd := sun_dir()
	var moon := Vector3(-0.42, 0.50, -0.76).normalized()
	var use_moon := hour > 19.6 or hour < 5.2
	var ld := moon if use_moon else sd
	var fade := clampf(minf(absf(hour - 19.6), absf(hour - 5.2)) / 0.35, 0.0, 1.0)
	sun.light_color = lit
	sun.light_energy = n.call(5) * 0.84 * fade * (1.0 - 0.15 * snow)
	sun.visible = sun.light_energy > 0.01
	if ld.y > 0.02: sun.look_at_from_position(ld * 50.0, Vector3.ZERO, Vector3.UP if absf(ld.y) < 0.98 else Vector3.RIGHT)
	env.background_color = hor
	env.ambient_light_color = c.call(6)
	env.ambient_light_energy = n.call(7) * 1.42
	env.fog_light_color = hor
	env.fog_depth_end = lerpf(300.0, 230.0, snow)
	env.fog_depth_begin = lerpf(30.0, 14.0, maxf(snow, forest * 0.5))
	env.glow_intensity = lerpf(0.5, 0.85, night)
	env.adjustment_saturation = lerpf(1.04, 0.84, night)
	var R := RenderingServer
	R.global_shader_parameter_set("g_night", night)
	R.global_shader_parameter_set("g_sun_dir", ld)
	R.global_shader_parameter_set("g_sun_col", lit * (1.0 if not use_moon else 0.45))
	R.global_shader_parameter_set("g_sky_hor", hor)
	R.global_shader_parameter_set("g_sky_top", top)
	R.global_shader_parameter_set("g_wind", 0.8 + 0.5 * sin(_t * 0.13) * sin(_t * 0.071))
	var pal := {"mid": c.call(2), "cloud_lit": c.call(9), "cloud_dark": c.call(10), "hill_far": c.call(11), "sea": coast, "snow": snow, "cover": 0.46 + 0.16 * sin(_t * 0.011 + 1.0) + snow * 0.12, "drift": _t * 0.0011, "moon_dir": moon}
	for k: String in pal: dome_mat.set_shader_parameter(k, pal[k])
	var amb := env.ambient_light_color * env.ambient_light_energy * 0.8 + lit * sun.light_energy * 0.55
	var light := clampf(maxf(amb.r, maxf(amb.g, amb.b)), 0.0, 1.1)
	sea_mat.set_shader_parameter("light_amount", light * 0.85)
	dome.position = cam
	sea.position = Vector3(cam.x, Road.SEA, cam.z)
	sea.visible = maxf(Road.region_weight(u - 60.0, 1), maxf(Road.region_weight(u + 150.0, 1), Road.region_weight(u + 290.0, 1))) > 0.0
	# 날씨
	var m := Road.region_mix(u + 12.0)
	var r := int(m.x) if m.z < 0.5 else int(m.y)
	var w := absf(m.z - 0.5) * 2.0
	var P: Dictionary = [
		{"col_a": Color("ffb6ca"), "col_b": Color("ffe3ea"), "size": 0.050, "vel": Vector3(1.3, -0.75, 0.9), "amount": 0.75, "swirl": 0.8, "tumble": 1.0},
		{"col_a": Color("ffffff"), "col_b": Color("f3f0dc"), "size": 0.026, "vel": Vector3(-1.6, 0.05, 0.6), "amount": 0.12, "swirl": 1.2, "tumble": 0.8},
		{"col_a": Color("ffd75e"), "col_b": Color("fff2c4"), "size": 0.034, "vel": Vector3(1.0, -0.12, 0.5), "amount": 0.30, "swirl": 1.0, "tumble": 0.9},
		{"col_a": Color("e8692f"), "col_b": Color("f6bb45"), "size": 0.075, "vel": Vector3(0.8, -1.0, 0.5), "amount": 0.55, "swirl": 1.0, "tumble": 1.1},
		{"col_a": Color("ffffff"), "col_b": Color("eef4ff"), "size": 0.030, "vel": Vector3(0.5, -1.25, 0.5), "amount": 1.0, "swirl": 0.6, "tumble": 0.0}][r]
	P = P.duplicate()
	P.amount *= w
	_wp(weather, P)
	_wp(weather, {"cam": cam, "t": fposmod(_t, 3200.0), "light_amount": clampf(light + 0.10, 0.25, 1.1), "tex": load("res://textures/dot.png") if r == 4 or r == 1 else load("res://textures/petal.png")})
	flies.visible = night > 0.3 and snow < 0.5
	if flies.visible: _wp(flies, {"cam": cam - Vector3(0, 1.8, 0), "t": fposmod(_t, 3200.0), "amount": 0.9 * night * (1.0 - snow) * (0.4 if coast > 0.5 else 1.0)})


func set_quality(q: int) -> void:
	sun.shadow_enabled = q > 0
	sun.directional_shadow_max_distance = [40.0, 60.0, 95.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	weather.multimesh.visible_instance_count = [160, 280, 420][q]
	env.glow_enabled = q > 0


func clock_text() -> String:
	var h := int(hour)
	return "%s %d:%02d" % [("새벽" if h < 6 else "아침" if h < 11 else "낮" if h < 17 else "저녁" if h < 20 else "밤"), 12 if h % 12 == 0 else h % 12, int((hour - h) * 6.0) * 10]
