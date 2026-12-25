extends Node3D
## 바람길 : 전체 흐름(제목 → 주행 → 메뉴·사진)과 카메라

enum S { TITLE, RIDE, PAUSE, PHOTO }

const START_U := 66.0
const REBASE := 2048.0

var state := S.TITLE
var world := World3DStream.new()
var sky := Sky3D.new()
var rider := Rider.new()
var sfx := Sfx.new()
var ui := GameUI.new()
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var burst := CPUParticles3D.new()
var start_u := START_U
var dist_mark := START_U
var region := -1
var fov := 58.0
var orbit := Vector2(2.6, 0.16)
var orbit_r := 3.6
var cine_t := 0.0
var cine_i := 0
var _touch := {}
var _steer_id := -1
var _steer_x := 0.0
var _touch_steer := 0.0
var _touch_t := 0.0
var _touch_moved := false
var _pinch := 0.0
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _snap := true
var _shot_busy := false


func _ready() -> void:
	randomize()
	if not Road.has_meta("fixed"): Road.reseed(randi())
	add_child(sky)
	add_child(world)
	add_child(rider)
	add_child(sfx)
	add_child(ui)
	cam.near = 0.08
	cam.far = 1000.0
	add_child(cam)
	cam.make_current()
	# 앞을 비추는 전조등
	lamp.position = Vector3(0, 0.92, -0.55)
	lamp.rotation_degrees.x = -11.0
	lamp.spot_range = 17.0
	lamp.spot_angle = 34.0
	lamp.light_color = Color("ffe6b0")
	lamp.shadow_enabled = false
	rider.add_child(lamp)
	_make_burst()
	rider.u = START_U
	apply_settings()
	world.fill_now(rider.u)
	rider.kicked.connect(func() -> void: sfx.play("kick", 0.42, randf_range(0.92, 1.08)))
	rider.hopped.connect(_on_hop)
	rider.landed.connect(func() -> void: sfx.play("land", 0.55, randf_range(0.95, 1.05)))
	world.note_got.connect(_on_note)
	world.ring_got.connect(_on_ring)
	world.cat_hello.connect(_on_cat)
	world.birds_fly.connect(_on_birds)
	ui.start.connect(start_ride)
	ui.act.connect(_on_act)
	ui.from_title = true
	Game.toast.connect(func(_t: String, _i: String) -> void: sfx.play("wish", 0.6))
	get_tree().auto_accept_quit = true
	get_tree().quit_on_go_back = false


func _make_burst() -> void:
	burst.emitting = false
	burst.one_shot = true
	burst.amount = 14
	burst.lifetime = 0.7
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 0.8
	burst.initial_velocity_max = 2.4
	burst.gravity = Vector3(0, -1.6, 0)
	burst.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.13
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = load("res://textures/dot.png")
	m.albedo_color = Color("ffe9a0")
	m.vertex_color_use_as_albedo = true
	q.material = m
	burst.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	burst.color_ramp = g
	burst.position = Vector3(0, 0.9, -0.6)
	rider.add_child(burst)


func apply_settings() -> void:
	var q: int = Game.d.quality
	world.ahead = [4, 5, 6][q]
	world.density = [0.45, 0.75, 1.0][q]
	sky.set_quality(q)
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	get_viewport().scaling_3d_scale = [0.72, 0.9, 1.0][q]
	sfx.volumes()
	sky.fixed = Game.d.time > 0
	if Game.d.time > 0: sky.hour = [0.0, 13.0, 18.1, 22.5][Game.d.time]
	rider.auto = Game.d.auto


func start_ride() -> void:
	sfx.play("bell", 0.5)
	state = S.RIDE
	ui.from_title = false
	ui.title.visible = false
	ui.hud.visible = true
	ui.close_panel()
	start_u = rider.u
	dist_mark = rider.u
	region = -1
	if not Game.d.tutorial:
		Game.d.tutorial = true
		Game.mark()
		await get_tree().create_timer(6.5, false).timeout
		if ui._touch_mode:
			ui.say_hint("화면을 좌우로 끌면 방향이 바뀌어요")
			await get_tree().create_timer(7.0, false).timeout
			ui.say_hint("고양이를 만나면 벨을 울려 보세요")
		else:
			ui.say_hint("A · D 방향     Space 발 구르기     W 폴짝")
			await get_tree().create_timer(7.0, false).timeout
			ui.say_hint("고양이를 만나면 E 로 벨을 울려 보세요")


