class_name IconButton
extends Control
## 직접 그린 아이콘 버튼. 여러 손가락 터치는 ui.gd 가 처리한다.

signal tapped

var icon := "bell"
var radius := 34.0
var caption := ""
var strong := false
var font: Font
var _down := 0.0
var _hover := false


func _init(i: String, r := 34.0, cap := "", st := false) -> void:
	icon = i
	radius = r
	caption = cap
	strong = st
	custom_minimum_size = Vector2(r * 2, r * 2)
	size = custom_minimum_size
	mouse_entered.connect(func() -> void: _set_hover(true))
	mouse_exited.connect(func() -> void: _set_hover(false))


func _set_hover(h: bool) -> void:
	_hover = h
	queue_redraw()


func hit(p: Vector2) -> bool:
	return is_visible_in_tree() and (get_global_transform().affine_inverse() * p - size * 0.5).length() < radius * 1.2


func press() -> void:
	_down = 1.0
	tapped.emit()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		press()
		accept_event()


func _process(dt: float) -> void:
	if _down > 0.0:
		_down = maxf(0.0, _down - dt * 4.0)
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := radius * (1.0 - 0.08 * _down)
	draw_circle(c + Vector2(0, 2), r + 1.0, Color(0.10, 0.08, 0.16, 0.12), true, -1, true)
	draw_circle(c, r, Color(1, 0.98, 0.94, (0.34 if strong else 0.20) + 0.16 * float(_hover) + 0.30 * _down), true, -1, true)
	draw_arc(c, r, 0, TAU, 64, Color(1, 1, 1, 0.75), 1.8, true)
	paint(self, icon, c, radius * 0.50, Color.WHITE)
	if caption != "" and font:
		draw_string_outline(font, Vector2(0, size.y + 19), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, 4, Color(0.15, 0.12, 0.22, 0.35))
		draw_string(font, Vector2(0, size.y + 19), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.92))


static func paint(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.16)
	var L := func(a: Array) -> void:
		var p := PackedVector2Array()
		for v: Vector2 in a: p.append(c + v * s)
		ci.draw_polyline(p, col, w, true)
		ci.draw_circle(p[0], w * 0.5, col, true, -1, true)
		ci.draw_circle(p[p.size() - 1], w * 0.5, col, true, -1, true)
	match id:
		"note":
			ci.draw_set_transform(c + Vector2(-0.30, 0.55) * s, -0.35, Vector2(1.0, 0.72))
			ci.draw_circle(Vector2.ZERO, s * 0.40, col, true, -1, true)
			ci.draw_set_transform(Vector2.ZERO)
			L.call([Vector2(0.06, 0.5), Vector2(0.06, -0.85), Vector2(0.42, -0.62), Vector2(0.60, -0.22), Vector2(0.50, 0.08)])
		"bell":
			var p := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				p.append(c + Vector2(cos(a) * 0.58, sin(a) * 0.70 - 0.05) * s)
			p.append(c + Vector2(0.64, 0.28) * s)
			p.append(c + Vector2(0.86, 0.52) * s)
			p.append(c + Vector2(-0.86, 0.52) * s)
			p.append(c + Vector2(-0.64, 0.28) * s)
			ci.draw_colored_polygon(p, col)
			ci.draw_circle(c + Vector2(0, 0.74) * s, s * 0.17, col, true, -1, true)
			ci.draw_circle(c + Vector2(0, -0.82) * s, s * 0.11, col, true, -1, true)
		"camera":
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(int(ceil(w)))
			sb.border_color = col
			sb.set_corner_radius_all(int(s * 0.28))
			ci.draw_style_box(sb, Rect2(c + Vector2(-0.92, -0.52) * s, Vector2(1.84, 1.26) * s))
			ci.draw_arc(c + Vector2(0, 0.10) * s, s * 0.34, 0, TAU, 32, col, w, true)
			L.call([Vector2(-0.30, -0.60), Vector2(-0.18, -0.80), Vector2(0.18, -0.80), Vector2(0.30, -0.60)])
		"eye":
			var a := []
			for i in 13: a.append(Vector2(-0.95 + 1.9 * i / 12.0, -0.55 * sin(PI * i / 12.0)))
			var b := []
			for i in 13: b.append(Vector2(-0.95 + 1.9 * i / 12.0, 0.55 * sin(PI * i / 12.0)))
			L.call(a)
			L.call(b)
			ci.draw_circle(c, s * 0.26, col, true, -1, true)
		"menu":
			for y: float in [-0.5, 0.0, 0.5]: L.call([Vector2(-0.62, y), Vector2(0.62, y)])
		"hop":
			L.call([Vector2(0, 0.20), Vector2(0, -0.80)])
			L.call([Vector2(-0.48, -0.34), Vector2(0, -0.82), Vector2(0.48, -0.34)])
			L.call([Vector2(-0.75, 0.42), Vector2(-0.30, 0.68), Vector2(0.30, 0.68), Vector2(0.75, 0.42)])
		"kick":
			L.call([Vector2(-0.95, 0.30), Vector2(-0.50, 0.42), Vector2(0.42, 0.42), Vector2(0.50, -0.80), Vector2(0.20, -0.86)])
			for x: float in [-0.62, 0.62]: ci.draw_circle(c + Vector2(x, 0.68) * s, s * 0.17, col, true, -1, true)
			for y: float in [-0.52, -0.14]: L.call([Vector2(-0.98, y), Vector2(-0.30, y)])
		"back": L.call([Vector2(0.30, -0.65), Vector2(-0.35, 0.0), Vector2(0.30, 0.65)])
		"filter":
			for v: Vector2 in [Vector2(0, -0.32), Vector2(-0.32, 0.24), Vector2(0.32, 0.24)]: ci.draw_arc(c + v * s, s * 0.44, 0, TAU, 32, col, w * 0.8, true)
