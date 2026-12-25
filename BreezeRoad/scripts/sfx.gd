class_name Sfx
extends Node
## 음악과 소리. 낮·밤 음악, 바람·파도·새·풀벌레가 풍경과 시간에 따라 섞인다.

const SCALE := [0, 2, 4, 7, 9, 12, 14, 16]
var loops := {}
var shots := {}
var _i := 0
var pool: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for n: String in ["Music", "Sfx"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	for n: String in ["music_day", "music_night", "wind", "waves", "crickets", "birds", "roll"]:
		var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n)
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = "Music" if n.begins_with("music") else "Sfx"
		p.volume_linear = 0.0
		add_child(p)
		p.play()
		loops[n] = p
	for n: String in ["note", "bell", "kick", "hop", "land", "ring", "wish", "shutter", "ui", "meow", "flutter"]: shots[n] = load("res://audio/%s.wav" % n)
	for j in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		pool.append(p)
	volumes()


func volumes() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), Game.d.music)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Sfx"), Game.d.sfx)


func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	var p := pool[_i]
	_i = (_i + 1) % pool.size()
	p.stream = shots[n]
	p.volume_linear = vol
	p.pitch_scale = pitch
	p.play()


func note(i: int) -> void:
	play("note", 0.62, pow(2.0, SCALE[clampi(i, 0, 7)] / 12.0))


func mix(delta: float, night: float, speed: float, air: bool, u: float) -> void:
	var coast := Road.region_weight(u, 1)
	var snow := Road.region_weight(u, 4)
	var f := 1.0 - exp(-delta * 1.6)
	var tgt := {
		"music_day": sqrt(1.0 - night) * 0.62, "music_night": sqrt(night) * 0.62,
		"wind": 0.10 + speed * 0.030, "waves": coast * 0.50, "crickets": night * (1.0 - snow) * 0.16,
		"birds": (1.0 - night) * (1.0 - snow * 0.8) * 0.26}
	for k: String in tgt: loops[k].volume_linear = lerpf(loops[k].volume_linear, tgt[k], f)
	loops.roll.volume_linear = lerpf(loops.roll.volume_linear, 0.0 if air else clampf(speed / 12.0, 0.0, 1.0) * 0.30, 1.0 - exp(-delta * 12.0))
	loops.roll.pitch_scale = 0.65 + speed * 0.055
