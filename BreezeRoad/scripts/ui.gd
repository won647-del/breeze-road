class_name GameUI
extends CanvasLayer
## 화면 위의 모든 것 : 제목, 주행 정보, 메뉴, 꾸미기, 설정, 사진 모드

signal start
signal act(id: String)

const INK := Color("4a3b4a")
const CREAM := Color("fff8ec")
const CORAL := Color("ee6f57")

var f_pen: FontFile = load("res://fonts/NanumPen.ttf")
var f_r: FontFile = load("res://fonts/NanumSquareRoundR.ttf")
var f_b: FontFile = load("res://fonts/NanumSquareRoundEB.ttf")
var root := Control.new()
var post := ColorRect.new()
var title := Control.new()
var hud := Control.new()
var photo := Control.new()
var panel_holder := Control.new()
var shade := ColorRect.new()
var l_region: Label
var l_info: Label
var l_notes: Label
var l_filter: Label
var wish_box := VBoxContainer.new()
var banner := Control.new()
var l_ban: Label
var l_sub: Label
var toast_l: Label
var buttons: Array[IconButton] = []
var hint: Label
var open_panel := ""
var from_title := false
var _touch_mode := false
var filter_mode := 0


func _ready() -> void:
	layer = 5
	var th := Theme.new()
	th.default_font = f_r
	th.default_font_size = 20
	root.theme = th
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/photo.gdshader")
	post.material = pm
	_full(post, root)
	_touch_mode = DisplayServer.is_touchscreen_available() or Game.is_phone() or OS.get_cmdline_user_args().has("--touch")
	if _touch_mode: get_window().content_scale_factor = 1.1
	_build_title()
	_build_hud()
	_build_photo()
	shade.color = Color(0.16, 0.11, 0.20, 0.42)
	_full(shade, root)
	shade.visible = false
	_full(panel_holder, root)
	hud.visible = false
	photo.visible = false
	Game.toast.connect(func(t: String, _i: String) -> void: toast(t))
	Game.changed.connect(refresh)
	refresh()


func _full(c: Control, p: Node) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)


func _label(t: String, font: Font, size: int, col := Color.WHITE, shadow := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0.16, 0.10, 0.22, 0.42))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(1, size / 26))
		l.add_theme_constant_override("shadow_outline_size", 3 if size < 30 else size / 9)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _at(c: Control, preset: int, off: Vector2, p: Node) -> void:
	p.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.offset_left += off.x
	c.offset_right += off.x
	c.offset_top += off.y
	c.offset_bottom += off.y


func _style(bg: Color, r := 26, pad := Vector2(26, 11)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.anti_aliasing_size = 1.2
	return s


func _btn(t: String, cb: Callable, primary := false, w := 0.0, size := 21) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", f_b)
	b.add_theme_font_size_override("font_size", size)
	var bg := CORAL if primary else Color(1, 0.985, 0.95, 0.94)
	var fg := Color.WHITE if primary else INK
	b.add_theme_stylebox_override("normal", _style(bg))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.10) if primary else Color.WHITE))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.08)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.90, 0.87, 0.84, 0.8)))
	var fs := _style(Color(0, 0, 0, 0))
	fs.set_border_width_all(2)
	fs.border_color = Color(CORAL, 0.7)
	b.add_theme_stylebox_override("focus", fs)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
	if w > 0.0: b.custom_minimum_size.x = w
	b.pressed.connect(func() -> void:
		act.emit("click")
		cb.call())
	return b


# ---------------------------------------------------------------- 제목
func _build_title() -> void:
	_full(title, root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_label("바람길", f_pen, 168))
	var s := _label("킥보드를 타고, 끝나지 않는 길로", f_b, 23)
	v.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	v.add_child(gap)
	var bs := VBoxContainer.new()
	bs.add_theme_constant_override("separation", 12)
	bs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bs.add_child(_btn("출발하기", func() -> void: start.emit(), true, 230, 24))
	bs.add_child(_btn("꾸미기", func() -> void: show_panel("dress"), false, 230))
	bs.add_child(_btn("설정", func() -> void: show_panel("settings"), false, 230))
	if not Game.is_phone() and not OS.has_feature("web"): bs.add_child(_btn("나가기", func() -> void: act.emit("quit"), false, 230))
	v.add_child(bs)
	title.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE)
	v.position.x += 92


