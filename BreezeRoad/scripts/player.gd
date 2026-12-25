class_name Rider
extends Node3D
## 킥보드와 아이. 몸은 관절 계산(IK)으로 움직여서 발 구르기, 기울이기, 뛰기가 모두 이어진다.

signal kicked
signal hopped(whip: bool)
signal landed

const CRUISE := 6.0
const TOP := 12.5

var u := 60.0
var lane := 0.0
var speed := 3.0
var steer := 0.0          ## 입력 -1..1
var brake := false
var auto := false
var hop_y := 0.0
var hop_v := 0.0
var airborne := false
var boost := 0.0
var side_v := 0.0
var lean := 0.0
var turn := 0.0
var kick_t := -1.0
var kick_wait := 0.0
var whip := -1.0
var wheel_a := 0.0
var bell_t := 0.0
var happy := 0.0          ## 웃는 눈
var _t := 0.0
var _crouch := 0.0
var _look := 0.0
var _push_done := false
var _wind := 0.5
var _wave := 0.0

var tilt := Node3D.new()
var deck_piv := Node3D.new()
var steer_piv := Node3D.new()
var parts := {}
var wf: MeshInstance3D
var wr: MeshInstance3D
var mat_s: ShaderMaterial      ## 헬멧
var mat_k: ShaderMaterial      ## 킥보드
var skel: Skeleton3D
var bone := {}                 ## 뼈 이름 -> [번호, 기본자세 보정]
var _blink := 2.0
var mat_c: ShaderMaterial
var mat_scarf := ShaderMaterial.new()


func _ready() -> void:
	Models.setup()
	mat_s = Models.mats["hero"].duplicate()
	mat_k = Models.mats["solo"].duplicate()
	mat_c = Models.mats["hero"].duplicate()
	mat_scarf.shader = load("res://shaders/scarf.gdshader")
	add_child(tilt)
	deck_piv.position = Vector3(0, 0, -0.455)
	steer_piv.position = Vector3(0, 0, -0.455)
	tilt.add_child(deck_piv)
	tilt.add_child(steer_piv)
	var deck := Models.node("deck", mat_k)
	deck.position.z = 0.455
	deck_piv.add_child(deck)
	wr = Models.node("wheel", mat_k)
	wr.position = Vector3(0, 0.125, 0.48 + 0.455)
	deck_piv.add_child(wr)
	steer_piv.add_child(Models.node("steer", mat_k))
	wf = Models.node("wheel", mat_k)
	wf.position = Vector3(0, 0.125, -0.03)
	steer_piv.add_child(wf)
	for id: String in ["head", "cat_head", "pack", "scarf_neck", "handL", "handR"]: _part(id, id)
	_part("footL", "foot")
	_part("footR", "foot")
	for id: String in ["hair", "helmet"]: parts.head.add_child(Models.node(id, mat_s if id == "helmet" else mat_c))
	parts.cat_head.add_child(Models.node("cat_eye", mat_c))
	for id: String in ["pack_metal", "strap"]: parts.pack.add_child(Models.node(id, mat_c))
	var body := (load("res://models/body.glb") as PackedScene).instantiate()
	tilt.add_child(body)
	skel = body.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat_c
		mi.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 2.5, 2))
	_bind()
	var sc := Models.node("scarf", mat_scarf)
	sc.custom_aabb = AABB(Vector3(-1, -1, -0.5), Vector3(2, 2, 2))
	tilt.add_child(sc)
	parts["scarf"] = sc
	skin()
	Game.changed.connect(skin)


func _part(key: String, id: String) -> void:
	var n := Models.node(id, mat_c)
	tilt.add_child(n)
	parts[key] = n


