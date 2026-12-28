extends RefCounted
## Efeitos sonoros sintetizados em código (sem assets externos).
## Gera AudioStreamWAV 16-bit de forma determinística e guarda em cache.
## Também sintetiza os loops de ambiência noturna e de tensão usados como
## fallback quando os arquivos CC0 de assets/audio/ não estão disponíveis.

const RATE := 22050

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	var s := _generate(kind)
	_cache[kind] = s
	return s

static func ambient_stream() -> AudioStreamWAV:
	return stream("ambient")

static func tension_stream() -> AudioStreamWAV:
	return stream("tension")

static func _noise(i: int) -> float:
	var x := sin(float(i) * 12.9898) * 43758.5453
	return (x - floor(x)) * 2.0 - 1.0

static func _lhash(i: int, seed_v: int) -> float:
	var x := sin(float(i) * 12.9898 + float(seed_v) * 78.233) * 43758.5453
	return x - floor(x)

## Ruído de valor suave e periódico (x em ciclos; o índice inteiro dá a volta
## em `period`), ideal para loops sem emenda.
static func _loop_noise(x: float, period: int, seed_v: int) -> float:
	var i := floori(x)
	var f := x - float(i)
	f = f * f * (3.0 - 2.0 * f)
	var i0 := posmod(i, period)
	var i1 := posmod(i + 1, period)
	var a := _lhash(posmod(i0 + seed_v * 131, period), seed_v)
	var b := _lhash(posmod(i1 + seed_v * 131, period), seed_v)
	return lerpf(a, b, f)

static func _generate_ambient() -> AudioStreamWAV:
	# 6 s em estéreo: vento (ruído periódico em oitavas), grilos e zumbido
	# urbano distante. Todas as fases completam um número inteiro de ciclos no
	# loop, então a emenda é imperceptível.
	var dur := 6.0
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 4)
	for i in n:
		var t := float(i) / RATE
		var u := float(i) / float(n)
		var ph := TAU * u
		var w := 0.0
		w += _loop_noise(u * 6.0, 6, 3) * 0.50
		w += _loop_noise(u * 12.0, 12, 5) * 0.27
		w += _loop_noise(u * 24.0, 24, 7) * 0.15
		w += _loop_noise(u * 48.0, 48, 9) * 0.08
		w = (w - 0.5) * 2.0
		var w2 := (_loop_noise(u * 10.0, 10, 13) - 0.5) * 2.0
		var swell_l := 0.62 + 0.38 * sin(ph - 1.1)
		var swell_r := 0.62 + 0.38 * sin(ph - 0.55)
		var wind_l := (w * 0.8 + w2 * 0.35) * swell_l * 0.17
		var wind_r := (w * 0.75 - w2 * 0.35) * swell_r * 0.17
		var hum := sin(TAU * 50.0 * t) * 0.022 + sin(TAU * 100.5 * t + 0.6) * 0.012
		var pulse_l := pow(maxf(0.0, sin(ph * 9.0)), 8.0)
		var pulse_r := pow(maxf(0.0, sin(ph * 11.0 + 1.3)), 8.0)
		var cricket_l := sin(TAU * 4200.0 * t) * pulse_l * 0.055
		var cricket_r := sin(TAU * 4530.0 * t) * pulse_r * 0.05
		var cricket_mid := sin(TAU * 3900.0 * t) * pow(maxf(0.0, sin(ph * 7.0 + 2.4)), 10.0) * 0.028
		var vl := wind_l + hum + cricket_l + cricket_mid
		var vr := wind_r + hum + cricket_r + cricket_mid * 0.8
		data.encode_s16(i * 4, int(clampf(vl, -1.0, 1.0) * 26000.0))
		data.encode_s16(i * 4 + 2, int(clampf(vr, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = true
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s

static func _generate_tension() -> AudioStreamWAV:
	# 4 s em estéreo: drone grave pulsante com batidas abafadas, para quando o
	# vigia está perto. Também fecha o loop sem emenda.
	var dur := 4.0
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 4)
	for i in n:
		var t := float(i) / RATE
		var u := float(i) / float(n)
		var ph := TAU * u
		var drone := 0.38 * sin(TAU * 55.0 * t) + 0.34 * sin(TAU * 55.5 * t) + 0.18 * sin(TAU * 110.0 * t + 0.4)
		var throb := 0.55 + 0.45 * sin(ph * 2.0 - 1.2)
		var beat_l := pow(maxf(0.0, sin(ph * 8.0)), 9.0)
		var beat_r := pow(maxf(0.0, sin(ph * 8.0 - 0.12)), 9.0)
		var noise_l := (_loop_noise(u * 8.0, 8, 21) - 0.5) * 2.0 * (0.5 + 0.5 * sin(ph * 2.0 + 0.5))
		var noise_r := (_loop_noise(u * 8.0, 8, 23) - 0.5) * 2.0 * (0.5 + 0.5 * sin(ph * 2.0 + 0.9))
		var vl := drone * throb * 0.36 + beat_l * sin(TAU * 80.0 * t) * 0.16 + noise_l * 0.05 + sin(TAU * 233.25 * t) * 0.015
		var vr := drone * throb * 0.36 + beat_r * sin(TAU * 80.0 * t) * 0.16 + noise_r * 0.05 + sin(TAU * 233.25 * t + 1.1) * 0.015
		data.encode_s16(i * 4, int(clampf(vl, -1.0, 1.0) * 26000.0))
		data.encode_s16(i * 4 + 2, int(clampf(vr, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = true
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s

static func _generate(kind: String) -> AudioStreamWAV:
	match kind:
		"ambient":
			return _generate_ambient()
		"tension":
			return _generate_tension()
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
