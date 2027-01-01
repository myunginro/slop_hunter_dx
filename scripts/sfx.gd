class_name Sfx
extends Node
## Every sound is synthesised at startup.

const RATE := 22050
static var inst: Sfx
var _bank := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i := 0


func _ready() -> void:
	inst = self
	# [seconds, start Hz, end Hz, noise, squareness, volume]
	var defs := {
		swing = [.12, 300, 120, .8, 0.0, .25], pistol = [.2, 900, 90, .5, .7, .6], shotgun = [.4, 170, 45, .85, .3, .9],
		disc = [.18, 700, 1300, .1, .3, .35], ping = [.08, 1800, 1500, 0.0, .2, .3], hit = [.07, 700, 300, .3, 1.0, .35],
		smash = [.3, 1200, 80, .4, .9, .8], boom = [.8, 110, 28, .9, 0.0, 1.0], dig = [.1, 180, 90, .8, 0.0, .5],
		crack = [.22, 140, 60, .9, 0.0, .6], place = [.09, 260, 180, .3, .4, .5], take = [.16, 700, 1100, 0.0, .8, .25],
		deny = [.16, 180, 140, 0.0, 1.0, .25], die = [.25, 420, 70, .4, .8, .35], hurt = [.2, 220, 90, .3, .8, .5],
		crate = [.35, 150, 420, .45, .6, .5],
		zap = [.13, 1500, 250, .05, 1.0, .4], modem = [.7, 1100, 2300, .55, 1.0, .6], clack = [.05, 1500, 700, .7, .6, .35], water = [.09, 900, 1400, .8, 0.0, .15],
		rocket = [.5, 240, 70, .8, 0.0, .6], rail = [.55, 2200, 90, .15, .8, .6], bfg = [1.0, 60, 420, .1, .9, .6], chord = [.4, 330, 325, .05, 1.0, .4],
		sentry = [.07, 800, 200, .5, .7, .35], chug = [.13, 75, 50, .55, .6, .4], alarm = [1.0, 330, 520, 0.0, 1.0, .45],
		done = [.6, 520, 1040, 0.0, .7, .35], fuse = [.12, 1300, 1500, 0.0, 1.0, .3], power = [.5, 60, 240, 0.0, .9, .4],
		down = [.6, 240, 40, 0.0, .9, .4], dash = [.15, 200, 700, .7, 0.0, .3],
	}
	for k: String in defs:
		_bank[k] = _synth(defs[k])
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 80.0
		add_child(p)
		_p3.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6
		add_child(p)
		_p2.append(p)


static func at(sound: String, pos: Vector3, pitch := 1.0) -> void:
	inst._i += 1
	var p := inst._p3[inst._i % inst._p3.size()]
	p.stream = inst._bank[sound]
	p.global_position = pos
	p.pitch_scale = pitch * randf_range(.93, 1.07)
	p.play()


static func ui(sound: String, pitch := 1.0) -> void:
	inst._i += 1
	var p := inst._p2[inst._i % inst._p2.size()]
	p.stream = inst._bank[sound]
	p.pitch_scale = pitch
	p.play()


func _synth(d: Array) -> AudioStreamWAV:
	var n := int(d[0] * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / n
		phase += lerpf(d[1], d[2], t) / RATE
		var s := sin(phase * TAU)
		s = lerpf(s, signf(s) * .6, d[4])
		low = lerpf(low, randf_range(-1, 1), .35)
		s = lerpf(s, low * 1.6, d[3]) * pow(1.0 - t, 1.8) * d[5]
		bytes.encode_s16(i * 2, int(clampf(s, -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
