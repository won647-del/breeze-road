class_name ChunkData
## 길 한 토막(48m)의 땅과 소품 배치를 계산한다. 다른 스레드에서 돌기 때문에 노드를 만지지 않는다.

static var DS := PackedFloat32Array([0.0, 3.3, 4.2, 5.4, 7.0, 9.0, 12.0, 16.0, 21.0, 27.0, 35.0, 45.0, 58.0, 76.0, 100.0, 135.0, 180.0, 240.0, 320.0])
const ROWS := 12

class Buf:
	var a := PackedFloat32Array()

## 풍경 색표의 스레드 안전 사본. (읽기 전용 상수 사전을 여러 스레드가 함께 읽으면 Godot 이 충돌한다)
class Table:
	var g1 := PackedColorArray()
	var g2 := PackedColorArray()
	var scatter := PackedColorArray()
	var amount := PackedFloat32Array()
	var film := PackedFloat32Array()
	var brick := PackedFloat32Array()

var T: Table
var index := 0
var u0 := 0.0
var base := Vector3.ZERO        ## 토막 기준점(64비트 원점 기준은 main 에서 처리)
var base_x := 0.0
var terrain: Array = []
var road: Array = []
var wires := PackedVector3Array()
var inst := {}                  ## 모델 이름 -> Buf (MultiMesh 버퍼)
var notes: Array[Vector3] = []  ## (u, d, 높이)
var rings: Array[Vector3] = []
var cats: Array[Dictionary] = []
var birds: Array[Vector3] = []
var mills: Array[Transform3D] = []
var boats: Array[Transform3D] = []
var balloons: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()
var density := 1.0
var _snow := 0.0


## 메인 스레드에서 한 번만 만든다
static func make_table() -> Table:
	var t := Table.new()
	for r in Road.REGIONS:
		t.g1.append(r.g1)
		t.g2.append(r.g2)
		t.scatter.append(r.scatter)
		t.amount.append(r.amount)
		t.film.append(r.film)
		t.brick.append(r.brick)
	return t


const STAGES := 8


func build(i: int, dens: float) -> void:
	for s in STAGES: stage(i, dens, s)


## 여덟 단계로 나눠 만든다 (0 은 준비)
func stage(i: int, dens: float, s: int) -> void:
	match s:
		0:
			index = i
			density = dens
			u0 = i * Road.CHUNK
			base_x = Road.cx(u0)
			rng.seed = hash(i * 7919 + int(Road.ph[0] * 10000.0))
		1: _terrain()
		2: _road()
		3: _props_build()
		4: _props_trees()
		5: _props_grass()
		6: _props_field()
		7: _pickups()


func pt(u: float, d: float, y: float) -> Vector3:
	return Vector3(Road.cx(u) + d * Road.sec(u) - base_x, y, -(u - u0))