func _on_act(id: String) -> void:
	match id:
		"click": sfx.play("ui", 0.35)
		"kick": if state == S.RIDE: rider.kick()
		"hop": if state == S.RIDE: rider.hop()
		"bell": if state == S.RIDE: ring_bell()
		"menu": if state == S.RIDE: pause()
		"eye": if state == S.RIDE: next_cam()
		"camera": if state == S.RIDE: photo(true)
		"filter": ui.next_filter()
		"shot": take_photo()
		"back": photo(false)
		"resume": resume()
		"volume":
			sfx.volumes()
			Game._dirty = true
		"apply": apply_settings()
		"home": go_home()
		"quit":
			Game.save()
			get_tree().quit()


func ring_bell() -> void:
	sfx.play("bell", 0.55)
	rider.bell_t = 0.5
	world.ring_bell(rider.u)


func next_cam() -> void:
	Game.d.cam = (int(Game.d.cam) + 1) % 4
	cine_t = 0.0
	ui.toast(["뒤에서 보기", "가까이 보기", "옆에서 보기", "영화처럼 보기"][Game.d.cam])
	Game.mark()


func pause() -> void:
	state = S.PAUSE
	_release_touch()
	Game.save()
	ui.show_panel("pause")


func resume() -> void:
	state = S.RIDE
	ui.close_panel()


func go_home() -> void:
	state = S.TITLE
	ui.hud.visible = false
	ui.from_title = true
	ui.close_panel()
	Game.save()


func photo(on: bool) -> void:
	state = S.PHOTO if on else S.RIDE
	_release_touch()
	ui.hud.visible = not on
	ui.photo.visible = on
	ui.banner.visible = not on
	if on:
		orbit = Vector2(2.55, 0.14)
		orbit_r = 3.6
		ui.set_filter(ui.filter_mode)
	else: ui.set_filter(0)


func take_photo() -> void:
	if _shot_busy: return
	_shot_busy = true
	var was_toast := ui.toast_l.visible
	ui.photo.visible = false
	ui.toast_l.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	ui.photo.visible = true
	ui.toast_l.visible = was_toast
	ui.flash()
	sfx.play("shutter", 0.7)
	var dir := "user://photos"
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		var pic := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if pic != "": dir = pic.path_join("BreezeRoad")
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var err := OK
	if OS.has_feature("web"): JavaScriptBridge.download_buffer(img.save_png_to_buffer(), "breeze_%s.png" % stamp, "image/png")
	else: err = img.save_png(dir.path_join("breeze_%s.png" % stamp))
	Game.d.photos += 1
	Game.progress("photo")
	ui.toast("사진을 저장했어요" + ("" if OS.has_feature("mobile") or OS.has_feature("web") else " (사진 폴더 / BreezeRoad)") if err == OK else "사진을 저장하지 못했어요")
	_shot_busy = false


# ---------------------------------------------------------------- 만남
func _spark() -> void:
	burst.restart()
	burst.emitting = true


func _on_note(pos: Vector3, idx: int, perfect: bool) -> void:
	sfx.note(idx)
	_spark()
	Game.d.notes += 1
	Game.d.notes_total += 1
	Game.progress("note")
	if perfect:
		Game.d.notes += 5
		Game.d.melody += 1
		Game.progress("melody")
		if state == S.RIDE: ui.pop(_scr(pos), "멜로디 완성!  +5", Color("ffe48a"), 44)


func _on_ring(_pos: Vector3) -> void:
	rider.boost = 2.6
	rider.happy = 1.2
	sfx.play("ring", 0.6)
	_spark()
	Game.d.rings += 1
	Game.progress("ring")


func _on_cat(pos: Vector3, _first: bool) -> void:
	rider.happy = 1.6
	sfx.play("meow", 0.45, randf_range(0.9, 1.25))
	Game.d.cats += 1
	Game.d.notes += 3
	Game.progress("cat")
	if not cam.is_position_behind(pos):
		var p := _scr(pos + Vector3.UP * 0.7)
		ui.hearts(p)
		ui.pop(p, ["야옹!", "냐아~", "먀?", "그르릉"].pick_random(), Color.WHITE, 40)


func _on_birds(_p: Vector3) -> void:
	sfx.play("flutter", 0.5)
	Game.progress("bird")


func _on_hop(w: bool) -> void:
	sfx.play("hop", 0.45)
	if w: Game.progress("hop")


func _scr(p: Vector3) -> Vector2:
	return cam.unproject_position(p)


