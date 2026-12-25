class_name World3DStream
extends Node3D
## 길 토막을 앞에서 만들고 뒤에서 지운다. 음표, 고양이, 새, 풍차 같은 살아 있는 것도 관리한다.

signal note_got(pos: Vector3, idx: int, perfect: bool)
signal ring_got(pos: Vector3)
signal cat_hello(pos: Vector3, first: bool)
signal birds_fly(pos: Vector3)

const NO_SHADOW := ["grass", "reed", "flower", "xlights", "fence", "rail", "dock", "pool"]
const NEAR_ONLY := {"grass": 70.0, "flower": 80.0, "reed": 110.0, "mailbox": 120.0, "fence": 170.0, "wall": 170.0, "rail": 190.0, "vending": 170.0, "bench": 140.0, "sunflower": 190.0, "xlights": 190.0, "snowman": 150.0, "pool": 150.0}
const LEAF_MAT := {"pine": "pine", "grass": "grass", "reed": "tall", "flower": "flower", "sunflower": "tall"}
const FLORA := ["grass", "reed", "sunflower", "flower"]

var chunks := {}
var pending := {}
var ready_data: Array[ChunkData] = []
var mutex := Mutex.new()
var ahead := 6
var behind := 1
var density := 1.0
var terrain_mat := ShaderMaterial.new()
var road_mat := ShaderMaterial.new()
var wire_mat := StandardMaterial3D.new()
var table := ChunkData.make_table()
var threaded := not (OS.has_feature("web") or OS.get_cmdline_user_args().has("--nothreads"))
var steps: Array[Callable] = []     ## 여러 프레임에 나눠 할 일 (끊김 방지)
var _combo_chunk := -1
var _combo := 0
var _t := 0.0


func _ready() -> void:
	Models.setup()
	var noise: Texture2D = load("res://textures/noise.png")
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("noise_tex", noise)
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("petal_tex", load("res://textures/petal.png"))
	wire_mat.albedo_color = Color("3a3a48")
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	RenderingServer.global_shader_parameter_set("g_sea", Road.SEA)


func clear() -> void:
	for id: int in pending.values():
		if id >= 0: WorkerThreadPool.wait_for_task_completion(id)
	pending.clear()
	ready_data.clear()
	steps.clear()
	for c: Node3D in chunks.values(): c.queue_free()
	chunks.clear()


func fill_now(u: float) -> void:
	var k := int(floorf(u / Road.CHUNK))
	for i in range(k - behind, k + ahead + 1):
		if not chunks.has(i):
			var cd := ChunkData.new()
			cd.T = table
			cd.build(i, density)
			_commit(cd)
	_work(1000000)


func _work(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not steps.is_empty():
		var c: Callable = steps.pop_front()
		var ts := Time.get_ticks_usec()
		if is_instance_valid(c.get_bound_arguments()[0]): c.call()
		if Time.get_ticks_usec() - t0 > budget_us: break


## 웹처럼 스레드가 없는 곳 : 한 토막을 여러 프레임에 나눠 만든다
func _stage(cd: ChunkData, i: int, s: int) -> void:
	if s < ChunkData.STAGES: cd.stage(i, density, s)
	else:
		pending.erase(i)
		_commit(cd)


func _job(cd: ChunkData, i: int) -> void:
	cd.build(i, density)
	mutex.lock()
	ready_data.append(cd)
	mutex.unlock()


func stream(u: float) -> void:
	var k := int(floorf(u / Road.CHUNK))
	for i in range(k - behind, k + ahead + 1):
		if not chunks.has(i) and not pending.has(i):
			if not threaded and not steps.is_empty(): break
			var cd := ChunkData.new()
			cd.T = table
			if threaded: pending[i] = WorkerThreadPool.add_task(_job.bind(cd, i), false, "chunk")
			else:
				pending[i] = -1
				for s in ChunkData.STAGES + 1: steps.append(_stage.bind(cd, i, s))
			break
	mutex.lock()
	var got: ChunkData = ready_data.pop_front() if not ready_data.is_empty() else null
	mutex.unlock()
	if got:
		WorkerThreadPool.wait_for_task_completion(pending[got.index])
		pending.erase(got.index)
		_commit(got)
	else: _work(1200)
	for i: int in chunks.keys():
		if i < k - behind or i > k + ahead + 1:
			chunks[i].queue_free()
			chunks.erase(i)


func _exit_tree() -> void:
	for id: int in pending.values():
		if id >= 0: WorkerThreadPool.wait_for_task_completion(id)
	pending.clear()


func place(n: Node3D) -> void:
	n.position = Vector3(float(n.get_meta("bx")) - Road.origin_x, 0.0, -(float(n.get_meta("u0")) - Road.origin_u))


func rebase() -> void:
	for n: Node3D in chunks.values(): place(n)


func _commit(cd: ChunkData) -> void:
	var root := Node3D.new()
	root.set_meta("bx", cd.base_x)
	root.set_meta("u0", cd.u0)
	place(root)
	add_child(root)
	chunks[cd.index] = root
	for k in ["notes", "rings", "cats", "birds"]: root.set_meta(k, [])
	var tm := ArrayMesh.new()
	tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cd.terrain)
	_mi(root, tm, terrain_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rm := ArrayMesh.new()
	rm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cd.road)
	var rn := _mi(root, rm, road_mat)
	rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rn.sorting_offset = -50.0
	for id: String in cd.inst: steps.append(_add_mm.bind(root, cd, id))
	steps.append(_add_life.bind(root, cd))