func _terrain() -> void:
	var ds := PackedFloat32Array()
	for k in range(DS.size() - 1, 0, -1): ds.append(-DS[k])
	for k in DS.size(): ds.append(DS[k])
	var W := ds.size()
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var step := Road.CHUNK / ROWS
	# 법선을 이음매 없이 구하려고 앞뒤로 한 줄씩 더 계산
	var grid: Array[PackedVector3Array] = []
	for r in range(-1, ROWS + 2):
		var u := u0 + r * step
		var row := PackedVector3Array()
		var x := Road.cx(u) - base_x
		var s := Road.sec(u)
		for d in ds: row.append(Vector3(x + d * s, Road.ground(u, d), -(u - u0)))
		grid.append(row)
	for r in range(1, ROWS + 2):
		var u := u0 + (r - 1) * step
		var m := Road.region_mix(u)
		var A := int(m.x)
		var B := int(m.y)
		var g1: Color = T.g1[A].lerp(T.g1[B], m.z)
		var g2: Color = T.g2[A].lerp(T.g2[B], m.z)
		var sea := Road.region_weight(u, 1)
		var snow := Road.region_weight(u, 4)
		for k in W:
			var p := grid[r][k]
			var tx := grid[r][mini(k + 1, W - 1)] - grid[r][maxi(k - 1, 0)]
			var tz := grid[r - 1][k] - grid[r + 1][k]
			var n := tz.cross(tx).normalized()
			if n.y < 0.0: n = -n
			var a := absf(ds[k])
			var c := g1.lerp(g2, clampf(0.5 + Road.noise.get_noise_2d(ds[k] * 1.7 + 300.0, u * 1.7) * 1.3, 0.0, 1.0))
			var grass := 1.0 - snow
			# 길가 흙
			var dirt := smoothstep(5.0, 3.2, a) * 0.75
			c = c.lerp(Color("b79a70").lerp(Color("e6ebf4"), snow), dirt)
			# 가파른 곳은 바위 빛
			c = c.lerp(Color("a89c88").lerp(Color("b8c2d6"), snow), smoothstep(0.80, 0.62, n.y) * 0.8)
			var on_beach := 0.0
			if ds[k] > 0.0 and sea > 0.0:
				on_beach = sea * smoothstep(Road.SEA + 4.6, Road.SEA + 2.4, p.y)
				c = c.lerp(Color("ecd6a4"), on_beach)
				grass *= 1.0 - on_beach
			v.append(p)
			nrm.append(n)
			col.append(Color(c.r, c.g, c.b, grass))
			uv.append(Vector2(0.0 if ds[k] > 0.0 and sea > 0.02 else 1.0, 0.0))
	for r in ROWS:
		for k in W - 1:
			var a := r * W + k
			idx.append_array([a, a + W, a + 1, a + 1, a + W, a + W + 1])
	terrain.resize(Mesh.ARRAY_MAX)
	terrain[Mesh.ARRAY_VERTEX] = v
	terrain[Mesh.ARRAY_NORMAL] = nrm
	terrain[Mesh.ARRAY_COLOR] = col
	terrain[Mesh.ARRAY_TEX_UV] = uv
	terrain[Mesh.ARRAY_INDEX] = idx


func _road() -> void:
	var xs: Array[float] = [-3.15, -1.6, 0.0, 1.6, 3.15]
	var n_rows := 32
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in n_rows + 1:
		var u := u0 + r * Road.CHUNK / n_rows
		var y := Road.cy(u)
		var m := Road.region_mix(u)
		var A := int(m.x)
		var B := int(m.y)
		var sc: Color = T.scatter[A].lerp(T.scatter[B], m.z)
		var amt := lerpf(T.amount[A], T.amount[B], m.z)
		var film := lerpf(T.film[A], T.film[B], m.z)
		var br := lerpf(T.brick[A], T.brick[B], m.z)
		var n := Vector3(0.0, 1.0, Road.cy1(u)).normalized()
		for x in xs:
			v.append(pt(u, x, y + 0.012 - 0.022 * absf(x) / 3.0))
			nrm.append(n)
			col.append(Color(sc.r, sc.g, sc.b, amt))
			uv.append(Vector2(x, r * Road.CHUNK / n_rows))
			uv2.append(Vector2(br, film))
	for r in n_rows:
		for k in 4:
			var a := r * 5 + k
			idx.append_array([a, a + 5, a + 1, a + 1, a + 5, a + 6])
	road.resize(Mesh.ARRAY_MAX)
	road[Mesh.ARRAY_VERTEX] = v
	road[Mesh.ARRAY_NORMAL] = nrm
	road[Mesh.ARRAY_COLOR] = col
	road[Mesh.ARRAY_TEX_UV] = uv
	road[Mesh.ARRAY_TEX_UV2] = uv2
	road[Mesh.ARRAY_INDEX] = idx