# ---------------------------------------------------------------- 주행 화면
func _build_hud() -> void:
	_full(hud, root)
	var tl := VBoxContainer.new()
	tl.add_theme_constant_override("separation", 1)
	l_region = _label("벚꽃 마을", f_b, 25)
	l_info = _label("", f_r, 18)
	tl.add_child(l_region)
	tl.add_child(l_info)
	_at(tl, Control.PRESET_TOP_LEFT, Vector2(40, 30), hud)
	wish_box.add_theme_constant_override("separation", 6)
	wish_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(wish_box)
	wish_box.position = Vector2(40, 112)
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 14)
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nb := HBoxContainer.new()
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_theme_constant_override("separation", 6)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(26, 30)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func() -> void:
		IconButton.paint(ic, "note", Vector2(14, 26), 13, Color(0.16, 0.10, 0.22, 0.25))
		IconButton.paint(ic, "note", Vector2(14, 25), 13, Color("ffe48a")))
	nb.add_child(ic)
	l_notes = _label("0", f_b, 27)
	l_notes.custom_minimum_size.x = 48
	nb.add_child(l_notes)
	tr.add_child(nb)
	for x: Array in [["camera", "사진"], ["eye", "시점"], ["menu", "메뉴"]]: tr.add_child(_icon(x[0], 25.0, "" if _touch_mode else {"camera": "P", "eye": "C", "menu": "Esc"}[x[0]]))
	hud.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.offset_left -= 40
	tr.offset_right = -40
	tr.offset_top = 26
	var k := _icon("kick", 60.0 if _touch_mode else 40.0, "구르기" if _touch_mode else "Space", true)
	var h := _icon("hop", 42.0 if _touch_mode else 31.0, "폴짝" if _touch_mode else "W", true)
	var b := _icon("bell", 42.0 if _touch_mode else 31.0, "벨" if _touch_mode else "E", true)
	var S := 1.0 if _touch_mode else 0.70
	for q: Array in [[k, Vector2(-120, -128)], [h, Vector2(-262, -104)], [b, Vector2(-128, -276)]]:
		var c: IconButton = q[0]
		hud.add_child(c)
		c.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		var o: Vector2 = q[1] * S
		c.offset_left = o.x - c.radius
		c.offset_top = o.y - c.radius
		c.offset_right = o.x + c.radius
		c.offset_bottom = o.y + c.radius
	hint = _label("", f_b, 21)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -86
	hint.offset_bottom = -44
	hint.modulate.a = 0.0
	_full(banner, root)
	l_ban = _label("", f_pen, 104)
	l_sub = _label("", f_b, 22)
	for l: Label in [l_ban, l_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	l_ban.offset_top = -286
	l_ban.offset_bottom = -166
	l_sub.offset_top = -164
	l_sub.offset_bottom = -130
	banner.modulate.a = 0.0
	toast_l = _label("", f_b, 23, Color("fff3c0"))
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(toast_l)
	toast_l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_l.offset_top = 92
	toast_l.offset_bottom = 126
	toast_l.modulate.a = 0.0


func _icon(id: String, r: float, cap := "", strong := false) -> IconButton:
	var b := IconButton.new(id, r, cap, strong)
	b.font = f_b
	b.tapped.connect(func() -> void: act.emit(id))
	buttons.append(b)
	return b


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		for b in buttons:
			if b.hit(e.position) and open_panel == "":
				b.press()
				get_viewport().set_input_as_handled()
				return


func say_hint(t: String, sec := 5.0) -> void:
	hint.text = t
	var tw := hint.create_tween()
	tw.tween_property(hint, "modulate:a", 1.0, 0.6)
	tw.tween_interval(sec)
	tw.tween_property(hint, "modulate:a", 0.0, 1.0)


var _ban_tw: Tween
func region_banner(i: int) -> void:
	l_ban.text = Road.REGIONS[i].name
	l_sub.text = Road.REGIONS[i].sub
	if _ban_tw: _ban_tw.kill()
	banner.modulate.a = 0.0
	banner.position.y = 14
	_ban_tw = create_tween()
	_ban_tw.tween_property(banner, "modulate:a", 1.0, 1.4)
	_ban_tw.parallel().tween_property(banner, "position:y", 0.0, 1.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_ban_tw.tween_interval(2.6)
	_ban_tw.tween_property(banner, "modulate:a", 0.0, 1.6)


var _toast_tw: Tween
func toast(t: String) -> void:
	toast_l.text = t
	if _toast_tw: _toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_property(toast_l, "modulate:a", 1.0, 0.3)
	_toast_tw.tween_interval(2.4)
	_toast_tw.tween_property(toast_l, "modulate:a", 0.0, 0.8)


func pop(screen: Vector2, t: String, col := Color.WHITE, size := 30) -> void:
	var l := _label(t, f_pen, size, col)
	root.add_child(l)
	l.position = screen - l.get_minimum_size() * 0.5
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 62.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


func hearts(screen: Vector2) -> void:
	for i in 5:
		var h := TextureRect.new()
		h.texture = load("res://textures/heart.png")
		h.modulate = Color("ff8fa3")
		h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.size = Vector2.ONE * randf_range(18, 32)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.position = screen + Vector2(randf_range(-34, 34), randf_range(-10, 16))
		root.add_child(h)
		var tw := h.create_tween().set_parallel()
		tw.tween_property(h, "position", h.position + Vector2(randf_range(-30, 30), randf_range(-120, -70)), 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(h, "modulate:a", 0.0, 0.7).set_delay(0.8)
		tw.chain().tween_callback(h.queue_free)


func refresh() -> void:
	l_notes.text = str(int(Game.d.notes))
	for c in wish_box.get_children(): c.queue_free()
	for w: Dictionary in Game.d.wishes:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 9)
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(18, 22)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pr := clampf(w.p / w.n, 0.0, 1.0)
		dot.draw.connect(func() -> void:
			dot.draw_arc(Vector2(9, 12), 7.0, 0, TAU, 28, Color(1, 1, 1, 0.45), 2.4, true)
			if pr > 0.0: dot.draw_arc(Vector2(9, 12), 7.0, -PI / 2, -PI / 2 + TAU * pr, 28, Color("ffe07a"), 3.0, true))
		row.add_child(dot)
		row.add_child(_label(Game.wish_text(w), f_r, 17, Color(1, 1, 1, 0.94)))
		wish_box.add_child(row)


func info(region: String, text: String) -> void:
	l_region.text = region
	l_info.text = text


# ---------------------------------------------------------------- 패널
func close_panel() -> void:
	open_panel = ""
	shade.visible = false
	for c in panel_holder.get_children(): c.queue_free()
	title.visible = from_title
	hud.visible = not from_title
	banner.visible = true


func show_panel(id: String) -> void:
	for c in panel_holder.get_children(): c.queue_free()
	open_panel = id
	title.visible = false
	hud.visible = false
	banner.visible = false
	shade.visible = id != "dress"
	act.emit("panel_" + id)
	var p := PanelContainer.new()
	var st := _style(Color(1, 0.975, 0.93, 0.965), 30, Vector2(40, 32))
	st.shadow_color = Color(0.15, 0.08, 0.2, 0.22)
	st.shadow_size = 22
	p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	match id:
		"pause": _p_pause(v)
		"dress": _p_dress(v)
		"settings": _p_settings(v)
		"record": _p_record(v)
	panel_holder.add_child(p)
	if id == "dress":
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		p.offset_left -= 48
		p.offset_right = -48
	else: p.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.modulate.a = 0.0
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.18)


func _back() -> void:
	if from_title: close_panel()
	else: show_panel("pause")


func _head(v: VBoxContainer, t: String) -> void:
	v.add_child(_label(t, f_pen, 52, INK, false))


func _p_pause(v: VBoxContainer) -> void:
	_head(v, "잠깐 쉬어 가기")
	v.add_child(_btn("계속 달리기", func() -> void: act.emit("resume"), true, 300))
	v.add_child(_btn("꾸미기", func() -> void: show_panel("dress"), false, 300))
	v.add_child(_btn("여행 기록", func() -> void: show_panel("record"), false, 300))
	v.add_child(_btn("설정", func() -> void: show_panel("settings"), false, 300))
	v.add_child(_btn("처음 화면으로", func() -> void: act.emit("home"), false, 300))


func _p_dress(v: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	_head(h_wrap(h), "꾸미기")
	h.add_child(_spacer())
	h.add_child(_label("음표 %d" % Game.d.notes, f_b, 21, CORAL, false))
	v.add_child(h)
	for kind: String in ["scooter", "scarf"]:
		v.add_child(_label("킥보드·헬멧" if kind == "scooter" else "목도리", f_b, 19, INK, false))
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		var list := Game.SCOOTER if kind == "scooter" else Game.SCARF
		for i in list.size(): g.add_child(_swatch(kind, i, list[i]))
		v.add_child(g)
	v.add_child(_btn("좋아요", _back, true))


func h_wrap(h: HBoxContainer) -> VBoxContainer:
	var v := VBoxContainer.new()
	h.add_child(v)
	return v


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _swatch(kind: String, i: int, it: Dictionary) -> Button:
	var own: bool = (Game.d["own_" + kind] as Array).has(i)
	var on: bool = int(Game.d[kind]) == i
	var b := _btn("", func() -> void:
		if Game.buy(kind, i): show_panel("dress")
		else: toast("음표를 조금 더 모아 볼까요?"))
	b.custom_minimum_size = Vector2(122, 84)
	for s in ["normal", "hover", "pressed"]:
		var st := _style(Color.WHITE if s != "hover" else Color("fffaf2"), 20, Vector2(4, 4))
		st.set_border_width_all(3 if on else 1)
		st.border_color = CORAL if on else Color(INK, 0.14)
		b.add_theme_stylebox_override(s, st)
	b.draw.connect(func() -> void:
		var c := Vector2(b.size.x / 2, 30)
		b.draw_circle(c, 18, it.c, true, -1, true)
		b.draw_arc(c, 18, 0, TAU, 40, Color(INK, 0.18), 1.2, true)
		var t: String = it.name if own else "%s  %d" % [it.name, it.cost]
		b.draw_string(f_b, Vector2(0, 70), t, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 16, Color(INK, 1.0 if own else 0.62)))
	return b


func _row(v: VBoxContainer, t: String, c: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	var l := _label(t, f_b, 19, INK, false)
	l.custom_minimum_size.x = 104
	h.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	v.add_child(h)


func _slider(key: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Game.d[key]
	s.custom_minimum_size = Vector2(380, 40)
	var bar := _style(Color(INK, 0.16), 5, Vector2(0, 5))
	var fill := _style(CORAL, 5, Vector2(0, 5))
	s.add_theme_stylebox_override("slider", bar)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var img := GradientTexture2D.new()
	img.width = 28
	img.height = 28
	img.fill = GradientTexture2D.FILL_RADIAL
	img.fill_from = Vector2(0.5, 0.5)
	img.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.84, 0.94])
	gr.colors = PackedColorArray([Color("d95f49"), Color("d95f49"), Color(0.85, 0.37, 0.29, 0.0)])
	img.gradient = gr
	for k in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(k, img)
	s.value_changed.connect(func(x: float) -> void:
		Game.d[key] = x
		act.emit("volume"))
	return s


func _choice(opts: Array, cur: int, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for i in opts.size():
		var b := _btn(opts[i], func() -> void: cb.call(i), i == cur, 0, 17)
		for s in ["normal", "hover", "pressed"]:
			var st: StyleBoxFlat = b.get_theme_stylebox(s).duplicate()
			st.content_margin_left = 10
			st.content_margin_right = 10
			st.set_corner_radius_all(18)
			if i != cur:
				st.bg_color = Color.WHITE
				st.set_border_width_all(1)
				st.border_color = Color(INK, 0.14)
			b.add_theme_stylebox_override(s, st)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


func _p_settings(v: VBoxContainer) -> void:
	_head(v, "설정")
	_row(v, "음악", _slider("music"))
	_row(v, "소리", _slider("sfx"))
	var set_v := func(k: String, x: Variant) -> void:
		Game.d[k] = x
		Game.mark()
		act.emit("apply")
		show_panel("settings")
	_row(v, "하루", _choice(["흐르게", "한낮", "노을", "한밤"], Game.d.time, func(i: int) -> void: set_v.call("time", i)))
	_row(v, "화면 품질", _choice(["가볍게", "보통", "예쁘게"], Game.d.quality, func(i: int) -> void: set_v.call("quality", i)))
	_row(v, "자동 주행", _choice(["직접 몰기", "구경만 하기"], int(Game.d.auto), func(i: int) -> void: set_v.call("auto", i == 1)))
	v.add_child(_btn("돌아가기", _back, true))


func _p_record(v: VBoxContainer) -> void:
	_head(v, "여행 기록")
	var km := func(m: float) -> String: return "%.1f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % int(m)
	for x: Array in [["지금까지 달린 길", km.call(Game.d.dist)], ["한 번에 가장 멀리", km.call(Game.d.best)], ["모은 음표", "%d개" % Game.d.notes_total], ["완성한 멜로디", "%d번" % Game.d.melody], ["인사한 고양이", "%d마리" % Game.d.cats], ["지나온 바람 고리", "%d개" % Game.d.rings], ["남긴 사진", "%d장" % Game.d.photos], ["다녀온 풍경", "%d / %d" % [(Game.d.seen as Array).size(), Road.REGIONS.size()]], ["이룬 작은 소원", "%d개" % Game.d.wish_done]]:
		var h := HBoxContainer.new()
		h.custom_minimum_size.x = 400
		h.add_child(_label(x[0], f_r, 19, Color(INK, 0.85), false))
		h.add_child(_spacer())
		h.add_child(_label(x[1], f_b, 19, INK, false))
		v.add_child(h)
	v.add_child(_btn("돌아가기", _back, true))


# ---------------------------------------------------------------- 사진
func _build_photo() -> void:
	_full(photo, root)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x: Array in [["filter", 32.0, "색감"], ["shot", 46.0, "찍기"], ["back", 32.0, "닫기"]]:
		var b := _icon(x[0], x[1], x[2], true)
		if x[0] == "shot": b.icon = "camera"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	photo.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	h.offset_top -= 44
	h.offset_bottom -= 44
	l_filter = _label("끌어서 돌리고, 휠이나 두 손가락으로 당겨 보세요", f_b, 19)
	l_filter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	photo.add_child(l_filter)
	l_filter.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l_filter.offset_top = 34
	l_filter.offset_bottom = 64


func next_filter() -> void:
	filter_mode = (filter_mode + 1) % 4
	set_filter(filter_mode)
	l_filter.text = ["있는 그대로", "오래된 필름", "옅은 추억", "흑백"][filter_mode]


func set_filter(m: int) -> void:
	(post.material as ShaderMaterial).set_shader_parameter("mode", m)


func flash() -> void:
	var c := ColorRect.new()
	c.color = Color(1, 1, 1, 0.85)
	_full(c, root)
	var tw := c.create_tween()
	tw.tween_property(c, "color:a", 0.0, 0.45)
	tw.tween_callback(c.queue_free)
