extends Node
## 저장, 설정, 꾸미기, 작은 소원(미션)

signal toast(text: String, icon: String)
signal changed

const PATH := "user://breeze_road.json"
const SCOOTER: Array[Dictionary] = [
	{"name": "민트", "c": Color("8fd6c4"), "cost": 0}, {"name": "살구", "c": Color("ffb38a"), "cost": 80},
	{"name": "하늘", "c": Color("8cc4ee"), "cost": 160}, {"name": "레몬", "c": Color("ffd966"), "cost": 260},
	{"name": "라일락", "c": Color("c3a6ea"), "cost": 380}, {"name": "체리", "c": Color("ef6a6a"), "cost": 520}]
const SCARF: Array[Dictionary] = [
	{"name": "노을", "c": Color("f0644f"), "cost": 0}, {"name": "겨자", "c": Color("efb23a"), "cost": 80},
	{"name": "솜사탕", "c": Color("ff9fc0"), "cost": 160}, {"name": "숲", "c": Color("5f9e6e"), "cost": 260},
	{"name": "밤하늘", "c": Color("4a5fae"), "cost": 380}, {"name": "눈꽃", "c": Color("f4f6fb"), "cost": 520}]
const WISHES: Array[Dictionary] = [
	{"id": "note", "text": "음표 %d개 모으기", "n": [30, 50, 80]}, {"id": "cat", "text": "고양이 %d마리에게 인사하기", "n": [2, 3, 5]},
	{"id": "ring", "text": "바람 고리 %d개 지나기", "n": [2, 4, 6]}, {"id": "hop", "text": "폴짝 뛰어 발판 돌리기 %d번", "n": [3, 6, 10]},
	{"id": "dist", "text": "%dm 달리기", "n": [800, 1500, 2500]}, {"id": "photo", "text": "사진 %d장 남기기", "n": [1, 2, 3]},
	{"id": "melody", "text": "멜로디 %d번 완성하기", "n": [2, 4, 6]}, {"id": "bird", "text": "새 떼 %d번 만나기", "n": [2, 3, 4]}]

var d := {
	"notes": 0, "notes_total": 0, "dist": 0.0, "best": 0.0, "cats": 0, "photos": 0, "rings": 0, "melody": 0,
	"scooter": 0, "scarf": 0, "own_scooter": [0], "own_scarf": [0], "seen": [], "wishes": [], "wish_done": 0,
	"music": 0.7, "sfx": 0.8, "quality": -1, "auto": false, "time": 0, "cam": 0, "tutorial": false}
var _dirty := false


func _ready() -> void:
	load_save()
	var t := Timer.new()
	t.wait_time = 8.0
	t.timeout.connect(_autosave)
	add_child(t)
	t.start()


## 폰 앱이거나 폰 브라우저
func is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _autosave() -> void:
	if _dirty: save()


func load_save() -> void:
	if FileAccess.file_exists(PATH):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if j is Dictionary:
			for k: String in d:
				if j.has(k) and (typeof(j[k]) == typeof(d[k]) or (j[k] is float and d[k] is int)):
					d[k] = int(j[k]) if d[k] is int else j[k]
	for k in ["own_scooter", "own_scarf", "seen"]:
		d[k] = (d[k] as Array).map(func(x: Variant) -> int: return int(x))
	d.scooter = clampi(d.scooter, 0, SCOOTER.size() - 1)
	d.scarf = clampi(d.scarf, 0, SCARF.size() - 1)
	if d.quality < 0:
		d.quality = 0 if is_phone() else (1 if OS.has_feature("web") else 2)
	while (d.wishes as Array).size() < 3:
		_new_wish()


func save() -> void:
	_dirty = false
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d))


func mark() -> void:
	_dirty = true
	changed.emit()


func _new_wish() -> void:
	var used := (d.wishes as Array).map(func(w: Dictionary) -> String: return w.id)
	var pool := WISHES.filter(func(w: Dictionary) -> bool: return not used.has(w.id))
	var w: Dictionary = pool.pick_random()
	var lv := mini(int(d.wish_done) / 4, 2)
	d.wishes.append({"id": w.id, "n": w.n[lv], "p": 0.0})


func wish_text(w: Dictionary) -> String:
	for x in WISHES:
		if x.id == w.id: return x.text % int(w.n)
	return ""


func progress(id: String, amount := 1.0) -> void:
	for w: Dictionary in d.wishes.duplicate():
		if w.id != id: continue
		w.p += amount
		if w.p >= w.n:
			d.wishes.erase(w)
			d.wish_done += 1
			d.notes += 15
			toast.emit("작은 소원을 이뤘어요  +15", "note")
			toast_sound = true
			_new_wish()
	mark()

var toast_sound := false


func buy(kind: String, i: int) -> bool:
	var list := SCOOTER if kind == "scooter" else SCARF
	var own: Array = d["own_" + kind]
	if not own.has(i):
		if d.notes < list[i].cost: return false
		d.notes -= list[i].cost
		own.append(i)
	d[kind] = i
	mark()
	save()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save()