## 소품 하나 놓기. yaw 는 길 방향 기준(0 = 길과 나란히), tint 는 색칠
func put(id: String, u: float, d: float, yaw: float, s := 1.0, tint := Color.WHITE, dy := 0.0, follow := true, sy := 1.0) -> Transform3D:
	var y := Road.ground(u, d) + dy
	var b := Basis(Vector3.UP, (Road.heading(u) if follow else 0.0) + yaw).scaled(Vector3(s, s * sy, s))
	var t := Transform3D(b, pt(u, d, y))
	put_t(id, t, tint)
	return t


func put_t(id: String, t: Transform3D, tint := Color.WHITE) -> void:
	if not inst.has(id): inst[id] = Buf.new()
	var c := tint.srgb_to_linear()
	(inst[id] as Buf).a.append_array(PackedFloat32Array([
		t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x,
		t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y,
		t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z,
		1.0, 1.0, 1.0, 1.0, c.r, c.g, c.b, _snow]))


func pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()]


func pick_c(a: PackedColorArray) -> Color:
	return a[rng.randi() % a.size()]


func jitter(c: Color, h := 0.02, v := 0.10) -> Color:
	return Color.from_hsv(fposmod(c.h + rng.randf_range(-h, h), 1.0), clampf(c.s * rng.randf_range(0.88, 1.1), 0, 1), clampf(c.v * rng.randf_range(1.0 - v, 1.0 + v * 0.6), 0, 1))


## 이 자리의 풍경 번호 (경계에서는 확률로 섞는다)
func reg(u: float) -> int:
	var m := Road.region_mix(u)
	var r := int(m.y) if rng.randf() < m.z else int(m.x)
	_snow = Road.region_weight(u, 4)
	return r


static var PASTEL := PackedColorArray([Color("fff4dc"), Color("ffe1cf"), Color("dcecef"), Color("f7d9d5"), Color("e9ecd2"), Color("ffeab8")])
static var PINK := PackedColorArray([Color("ffb9cb"), Color("ffcad6"), Color("ffa9c1"), Color("ffdce4")])
static var GREEN := PackedColorArray([Color("86b553"), Color("72a552"), Color("9dc25c"), Color("6b9d5b")])
static var MAPLE := PackedColorArray([Color("e8752f"), Color("f09a34"), Color("d95430"), Color("f2bb42"), Color("c8452f"), Color("f0a03a")])
static var PINE_C := PackedColorArray([Color("4f8260"), Color("5b8f68"), Color("48775e")])


func _tree(r: int, u: float, d: float, s := 1.0) -> void:
	var yaw := rng.randf() * TAU
	s *= rng.randf_range(0.82, 1.2)
	match r:
		0:
			if rng.randf() < 0.72: put("cherry", u, d, yaw, s, jitter(pick_c(PINK), 0.01, 0.05))
			else: put(pick(["tree_a", "tree_b"]), u, d, yaw, s, jitter(pick_c(GREEN)))
		1, 2: put(pick(["tree_a", "tree_b"]), u, d, yaw, s, jitter(pick_c(GREEN)))
		3: put(pick(["tree_a", "tree_b", "tree_b"]), u, d, yaw, s * 1.08, jitter(pick_c(MAPLE)))
		_: put("pine", u, d, yaw, s, jitter(pick_c(PINE_C)))