## body.glb 를 만들 때의 기본 자세와 같은 관절 위치로 뼈를 묶는다
func _bind() -> void:
	var hp := Vector3(0, 0.845, 0.085)
	var rest := {"torso": Transform3D(Basis.IDENTITY, hp)}
	for s: float in [-1.0, 1.0]:
		var k := "L" if s < 0.0 else "R"
		var sh := hp + Vector3(s * 0.150, 0.355, 0)
		var el := sh + Vector3(s * 0.35, -0.75, -0.56).normalized() * 0.235
		var wr := el + Vector3(s * 0.05, -0.25, -0.97).normalized() * 0.215
		var hj := hp + Vector3(s * 0.074, -0.045, 0)
		var kn := hj + Vector3(s * 0.02, -1.0, -0.10).normalized() * 0.335
		var an := kn + Vector3(0, -1.0, 0.12).normalized() * 0.318
		var ap := Vector3(s * 0.75, -0.75, 0.55)
		var lp := Vector3(-0.12 if s < 0.0 else 0.30, 0.1, -1.0)
		rest["arm_up" + k] = _aim(sh, el, ap)
		rest["arm_lo" + k] = _aim(el, wr, ap)
		rest["leg_up" + k] = _aim(hj, kn, lp)
		rest["leg_lo" + k] = _aim(kn, an, lp)
	for id: String in rest:
		var i := skel.find_bone(id)
		bone[id] = [i, (rest[id] as Transform3D).affine_inverse() * skel.get_bone_global_rest(i)]


func _set_bone(id: String, t: Transform3D) -> void:
	skel.set_bone_pose(bone[id][0], (t * (bone[id][1] as Transform3D)).orthonormalized())


func skin() -> void:
	mat_s.set_shader_parameter("tint", Game.SCOOTER[Game.d.scooter].c)
	mat_k.set_shader_parameter("tint", Game.SCOOTER[Game.d.scooter].c)
	mat_c.set_shader_parameter("tint", Game.SCARF[Game.d.scarf].c)
	mat_scarf.set_shader_parameter("tint", Game.SCARF[Game.d.scarf].c)


func kick() -> void:
	if kick_t < 0.0 and not airborne:
		kick_t = 0.0
		_push_done = false


func hop() -> void:
	if airborne or kick_t > 0.0 and kick_t < 0.5: return
	kick_t = -1.0
	airborne = true
	hop_v = 3.9
	whip = 0.0 if speed > 4.5 else -1.0
	hopped.emit(whip >= 0.0)


func step(delta: float) -> void:
	_t += delta
	var s1 := Road.cx1(u)
	var slope := Road.cy1(u)
	# --- 속도 ---
	var v := speed
	v -= (0.10 + 0.0075 * v * v) * delta
	v -= slope * 3.4 * delta
	if boost > 0.0:
		boost -= delta
		v = lerpf(v, TOP + 1.0, 1.0 - exp(-delta * 1.8))
	if brake: v = move_toward(v, 0.0, 7.0 * delta)
	else: v = maxf(v, minf(speed + delta * 1.2, 3.0))
	speed = clampf(v, 0.0, TOP + 1.5)
	kick_wait -= delta
	if not brake and kick_wait <= 0.0 and speed < (CRUISE if auto else 4.3) and kick_t < 0.0 and not airborne:
		kick()
		kick_wait = 1.5
	# --- 발 구르기 ---
	if kick_t >= 0.0:
		kick_t += delta / 0.86
		if kick_t > 0.27 and kick_t < 0.55: speed = minf(speed + 8.4 * delta * clampf(1.25 - speed / TOP, 0.12, 1.0), TOP)
		if kick_t > 0.27 and not _push_done:
			_push_done = true
			kicked.emit()
		if kick_t >= 1.0: kick_t = -1.0
	# --- 좌우 ---
	var st := steer
	var want := st * (1.4 + speed * 0.34)
	if absf(lane) > 2.1 and signf(want) == signf(lane): want *= clampf((2.55 - absf(lane)) / 0.45, 0.0, 1.0)
	side_v = lerpf(side_v, want, 1.0 - exp(-delta * 5.0))
	lane = clampf(lane + side_v * delta, -2.6, 2.6)
	var slen := sqrt(1.0 + s1 * s1 + slope * slope)
	u += speed * delta / slen
	# --- 폴짝 ---
	if airborne:
		hop_v -= 10.6 * delta
		hop_y += hop_v * delta
		if whip >= 0.0: whip = minf(whip + delta / 0.60, 1.0)
		if hop_y <= 0.0:
			hop_y = 0.0
			airborne = false
			whip = -1.0
			_crouch = 1.0
			landed.emit()
	_crouch = move_toward(_crouch, 0.0, delta * 3.4)
	# --- 자세 ---
	var curv := Road.cx2(u) / pow(1.0 + s1 * s1, 1.5)
	var tgt := -(curv * speed * speed * 0.075 + side_v * 0.105)
	lean = lerpf(lean, clampf(tgt, -0.42, 0.42), 1.0 - exp(-delta * 6.0))
	turn = lerpf(turn, -atan2(side_v, maxf(speed, 2.5)) * 0.9, 1.0 - exp(-delta * 7.0))
	position = Road.to_world(u, lane, Road.cy(u) + hop_y)
	rotation = Vector3(atan(slope) + (hop_v * 0.045 if airborne else 0.0), Road.heading(u) + turn, 0.0)
	tilt.rotation.z = lean
	wheel_a = fposmod(wheel_a - speed * delta / 0.125, TAU)
	wf.rotation.x = wheel_a
	wr.rotation.x = wheel_a
	steer_piv.rotation.y = turn * 0.55 - curv * 2.2
	var w := smoothstep(0.0, 1.0, whip) if whip >= 0.0 else 0.0
	deck_piv.rotation.y = w * TAU
	_wind = lerpf(_wind, clampf(speed / 9.0, 0.05, 1.15), 1.0 - exp(-delta * 2.0))
	mat_scarf.set_shader_parameter("wind", _wind)
	mat_scarf.set_shader_parameter("side", -side_v * 0.25)
	mat_c.set_shader_parameter("wind", _wind)
	mat_c.set_shader_parameter("side", -side_v * 0.25)
	bell_t = maxf(0.0, bell_t - delta)
	happy = maxf(0.0, happy - delta)
	_blink -= delta
	if _blink < -0.13: _blink = randf_range(1.6, 4.6)
	mat_c.set_shader_parameter("blink", 1.0 if _blink < 0.0 or happy > 0.0 else 0.0)
	_pose(delta, w)