# ---------------------------------------------------------------- 입력
func _release_touch() -> void:
	_touch.clear()
	_steer_id = -1
	_touch_steer = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k == KEY_F11: get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		match state:
			S.RIDE:
				match k:
					KEY_SPACE: rider.kick()
					KEY_W, KEY_UP: rider.hop()
					KEY_E: ring_bell()
					KEY_C: next_cam()
					KEY_P: photo(true)
					KEY_ESCAPE: pause()
			S.PAUSE: if k == KEY_ESCAPE: resume()
			S.PHOTO:
				match k:
					KEY_ESCAPE, KEY_P: photo(false)
					KEY_SPACE, KEY_ENTER: take_photo()
					KEY_F: ui.next_filter()
			S.TITLE: if k == KEY_ESCAPE and ui.open_panel != "": ui.close_panel()
	if state == S.RIDE:
		if e is InputEventScreenTouch:
			if e.pressed and _steer_id < 0:
				_steer_id = e.index
				_steer_x = e.position.x
				_touch_t = 0.0
				_touch_moved = false
			elif not e.pressed and e.index == _steer_id:
				if _touch_t < 0.22 and not _touch_moved: rider.kick()
				_release_touch()
		elif e is InputEventScreenDrag and e.index == _steer_id:
			var dx: float = e.position.x - _steer_x
			if absf(dx) > 14.0: _touch_moved = true
			_touch_steer = clampf(dx / 95.0, -1.0, 1.0)
			if absf(dx) > 95.0: _steer_x = e.position.x - signf(dx) * 95.0
	elif state == S.PHOTO:
		if e is InputEventScreenTouch:
			if e.pressed: _touch[e.index] = e.position
			else: _touch.erase(e.index)
			_pinch = 0.0
		elif e is InputEventScreenDrag:
			_touch[e.index] = e.position
			if _touch.size() >= 2:
				var v: Array = _touch.values()
				var dd: float = (v[0] as Vector2).distance_to(v[1])
				if _pinch > 0.0: orbit_r = clampf(orbit_r * _pinch / maxf(dd, 1.0), 1.4, 12.0)
				_pinch = dd
			else: _orbit(e.relative)
		elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _orbit(e.relative)
		elif e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_WHEEL_UP: orbit_r = maxf(1.4, orbit_r * 0.92)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: orbit_r = minf(12.0, orbit_r * 1.08)


func _orbit(r: Vector2) -> void:
	orbit.x -= r.x * 0.006
	orbit.y = clampf(orbit.y + r.y * 0.004, -0.10, 1.25)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		match state:
			S.RIDE: pause()
			S.PAUSE: resume()
			S.PHOTO: photo(false)
			S.TITLE:
				if ui.open_panel != "": ui.close_panel()
				else: get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and state == S.RIDE: pause()


# ---------------------------------------------------------------- 매 프레임
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_touch_t += delta
	var moving := state == S.RIDE or state == S.TITLE
	if moving:
		var steer := 0.0
		if state == S.RIDE and not Game.d.auto:
			steer = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
			if steer == 0.0: steer = _touch_steer
			rider.brake = Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
			rider.auto = false
		else:
			rider.auto = true
			rider.brake = false
			steer = clampf((world.next_target(rider.u) - rider.lane) * 1.3, -1.0, 1.0)
			if state == S.RIDE and world.hop_ahead(rider.u): rider.hop()
		rider.steer = steer
		rider.step(delta)
		if state == S.RIDE:
			world.interact(delta, rider.u, rider.lane, rider.hop_y, 0.85)
			_progress()
		else: world.interact(delta, -9999.0, 0.0, 0.0, 0.0)
	world.stream(rider.u)
	if -rider.position.z > REBASE: _rebase()
	_camera(delta)
	sky.step(delta if state != S.PHOTO else delta * 0.15, cam.global_position, rider.u, rider.speed)
	lamp.light_energy = sky.night * 3.2
	lamp.visible = sky.night > 0.05
	sfx.mix(delta, sky.night, rider.speed if moving else 0.0, rider.airborne, rider.u)