func _props_build() -> void:
	var k0 := index
	# ---- 큰 구조물 : 16m 간격 자리 ----
	for side: float in [-1.0, 1.0]:
		for j in 3:
			var u := u0 + 8.0 + j * 16.0
			var r := reg(u)
			var face := (PI * 0.5) * side * -1.0   # 앞면이 길을 보게
			if r == 0 or r == 4:
				if rng.randf() < (0.86 if r == 0 else 0.74):
					var d := side * rng.randf_range(11.2, 12.6)
					var h: String = pick(["house_a", "house_a", "house_b", "house_b", "house_c", "shop"])
					put(h, u + rng.randf_range(-1.0, 1.0), d, face + rng.randf_range(-0.05, 0.05), 1.0, pick_c(PASTEL))
					for q in 8:
						var fu := u - 7.0 + q * 2.0
						if absf(fu - u) > 1.9 and h != "shop": put("fence" if (k0 + j) % 3 else "wall", fu, side * 5.6, 0.0, 1.0, Color("fffaf0"))
					if rng.randf() < 0.3: put(pick(["mailbox"]), u + 2.3, side * 5.0, face)
					if rng.randf() < 0.24: put("vending", u + rng.randf_range(-4.0, -3.0), side * 5.0, face)
				else:
					for q in 3: _tree(r, u + rng.randf_range(-6, 6), side * rng.randf_range(8.0, 15.0))
					if rng.randf() < 0.5: put("bench", u, side * 4.9, face)
				if r == 4 and rng.randf() < 0.55:
					put("snowman", u + rng.randf_range(5.0, 7.0), side * rng.randf_range(6.6, 8.5), face + rng.randf_range(-0.4, 0.4), rng.randf_range(0.8, 1.05))
				if r == 4 and rng.randf() < 0.45:
					var t := put("pine", u - 6.8, side * 7.0, rng.randf() * TAU, 0.92, PINE_C[1])
					put_t("xlights", t)
			elif r == 1:
				if side < 0.0 and rng.randf() < 0.24: put(pick(["house_a", "house_c"]), u, -rng.randf_range(16.0, 30.0), PI * 0.5, 1.0, pick_c(PASTEL))
				if side < 0.0 and rng.randf() < 0.16: put("busstop", u, -5.4, PI * 0.5)
				if side > 0.0 and rng.randf() < 0.25: put("bench", u, 3.95 + 0.45, -PI * 0.5 + PI)
			elif r == 2:
				if rng.randf() < 0.35: put("hay", u, side * rng.randf_range(24.0, 60.0), rng.randf() * TAU, rng.randf_range(0.9, 1.2))
			elif r == 3:
				if rng.randf() < 0.16: put("bench", u, side * 4.7, face)
				if rng.randf() < 0.07: put("house_a", u, side * rng.randf_range(15.0, 20.0), face, 1.0, PASTEL[0])
	# ---- 2m 간격 난간·울타리 ----
	for j in 24:
		var u := u0 + 1.0 + j * 2.0
		var r := reg(u)
		if r == 1: put("rail", u, 3.75, 0.0)
		elif r == 2 and (index / 2) % 3 != 0: put("fence", u, 4.3 if index % 2 else -4.3, 0.0, 1.0, Color("fff6e6"))
	# ---- 가로등, 전봇대 ----
	for j in 2:
		var u := u0 + 12.0 + j * 24.0
		var r := reg(u)
		if r != 2 and (r != 3 or j == 0):
			var ld: float = -4.15 if r == 1 else (4.15 if (index + j) % 2 else -4.15)
			put("lamp", u, ld, (-PI * 0.5) if ld < 0.0 else PI * 0.5)
			var pd := ld - signf(ld) * 1.6
			put_t("pool", Transform3D(Basis(Vector3.UP, Road.heading(u)) * Basis(Vector3.RIGHT, atan(Road.cy1(u))), pt(u, pd, Road.cy(u) + 0.05)))
		if r != 1 and r != 3:
			var up := u0 + j * 24.0
			put("pole", up, -5.0, 0.0)
	_wires()
	_snow = 0.0


