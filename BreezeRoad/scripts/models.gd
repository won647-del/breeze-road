class_name Models
## .glb 안의 메시를 이름으로 꺼내고 공용 재질을 입힌다. 모델을 바꾸고 싶으면 models/*.glb 를 같은 이름으로 교체하면 된다.

static var _mesh := {}
static var mats := {}


static func setup() -> void:
	if not mats.is_empty(): return
	var prop: Shader = load("res://shaders/prop.gdshader")
	var leaf: Shader = load("res://shaders/leaf.gdshader")
	var lt: Texture2D = load("res://textures/leaf.png")
	mats["prop"] = _m(prop, {})
	mats["solo"] = _m(prop, {"use_instance": false})
	mats["float"] = _m(prop, {"use_instance": false, "sway": 0.12, "glow_power": 0.9})
	mats["glow"] = _m(prop, {"use_instance": false, "glow_day": 1.0, "glow_power": 0.75, "spin": 1.6})
	mats["ring"] = _m(prop, {"use_instance": false, "glow_day": 1.0, "glow_power": 0.8})
	mats["tree"] = _m(leaf, {"leaf_tex": lt, "sway": 0.010, "sway_pow": 1.6, "flutter": 0.035})
	mats["pine"] = _m(leaf, {"leaf_tex": lt, "sway": 0.005, "sway_pow": 1.7, "flutter": 0.010, "translucency": 0.15})
	mats["grass"] = _m(leaf, {"leaf_tex": lt, "sway": 0.42, "sway_pow": 1.4, "flutter": 0.0, "translucency": 0.35})
	mats["tall"] = _m(leaf, {"leaf_tex": lt, "sway": 0.055, "sway_pow": 1.5, "flutter": 0.012, "translucency": 0.35})
	mats["flower"] = _m(leaf, {"leaf_tex": lt, "sway": 0.3, "sway_pow": 1.4, "flutter": 0.0})
	var hero := _m(load("res://shaders/hero.gdshader"), {"face_tex": load("res://textures/face.png"), "noise_tex": load("res://textures/noise.png")})
	mats["hero"] = hero
	mats["pool"] = _m(load("res://shaders/pool.gdshader"), {})
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	(mats["pool"] as ShaderMaterial).render_priority = 8
	pm.material = mats["pool"]
	_mesh["pool|prop|tree"] = pm
	for f in ["nature", "town", "landmark", "life", "scooter", "rider"]:
		var n: Node = (load("res://models/%s.glb" % f) as PackedScene).instantiate()
		_walk(n)
		n.free()


static func _m(s: Shader, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for k: String in p: m.set_shader_parameter(k, p[k])
	return m


static func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		_mesh[String(n.name)] = (n as MeshInstance3D).mesh
	for c in n.get_children(): _walk(c)


## prop_mat : 단단한 부분 재질, leaf_mat : 잎 부분 재질
static func mesh(id: String, prop_mat := "prop", leaf_mat := "tree") -> Mesh:
	var key := id + "|" + prop_mat + "|" + leaf_mat
	if _mesh.has(key): return _mesh[key]
	var src: Mesh = _mesh[id]
	var m: Mesh = src.duplicate()
	for i in m.get_surface_count():
		var sm := src.surface_get_material(i)
		m.surface_set_material(i, mats[leaf_mat] if sm and sm.resource_name.begins_with("leaf") else mats[prop_mat])
	_mesh[key] = m
	return m


static func node(id: String, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id, "solo")
	if mat: mi.material_override = mat
	return mi