func _add_mm(root: Node3D, cd: ChunkData, id: String) -> void:
	var buf: PackedFloat32Array = (cd.inst[id] as ChunkData.Buf).a
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Models.mesh(id, "prop", LEAF_MAT.get(id, "tree"))
	mm.instance_count = buf.size() / 20
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if NO_SHADOW.has(id): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if NEAR_ONLY.has(id):
		mi.visibility_range_end = NEAR_ONLY[id]
		mi.visibility_range_end_margin = 8.0
	if id == "pool": mi.sorting_offset = 60.0
	root.add_child(mi)


func _add_life(root: Node3D, cd: ChunkData) -> void:
	if cd.wires.size() > 0:
		var wa := []
		wa.resize(Mesh.ARRAY_MAX)
		wa[Mesh.ARRAY_VERTEX] = cd.wires
		var wm := ArrayMesh.new()
		wm.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, wa)
		_mi(root, wm, wire_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for t in cd.mills:
		var b := Models.node("blades")
		b.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, 7.75, 2.45))
		b.set_meta("spin", 0.5 + randf() * 0.25)
		b.add_to_group("mill")
		root.add_child(b)
	for t in cd.boats: _float(root, "boat", t)
	for t in cd.balloons: _float(root, "balloon", t)
	# 음표
	var list: Array = []
	for j in cd.notes.size():
		var p := cd.notes[j]
		var n := Models.node("note", Models.mats["glow"])
		n.position = cd.pt(p.x, p.y, Road.cy(p.x) + p.z)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
		list.append({"n": n, "u": p.x, "d": p.y, "h": p.z})
	root.set_meta("notes", list)
	var rl: Array = []
	for p in cd.rings:
		var n := Models.node("ring", Models.mats["ring"])
		n.transform = Transform3D(Basis(Vector3.UP, Road.heading(p.x)), cd.pt(p.x, p.y, Road.cy(p.x) + p.z))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
		rl.append({"n": n, "u": p.x, "d": p.y})
	root.set_meta("rings", rl)
	var cl: Array = []
	for c in cd.cats:
		var m: ShaderMaterial = Models.mats["solo"].duplicate()
		m.set_shader_parameter("tint", c.c)
		var n := Models.node("cat_sit" if c.sit else "cat_loaf", m)
		n.position = cd.pt(c.u, c.d, Road.ground(c.u, c.d))
		n.scale = Vector3.ONE * 1.15
		n.rotation.y = randf() * TAU
		root.add_child(n)
		cl.append({"n": n, "u": c.u, "d": c.d, "hi": false, "t": 0.0, "y": n.position.y})
	root.set_meta("cats", cl)
	var bl: Array = []
	for b in cd.birds:
		for j in 6:
			var n := Models.node("bird")
			var bu := b.x + randf_range(-1.6, 1.6)
			var bd := clampf(b.y + randf_range(-1.2, 1.2), -2.6, 2.6)
			n.position = cd.pt(bu, bd, Road.cy(bu) + 0.10)
			n.rotation.y = randf() * TAU
			var ws: Array[Node3D] = []
			for s: float in [1.0, -1.0]:
				var w := Models.node("wing")
				w.position = Vector3(0.06 * s, 0.04, 0.0)
				w.scale = Vector3(s, 1, 1) * 0.9
				w.visible = false
				n.add_child(w)
				ws.append(w)
			root.add_child(n)
			bl.append({"n": n, "w": ws, "u": b.x, "fly": -1.0, "v": Vector3(randf_range(-2.2, 2.2), randf_range(2.6, 4.2), randf_range(-7.0, -4.5)), "p": randf() * 6.0})
	root.set_meta("birds", bl)


func _float(root: Node3D, id: String, t: Transform3D) -> void:
	var n := Models.node(id, Models.mats["float"])
	n.transform = t
	n.custom_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 18, 12))
	root.add_child(n)


