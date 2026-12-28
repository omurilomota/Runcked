extends RefCounted
## Efeitos sonoros sintetizados em código (sem assets externos).
## Gera AudioStreamWAV 16-bit mono de forma determinística e guarda em cache.

const RATE := 22050

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	var s := _generate(kind)
	_cache[kind] = s
	return s

static func _noise(i: int) -> float:
	var x := sin(float(i) * 12.9898) * 43758.5453
	return (x - floor(x)) * 2.0 - 1.0

static func _generate(kind: String) -> AudioStreamWAV:
	var dur := 0.25
	match kind:
		"step": dur = 0.09
		"bottle_break": dur = 0.42
		"door": dur = 0.28
		"door_force": dur = 0.45
		"alarm": dur = 1.4
		"hit": dur = 0.2
		"pickup": dur = 0.16
		"throw": dur = 0.16
		"capture": dur = 0.55
		"escape": dur = 0.6
		"win": dur = 1.1
		"lose": dur = 1.1
		"stun": dur = 0.3
		"ui": dur = 0.07
		"throw_fly": dur = 0.12
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match kind:
			"step":
				v = _noise(i) * exp(-t * 55.0) * 0.55 + sin(TAU * 85.0 * t) * exp(-t * 40.0) * 0.3
			"bottle_break":
				v = _noise(i) * exp(-t * 16.0) * 0.75 + sin(TAU * 2300.0 * t) * exp(-t * 35.0) * 0.25 + sin(TAU * 3900.0 * t) * exp(-t * 60.0) * 0.15
			"door":
				v = _noise(i) * exp(-t * 20.0) * 0.35 + sin(TAU * (120.0 - 60.0 * t) * t) * exp(-t * 18.0) * 0.45
			"door_force":
				v = _noise(i) * exp(-t * 10.0) * 0.6 + sin(TAU * (170.0 - 180.0 * t) * t) * exp(-t * 12.0) * 0.5
			"alarm":
				var f := 740.0 if int(t * 5.0) % 2 == 0 else 990.0
				v = sin(TAU * f * t) * 0.32 * (0.55 + 0.45 * sin(TAU * 5.0 * t)) * minf(1.0, t * 30.0) * minf(1.0, (dur - t) * 8.0)
			"hit":
				v = sin(TAU * (150.0 - 250.0 * t) * t) * exp(-t * 22.0) * 0.8 + _noise(i) * exp(-t * 45.0) * 0.3
			"pickup":
				v = sin(TAU * (880.0 + 2600.0 * t) * t) * exp(-t * 18.0) * 0.45
			"throw":
				v = _noise(i) * sin(PI * t / dur) * 0.35
			"throw_fly":
				v = _noise(i) * sin(PI * t / dur) * 0.28
			"capture":
				v = sin(TAU * (230.0 - 260.0 * t) * t) * exp(-t * 5.0) * 0.55 + _noise(i) * exp(-t * 25.0) * 0.2
			"escape":
				var f2 := 523.25 if t < 0.2 else (659.25 if t < 0.4 else 783.99)
				v = sin(TAU * f2 * t) * 0.42 * exp(-fmod(t, 0.2) * 6.0)
			"win":
				var fr := [523.25, 659.25, 783.99, 1046.5]
				for k in fr.size():
					var st: float = k * 0.12
					if t >= st:
						v += sin(TAU * fr[k] * (t - st)) * 0.22 * exp(-(t - st) * 2.6)
			"lose":
				var fl := [440.0, 349.23, 293.66, 220.0]
				for k in fl.size():
					var st2: float = k * 0.14
					if t >= st2:
						v += sin(TAU * fl[k] * (t - st2)) * 0.24 * exp(-(t - st2) * 2.2)
			"stun":
				v = sin(TAU * 1400.0 * t) * exp(-t * 14.0) * 0.3 + sin(TAU * 1900.0 * t) * exp(-t * 20.0) * 0.2
			"ui":
				v = sin(TAU * 600.0 * t) * exp(-t * 40.0) * 0.35
		# Envelope geral para evitar cliques
		v *= minf(1.0, t * 400.0) * minf(1.0, (dur - t) * 250.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