func _pose(delta: float, w: float) -> void:
	var k := kick_t
	var push := 0.0
	if k >= 0.0: push = smoothstep(0.05, 0.30, k) * (1.0 - smoothstep(0.62, 0.98, k))
	var air := clampf(hop_y / 0.35, 0.0, 1.0)
	var breathe := sin(_t * 1.9) * 0.006
	var bump := sin(u * 3.1) * 0.003 * speed / 6.0
	var hips := Vector3(-0.012 - push * 0.045, 0.845 + breathe + bump - push * 0.115 - _crouch * 0.12 + air * 0.05, 0.085 + push * 0.02)
	var lean_f := -0.10 - clampf(speed / TOP, 0.0, 1.0) * 0.13 - push * 0.17 - _crouch * 0.18 - (0.1 if airborne else 0.0)
	var tb := Basis.from_euler(Vector3(lean_f, turn * 0.25 + push * 0.10, -lean * 0.30 + push * 0.05))
	var body_t := Transform3D(tb, hips)
	_set_bone("torso", body_t)
	parts.pack.transform = body_t
	parts.scarf_neck.transform = body_t
	# 머리 : 가는 쪽을 보고, 가끔 두리번
	_look = lerpf(_look, turn * 0.9 + sin(_t * 0.31) * sin(_t * 0.83) * 0.30, 1.0 - exp(-delta * 3.0))
	var neck := hips + tb * Vector3(0, 0.455, 0.0)
	parts.head.transform = Transform3D(Basis.from_euler(Vector3(-0.02 + sin(_t * 1.9) * 0.012 - lean_f * 0.35, _look, -lean * 0.55)), neck)
	parts.scarf.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.62 + turn * -0.3, 0.12)), hips + tb * Vector3(0.078, 0.408, 0.080))
	# 배낭 속 고양이
	var cat: Node3D = parts.cat_head
	cat.transform = Transform3D(tb * Basis.from_euler(Vector3(0.06 + sin(_t * 1.2) * 0.05, PI + sin(_t * 0.47) * 0.70 + sin(_t * 1.1) * 0.12, sin(_t * 0.8) * 0.12)), hips + tb * Vector3(0, 0.318 + sin(_t * 2.3) * 0.006 + air * 0.03, 0.192))
	# 팔
	var sb := Transform3D(Basis(Vector3.UP, steer_piv.rotation.y), steer_piv.position)
	for s: float in [-1.0, 1.0]:
		var key := "L" if s < 0.0 else "R"
		var sh := hips + tb * Vector3(s * 0.150, 0.355, 0.0)
		var grip := sb * Vector3(s * 0.235, 1.025, 0.118)
		if s < 0.0 and bell_t > 0.0: grip += Vector3(0.05, 0.04 * absf(sin(bell_t * 20.0)), 0)
		# 손은 손잡이에 딱 붙고, 손목은 그 뒤쪽
		var hb := sb.basis * Basis.from_euler(Vector3(-0.30, s * 0.12, 0.0))
		parts["hand" + key].transform = Transform3D(hb, sb * Vector3(s * 0.222, 0.998, 0.071) + (grip - sb * Vector3(s * 0.235, 1.025, 0.118)))
		grip = parts["hand" + key].transform * Vector3(0, 0.022, 0.086)
		_ik("arm_up" + key, "arm_lo" + key, sh, grip, 0.235, 0.215, Vector3(s * 0.75, -0.75, 0.55))
	# 다리
	var lift := air * 0.13 * (1.0 if w > 0.0 else 0.35)
	var fl := Vector3(-0.022, 0.236 + lift, -0.135)
	var fr := Vector3(0.026, 0.236 + lift, 0.135)
	var toe_r := 0.0
	if k >= 0.0:
		var A := fr
		var B := Vector3(0.185, 0.095, -0.17)
		var C := Vector3(0.185, 0.120, 0.40)
		var D := Vector3(0.150, 0.30, 0.56)
		if k < 0.27:
			var t := smoothstep(0.0, 0.27, k)
			fr = A.lerp(B, t) + Vector3(0.05, 0.10, 0) * sin(t * PI)
			toe_r = 0.25 * sin(t * PI)
		elif k < 0.55:
			var t := (k - 0.27) / 0.28
			fr = B.lerp(C, t)
			toe_r = -0.65 * t * t
		elif k < 0.70:
			var t := (k - 0.55) / 0.15
			fr = C.lerp(D, smoothstep(0.0, 1.0, t))
			toe_r = lerpf(-0.65, -0.9, t)
		else:
			var t := smoothstep(0.0, 1.0, (k - 0.70) / 0.30)
			fr = D.lerp(A, t) + Vector3(0.05, 0.07, 0) * sin(t * PI)
			toe_r = lerpf(-0.9, 0.0, t)
		fr.y -= 0.0
	fl = _ik("leg_upL", "leg_loL", hips + tb * Vector3(-0.074, -0.045, 0.0), fl, 0.335, 0.318, Vector3(-0.12, 0.1, -1.0))
	fr = _ik("leg_upR", "leg_loR", hips + tb * Vector3(0.074, -0.045, 0.0), fr, 0.335, 0.318, Vector3(0.30, 0.1, -1.0))
	parts.footL.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.12, 0.0)), fl)
	parts.footR.transform = Transform3D(Basis.from_euler(Vector3(toe_r, -0.42 if k < 0.0 else -0.10, 0.0)), fr)


static func _aim(p: Vector3, q: Vector3, pole: Vector3) -> Transform3D:
	var y := (p - q).normalized()
	var z := -(pole - y * pole.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p)


func _ik(up: String, lo: String, a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var dv := b - a
	var L := clampf(dv.length(), 0.06, l1 + l2 - 0.002)
	var n := dv.normalized()
	var ca := clampf((l1 * l1 + L * L - l2 * l2) / (2.0 * l1 * L), -1.0, 1.0)
	var pp := (pole - n * pole.dot(n)).normalized()
	var k := a + n * l1 * ca + pp * l1 * sqrt(1.0 - ca * ca)
	_set_bone(up, _aim(a, k, pole))
	_set_bone(lo, _aim(k, a + n * L, pole))
	return a + n * L