func _mi(root: Node3D, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	root.add_child(mi)
	return mi


## 플레이어 위치로 줍기·만남 판정
func interact(delta: float, u: float, d: float, h: float, magnet: float) -> void:
	_t += delta
	for m: Node3D in get_tree().get_nodes_in_group("mill"): m.rotate_object_local(Vector3.BACK, delta * float(m.get_meta("spin")))
	var k := int(floorf(u / Road.CHUNK))
	for i in range(k - 1, k + 2):
		if not chunks.has(i): continue
		var root: Node3D = chunks[i]
		var notes: Array = root.get_meta("notes")
		for x: Dictionary in notes.duplicate():
			if absf(x.u - u) < 0.95 and absf(x.d - d) < magnet and absf(x.h - (h + 0.8)) < 0.85:
				if _combo_chunk != i:
					_combo_chunk = i
					_combo = 0
				note_got.emit((x.n as Node3D).global_position, _combo, _combo == 7)
				_combo += 1
				(x.n as Node3D).queue_free()
				notes.erase(x)
		var rings: Array = root.get_meta("rings")
		for x: Dictionary in rings.duplicate():
			if absf(x.u - u) < 0.9 and absf(x.d - d) < 1.45:
				ring_got.emit((x.n as Node3D).global_position)
				var n: Node3D = x.n
				var tw := n.create_tween().set_parallel()
				tw.tween_property(n, "scale", Vector3.ONE * 2.2, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
				tw.tween_property(n, "transparency", 1.0, 0.5)
				tw.chain().tween_callback(n.queue_free)
				rings.erase(x)
		for x: Dictionary in root.get_meta("cats"):
			var n: Node3D = x.n
			if absf(x.u - u) < 11.0:
				var to := Vector3(Road.cx(u) + d * Road.sec(u) - Road.origin_x, 0, -(u - Road.origin_u)) - n.global_position
				n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-delta * 4.0))
			if x.t > 0.0:
				x.t = maxf(0.0, x.t - delta)
				n.position.y = x.y + absf(sin(x.t * 9.0)) * 0.20 * minf(x.t, 1.0)
		for x: Dictionary in root.get_meta("birds"):
			var n: Node3D = x.n
			if x.fly < 0.0:
				if x.u - u < 6.5 and x.u > u - 1.0:
					x.fly = randf() * -0.0
					for w: Node3D in x.w: w.visible = true
					if not root.has_meta("bf%d" % int(x.u)):
						root.set_meta("bf%d" % int(x.u), true)
						birds_fly.emit(n.global_position)
				else:
					n.rotation.x = 0.55 * maxf(0.0, sin(_t * 3.0 + x.p) - 0.5)
			elif x.fly < 6.0:
				x.fly += delta
				var v: Vector3 = x.v * Vector3(1, clampf(1.2 - x.fly * 0.12, 0.35, 1.2), 1)
				n.position += v * delta * minf(x.fly * 3.0 + 0.3, 1.0)
				n.rotation = Vector3(0.15, lerp_angle(n.rotation.y, atan2(-v.x, -v.z), delta * 5.0), 0)
				var fl := sin(x.fly * 21.0 + x.p) * 0.85
				(x.w[0] as Node3D).rotation.z = fl
				(x.w[1] as Node3D).rotation.z = -fl
			else: n.visible = false


## 벨을 울리면 가까운 고양이가 폴짝
func ring_bell(u: float) -> int:
	var c := 0
	for root: Node3D in chunks.values():
		for x: Dictionary in root.get_meta("cats"):
			if x.u - u > -5.0 and x.u - u < 17.0:
				x.t = 1.4
				if not x.hi:
					x.hi = true
					c += 1
					cat_hello.emit((x.n as Node3D).global_position, true)
	return c


func next_target(u: float) -> float:
	## 자동 주행이 따라갈 다음 음표의 옆 위치
	var k := int(floorf(u / Road.CHUNK))
	for i in [k, k + 1]:
		if chunks.has(i):
			for x: Dictionary in chunks[i].get_meta("notes"):
				if x.u > u + 0.6 and x.u < u + 26.0: return x.d
			for x: Dictionary in chunks[i].get_meta("rings"):
				if x.u > u and x.u < u + 14.0: return x.d
	return 0.35 * sin(u * 0.05)


func hop_ahead(u: float) -> bool:
	var k := int(floorf(u / Road.CHUNK))
	if not chunks.has(k): return false
	for x: Dictionary in chunks[k].get_meta("notes"):
		if x.h > 1.6 and x.u - u > 0.0 and x.u - u < 3.0: return true
	return false