func _props_trees() -> void:
	var L := Road.CHUNK
	var cnt := int(34 * density)
	for j in cnt:
		var u := u0 + rng.randf() * L
		var r := reg(u)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var q := rng.randf()
		match r:
			0:
				if j < 6: _tree(0, u, side * rng.randf_range(6.6, 7.6), 0.86)
				else: _tree(0, u, side * rng.randf_range(19.0, 105.0) , 1.15)
			1: if side < 0.0 or q < 0.0: _tree(1, u, -rng.randf_range(9.0, 110.0))
			2: if q < 0.42: _tree(2, u, side * rng.randf_range(42.0, 150.0), 1.2)
			3:
				_tree(3, u, side * (5.8 + 60.0 * pow(rng.randf(), 1.7)))
				_tree(3, u0 + rng.randf() * L, side * (7.0 + 75.0 * rng.randf()), 1.15)
				if q < 0.35: put("bush", u, side * rng.randf_range(4.6, 14.0), rng.randf() * TAU, rng.randf_range(0.8, 1.4), jitter(pick_c(MAPLE)))
				if q > 0.84: put(pick(["rock_a", "rock_b"]), u, side * rng.randf_range(5.0, 18.0), rng.randf() * TAU, rng.randf_range(0.6, 1.7), Color("d8d2c0"))
			_: _tree(4, u, side * (rng.randf_range(18.0, 110.0) if q < 0.8 else rng.randf_range(6.8, 8.0)), 1.15)
	_snow = 0.0


func _props_grass() -> void:
	var L := Road.CHUNK
	for j in int(330 * density):
		var u := u0 + rng.randf() * L
		var r := reg(u)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var d := side * (3.35 + 24.0 * pow(rng.randf(), 1.8))
		if r == 4:
			if j % 9 == 0: put("grass", u, d, rng.randf() * TAU, rng.randf_range(0.6, 0.9), Color("b9b489"))
			continue
		if r == 1 and d > 9.0:
			if j % 5 == 0 and Road.ground(u, d) > Road.SEA + 2.2: put("reed", u, d, rng.randf() * TAU, rng.randf_range(0.7, 1.1), jitter(Color("cdbb78")))
			continue
		if (r == 0) and absf(d) > 8.0 and absf(d) < 16.0: continue
		var gc := T.g1[r].lerp(T.g2[r], rng.randf()).lightened(0.12)
		if j % 6 == 0 and r != 3:
			var fc: Color = pick([Color("ffffff"), Color("ffd84f"), Color("ff9fb4"), Color("c9b1f2")] if r != 1 else [Color("ffffff"), Color("8fb8f2"), Color("ffe07a")])
			put("flower", u, d, rng.randf() * TAU, rng.randf_range(0.8, 1.25), fc)
		else:
			put("grass", u, d, rng.randf() * TAU, rng.randf_range(0.75, 1.35), jitter(gc, 0.015, 0.08))
	_snow = 0.0


func _props_field() -> void:
	var L := Road.CHUNK
	for row in int(9 * minf(density + 0.25, 1.0)):
		for side: float in [-1.0, 1.0]:
			for j in 34:
				var u := u0 + (j + rng.randf_range(-0.3, 0.3)) * L / 34.0
				if reg(u) != 2: continue
				var d := side * (5.6 + row * 1.75 + rng.randf_range(-0.35, 0.35))
				if Road.noise.get_noise_2d(d * 0.6 + 900.0, u * 0.6) < -0.30: continue
				put("sunflower", u, d, Road.heading(u) * -1.0 - 0.35 + rng.randf_range(-0.35, 0.35), rng.randf_range(0.82, 1.18), jitter(Color("fffdf5"), 0.0, 0.08))
	# ---- 풍경의 주인공 ----
	var mid := reg(u0 + 24.0)
	var f := fposmod(u0, Road.REGION_LEN) / Road.REGION_LEN
	if mid == 2 and index % 3 == 0:
		var side := -1.0 if (index / 3) % 2 else 1.0
		var t := put("windmill", u0 + 24.0, side * rng.randf_range(30.0, 48.0), -side * PI * 0.5 + side * 0.5)
		mills.append(t)
	if mid == 1:
		if f > 0.42 and f <= 0.42 + Road.CHUNK / Road.REGION_LEN:
			for q in 9: _rock_at(u0 + 24.0 + rng.randf_range(-5, 5), 74.0 + rng.randf_range(-5, 5), rng.randf_range(3.5, 6.0))
			var t := Transform3D(Basis(Vector3.UP, -PI * 0.5), pt(u0 + 24.0, 74.0, Road.SEA + 2.6))
			put_t("lighthouse", t)
		elif rng.randf() < 0.6:
			boats.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.3), pt(u0 + 24.0, rng.randf_range(62.0, 150.0), Road.SEA - 0.25)))
		if rng.randf() < 0.22:
			for q in 3:
				var t := Transform3D(Basis(Vector3.UP, -PI * 0.5 + Road.heading(u0 + 30.0)), pt(u0 + 30.0, 39.0 + q * 6.0, Road.SEA + 0.75))
				put_t("dock", t)
	if (mid == 2 or mid == 0) and rng.randf() < 0.34:
		balloons.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.5), pt(u0 + 24.0, (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(45.0, 130.0), Road.cy(u0) + rng.randf_range(26.0, 48.0))))
	_snow = 0.0