func _progress() -> void:
	var dd := rider.u - dist_mark
	if dd >= 10.0:
		dist_mark = rider.u
		Game.d.dist += dd
		Game.d.best = maxf(Game.d.best, rider.u - start_u)
		for w: Dictionary in Game.d.wishes:
			if w.id == "dist":
				Game.progress("dist", dd)
				break
		Game._dirty = true
	var r := Road.region_at(rider.u + 10.0)
	if r != region:
		region = r
		ui.region_banner(r)
		if not (Game.d.seen as Array).has(r):
			Game.d.seen.append(r)
			Game.mark()
	var m := rider.u - start_u
	ui.info(Road.REGIONS[r].name, "%s   ·   %s" % [sky.clock_text(), "%.2f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % int(m)])


## 멀리 가면 좌표가 커져서 화면이 떨리므로, 세상을 통째로 원점 근처로 옮긴다
func _rebase() -> void:
	var before := rider.position
	Road.origin_u += REBASE
	Road.origin_x += roundf(rider.position.x / 512.0) * 512.0
	world.rebase()
	rider.position = Road.to_world(rider.u, rider.lane, Road.cy(rider.u) + rider.hop_y)
	var sh := rider.position - before
	_cam_pos += sh
	_cam_look += sh


func _camera(delta: float) -> void:
	var p := Road.to_world(rider.u, rider.lane, Road.cy(rider.u) + rider.hop_y * 0.45)
	var yaw := Road.heading(rider.u) + rider.turn * 0.25
	var ahead := Road.heading(rider.u + 14.0)
	yaw = lerp_angle(yaw, ahead, 0.40)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var pos: Vector3
	var look: Vector3
	var tf := 58.0 + clampf(rider.speed - 5.0, 0.0, 8.0) * 1.5
	var k := 7.0
	if state == S.PHOTO:
		var a := rider.rotation.y + orbit.x
		look = p + Vector3.UP * 0.95
		pos = look + Vector3(sin(a) * cos(orbit.y), sin(orbit.y), cos(a) * cos(orbit.y)) * orbit_r
		tf = 46.0
		k = 14.0
	elif ui.open_panel == "dress":
		look = p + Vector3.UP * 0.85 + _side(rider.rotation.y + 2.45) * 0.85
		pos = p + Vector3.UP * 1.15 + Vector3(sin(rider.rotation.y + 2.45), 0, cos(rider.rotation.y + 2.45)) * 3.3
		tf = 46.0
		k = 6.0
	elif state == S.TITLE:
		var a := yaw + 2.50 + sin(sky._t * 0.10) * 0.22
		look = p + Vector3.UP * 1.15 - _side(a) * 1.25
		pos = p + Vector3(sin(a), 0, cos(a)) * 4.6 + Vector3.UP * (1.05 + sin(sky._t * 0.13) * 0.2)
		tf = 50.0
		k = 5.0
	else:
		var mode: int = Game.d.cam
		if mode == 3:
			cine_t += delta
			if cine_t > 10.0:
				cine_t = 0.0
				cine_i += 1
				_snap = true
			var c := cine_t * 0.1
			match cine_i % 5:
				0:
					pos = p - fwd * 6.6 + Vector3.UP * (3.4 - c) + right * lerpf(-1.5, 1.5, c)
					look = p + fwd * 6.0 + Vector3.UP
				1:
					pos = p + fwd * 4.4 + right * lerpf(-1.7, -0.7, c) + Vector3.UP * 1.0
					look = p + Vector3.UP * 1.0
				2:
					pos = p - right * 4.4 + fwd * lerpf(-1.4, 1.6, c) + Vector3.UP * 1.2
					look = p + Vector3.UP * 1.0 + fwd * 0.5
				3:
					pos = p - fwd * 2.3 + right * 0.8 + Vector3.UP * 0.42
					look = p + fwd * 3.0 + Vector3.UP * 1.0
				4:
					pos = p - fwd * 12.0 - right * 2.0 + Vector3.UP * lerpf(5.0, 8.0, c)
					look = p + fwd * 14.0
			tf = 50.0
		elif mode == 2:
			pos = p - right * 4.3 - fwd * 0.6 + Vector3.UP * 1.35
			look = p + Vector3.UP * 0.95 + fwd * 1.0
			tf = 54.0
		elif mode == 1:
			pos = p - fwd * 2.75 + Vector3.UP * 1.45 + right * 0.50
			look = p + fwd * 5.0 + Vector3.UP * 1.05
		else:
			pos = p - fwd * 4.5 + Vector3.UP * 2.10
			look = p + fwd * 5.0 + Vector3.UP * 1.05
	# 땅속으로 들어가지 않게
	var cu := Road.origin_u - pos.z
	var cd := (pos.x + Road.origin_x - Road.cx(cu)) / Road.sec(cu)
	pos.y = maxf(pos.y, Road.ground(cu, cd) + 0.35)
	if _snap or _cam_pos.distance_to(pos) > 40.0:
		_cam_pos = pos
		_cam_look = look
		_snap = false
	# 앞으로 가는 성분은 바로 따라가고, 나머지만 부드럽게
	var f := 1.0 - exp(-delta * k)
	var travel := fwd * rider.speed * delta if (state == S.RIDE or state == S.TITLE) else Vector3.ZERO
	_cam_pos = (_cam_pos + travel).lerp(pos, f)
	_cam_look = (_cam_look + travel).lerp(look, f)
	fov = lerpf(fov, tf, 1.0 - exp(-delta * 2.5))
	cam.fov = fov
	cam.look_at_from_position(_cam_pos, _cam_look, Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, rider.lean * 0.10 if state == S.RIDE and Game.d.cam < 2 else 0.0)


func _side(a: float) -> Vector3:
	return Vector3(cos(a), 0, -sin(a))