func _rock_at(u: float, d: float, s: float) -> void:
	put_t(pick(["rock_a", "rock_b"]), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), pt(u, d, Road.SEA - 0.5)), Color("cfc6b4"))


func _has_pole(u: float) -> bool:
	var r := Road.region_at(u)
	return r != 1 and r != 3


func _wires() -> void:
	for j in 2:
		var a := u0 + j * 24.0
		if not _has_pole(a) or not _has_pole(a + 24.0): continue
		var ya := Road.ground(a, -5.0)
		var yb := Road.ground(a + 24.0, -5.0)
		for w: Vector2 in [Vector2(-0.85, 7.05), Vector2(0.85, 7.05), Vector2(-0.38, 7.05), Vector2(0.65, 6.5)]:
			var ha := Road.heading(a)
			var hb := Road.heading(a + 24.0)
			var p := pt(a, -5.0, ya + w.y) + Vector3(cos(ha), 0, -sin(ha)) * w.x
			var q := pt(a + 24.0, -5.0, yb + w.y) + Vector3(cos(hb), 0, -sin(hb)) * w.x
			var prev := p
			for s in range(1, 11):
				var t := s / 10.0
				var c := p.lerp(q, t) - Vector3(0, 0.75 * 4.0 * t * (1.0 - t), 0)
				wires.append(prev)
				wires.append(c)
				prev = c


func _pickups() -> void:
	if index < 1: return
	var r := Road.region_at(u0 + 24.0)
	# 음표 한 줄 = 멜로디 한 소절(8개)
	if rng.randf() < 0.82:
		var amp := rng.randf_range(0.4, 1.7)
		var c := rng.randf_range(-0.7, 0.7)
		var p := rng.randf() * TAU
		var fr := rng.randf_range(0.10, 0.22)
		var hop := rng.randf() < 0.26
		for j in 8:
			var u := u0 + 8.0 + j * 3.6
			var h := 0.75
			if hop and j >= 3 and j <= 5: h = 1.75 if j == 4 else 1.45
			notes.append(Vector3(u, clampf(c + amp * sin(u * fr + p), -2.3, 2.3), h))
	if index % 5 == 3: rings.append(Vector3(u0 + 43.0, rng.randf_range(-1.1, 1.1), 1.35))
	if rng.randf() < 0.42:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var coat: Color = pick([Color("f2a65e"), Color("fff6ea"), Color("6b6670"), Color("c9a27a"), Color("b9b4b0")])
		cats.append({"u": u0 + rng.randf_range(4, 44), "d": (side * 3.5) if r != 1 else -3.6, "sit": rng.randf() < 0.65, "c": coat})
	if rng.randf() < 0.22: birds.append(Vector3(u0 + rng.randf_range(8, 40), rng.randf_range(-1.8, 1.8), 0))
