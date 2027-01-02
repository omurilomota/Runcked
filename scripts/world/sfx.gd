extends RefCounted
## Biblioteca de efeitos sonoros baseada em gravações CC0 em assets/audio/sfx/.
## Cada "kind" é uma família com 1–5 variações; stream(kind) sorteia uma
## variação e guarda o stream em cache. O SfxPlayer aplica jitter de pitch e
## volume. Se um arquivo não existir (ou o import não estiver disponível), os
## geradores sintetizados originais abaixo assumem como fallback.
##
## Também fornece os loops de ambiência (cidade + grilos CC0), tensão e
## batimento cardíaco sintetizado usados pelo SfxPlayer.

const RATE := 22050

const SFX_ROOT := "res://assets/audio/sfx/"
const AMBIENT_PATH := "res://assets/audio/amb_city.ogg"
const CRICKETS_PATH := "res://assets/audio/amb_crickets.mp3"
const TENSION_PATH := "res://assets/audio/tense_suspense.ogg"

const STEP_SURFACES := ["asphalt", "concrete", "dirt", "grass"]
const PITCH_JITTER := 0.04
const VOLUME_JITTER_DB := 1.0

## Registro de famílias: kind -> variações (relativas a SFX_ROOT).
const FAMILIES := {
	# Pisadas por superfície (Kenney Impact Sounds, OGA GboxMikeFozzy, OGA TinyWorlds).
	"step_asphalt": [
		"steps/asphalt_01.ogg", "steps/asphalt_02.ogg",
		"steps/asphalt_03.ogg", "steps/asphalt_04.ogg",
	],
	"step_concrete": [
		"steps/concrete_01.ogg", "steps/concrete_02.ogg",
		"steps/concrete_03.ogg", "steps/concrete_04.ogg",
	],
	"step_dirt": [
		"steps/dirt_01.ogg", "steps/dirt_02.ogg",
		"steps/dirt_03.ogg", "steps/dirt_04.ogg",
	],
	"step_grass": [
		"steps/grass_01.ogg", "steps/grass_02.ogg",
		"steps/grass_03.ogg", "steps/grass_04.ogg",
	],
	# Portas e portões.
	"door_open": ["doors/door_open_01.ogg", "doors/door_open_02.ogg"],
	"door_close": [
		"doors/door_close_01.ogg", "doors/door_close_02.ogg",
		"doors/door_close_03.ogg", "doors/door_close_04.ogg",
	],
	"door_lock": ["doors/door_lock_01.ogg", "doors/door_lock_02.ogg"],
	"door_locked": [
		"doors/door_locked_01.ogg", "doors/door_locked_02.ogg",
		"doors/door_locked_03.ogg",
	],
	"door_force": [
		"doors/door_force_01.ogg", "doors/door_force_02.ogg",
		"doors/door_force_03.ogg",
	],
	"gate_unlock": ["doors/gate_unlock_01.ogg", "doors/gate_unlock_02.ogg"],
	"gate_open": [
		"doors/gate_open_01.ogg", "doors/gate_open_02.ogg",
		"doors/gate_open_03.ogg",
	],
	"gate_close": [
		"doors/gate_close_01.ogg", "doors/gate_close_02.ogg",
		"doors/gate_close_03.ogg",
	],
	# Rotas de fuga.
	"fence_cut": ["routes/fence_cut_01.mp3", "routes/fence_cut_02.mp3"],
	"drain_pry": [
		"routes/drain_pry_01.ogg", "routes/drain_pry_02.ogg",
		"routes/drain_pry_03.ogg",
	],
	# Itens e arremesso.
	"pickup_key": [
		"items/pickup_key_01.ogg", "items/pickup_key_02.ogg",
		"items/pickup_key_03.ogg",
	],
	"pickup_crowbar": [
		"items/pickup_crowbar_01.ogg", "items/pickup_crowbar_02.ogg",
		"items/pickup_crowbar_03.ogg",
	],
	"pickup_cutter": [
		"items/pickup_cutter_01.ogg", "items/pickup_cutter_02.ogg",
		"items/pickup_cutter_03.ogg",
	],
	"pickup_bottle": [
		"items/pickup_bottle_01.ogg", "items/pickup_bottle_02.ogg",
		"items/pickup_bottle_03.ogg",
	],
	"throw": ["items/throw_01.ogg", "items/throw_02.ogg", "items/throw_03.ogg"],
	"bottle_break": [
		"items/bottle_break_01.ogg", "items/bottle_break_02.ogg",
		"items/bottle_break_03.ogg",
	],
	# Vigia/caçador.
	"alert": ["hunter/alert_01.ogg", "hunter/alert_02.ogg", "hunter/alert_03.ogg"],
	"capture": [
		"hunter/capture_01.ogg", "hunter/capture_02.ogg", "hunter/capture_03.ogg",
	],
	"stun": ["hunter/stun_01.ogg", "hunter/stun_02.ogg", "hunter/stun_03.ogg"],
	# Jogador.
	"jump": ["player/jump_01.ogg", "player/jump_02.ogg", "player/jump_03.ogg"],
	"land": ["player/land_01.ogg", "player/land_02.ogg", "player/land_03.ogg"],
	# Interface.
	"ui_hover": ["ui/hover_01.ogg", "ui/hover_02.ogg", "ui/hover_03.ogg"],
	"ui_click": ["ui/click_01.ogg", "ui/click_02.ogg", "ui/click_03.ogg"],
	"ui_error": ["ui/error_01.ogg", "ui/error_02.ogg", "ui/error_03.ogg"],
	# Stingers de fim de partida / alarme.
	"escape": ["stingers/escape_01.ogg", "stingers/escape_02.ogg"],
	"win": ["stingers/win_01.ogg", "stingers/win_02.ogg"],
	"lose": ["stingers/lose_01.ogg", "stingers/lose_02.ogg"],
	"alarm": ["stingers/alarm_01.ogg", "stingers/alarm_02.wav"],
}

## Apelidos legados mantidos para compatibilidade com game_view.gd e com a
## nomenclatura da v2 sintetizada.
const ALIASES := {
	"step": "step_asphalt",
	"step_2": "step_concrete",
	"step_3": "step_dirt",
	"door": "door_open",
	"pickup": "pickup_key",
	"throw_fly": "throw",
	"hit": "capture",
	"ui": "ui_click",
}

## Mapeia famílias para os kinds sintetizados originais (fallback).
const FALLBACK_KIND := {
	"step_asphalt": "step",
	"step_concrete": "step_2",
	"step_dirt": "step_3",
	"step_grass": "step",
	"door_open": "door",
	"door_close": "door",
	"door_lock": "door",
	"door_locked": "door",
	"door_force": "door_force",
	"gate_unlock": "ui",
	"gate_open": "door",
	"gate_close": "door",
	"fence_cut": "hit",
	"drain_pry": "door_force",
	"pickup_key": "pickup",
	"pickup_crowbar": "pickup",
	"pickup_cutter": "pickup",
	"pickup_bottle": "pickup",
	"pickup_card": "pickup_key",
	"pickup_shovel": "pickup_crowbar",
	"throw": "throw",
	"bottle_break": "bottle_break",
	"alert": "alert",
	"capture": "capture",
	"stun": "stun",
	"jump": "jump",
	"land": "land",
	"ui_hover": "ui_hover",
	"ui_click": "ui",
	"ui_error": "ui",
	"escape": "escape",
	"win": "win",
	"lose": "lose",
	"alarm": "alarm",
}

static var _cache: Dictionary = {}
static var _synth_cache: Dictionary = {}
static var _last_pick: Dictionary = {}
static var _loops: Dictionary = {}

static func families() -> Array:
	return FAMILIES.keys()

static func resolve_kind(kind: String) -> String:
	if ALIASES.has(kind):
		return ALIASES[kind]
	return kind

static func has_family(kind: String) -> bool:
	return FAMILIES.has(resolve_kind(kind))

## Lista de arquivos (relativos a SFX_ROOT) de uma família.
static func variants(kind: String) -> Array:
	return FAMILIES.get(resolve_kind(kind), [])

static func step_kind(surface: String) -> String:
	if STEP_SURFACES.has(surface):
		return "step_" + surface
	return "step_asphalt"

## Sorteia uma variação da família, evitando repetir a mesma em sequência.
static func pick(kind: String) -> AudioStream:
	var family := resolve_kind(kind)
	if not FAMILIES.has(family):
		return stream(kind)
	var list: Array = FAMILIES[family]
	var n := list.size()
	if n <= 0:
		return _fallback(family)
	var idx := randi() % n
	if n > 1 and int(_last_pick.get(family, -1)) == idx:
		idx = (idx + 1) % n
	_last_pick[family] = idx
	var sample := _load_sample(SFX_ROOT + str(list[idx]))
	if sample == null:
		return _fallback(family)
	return sample

## Compatibilidade: qualquer kind (família, apelido legado ou loop) devolve um
## AudioStream. Variações são sorteadas; o jitter fica a cargo do SfxPlayer.
static func stream(kind: String) -> AudioStream:
	match kind:
		"ambient":
			return ambient_stream()
		"tension":
			return tension_stream()
		"heartbeat":
			return heartbeat_stream()
	var family := resolve_kind(kind)
	if not FAMILIES.has(family):
		return _fallback(kind)
	return pick(family)

static func ambient_stream() -> AudioStream:
	return _loop_stream(AMBIENT_PATH, "ambient")

static func tension_stream() -> AudioStream:
	return _loop_stream(TENSION_PATH, "tension")

## Grilos CC0; devolve null se o arquivo não existir (o SfxPlayer usa só o
## loop procedural nesse caso).
static func crickets_stream() -> AudioStream:
	if not _source_exists(CRICKETS_PATH):
		return null
	return _loop_stream(CRICKETS_PATH, "")

## Mantido sintetizado (lub-dub grave): o SfxPlayer acelera o pitch conforme o
## vigia se aproxima. Produzido uma única vez e reutilizado.
static func heartbeat_stream() -> AudioStream:
	return _fallback("heartbeat")

static func _source_exists(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	return FileAccess.file_exists(ProjectSettings.globalize_path(res_path))

static func _load_sample(res_path: String) -> AudioStream:
	if _cache.has(res_path):
		return _cache[res_path]
	var s: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			s = loaded
	if s == null and FileAccess.file_exists(ProjectSettings.globalize_path(res_path)):
		var abs_path := ProjectSettings.globalize_path(res_path)
		if res_path.ends_with(".ogg"):
			s = AudioStreamOggVorbis.load_from_file(abs_path)
		elif res_path.ends_with(".mp3"):
			s = AudioStreamMP3.load_from_file(abs_path)
		elif res_path.ends_with(".wav"):
			s = AudioStreamWAV.load_from_file(abs_path)
	if s != null:
		_cache[res_path] = s
	return s

static func _loop_stream(path: String, fallback_kind: String) -> AudioStream:
	if _loops.has(path):
		return _loops[path]
	var s := _load_sample(path)
	if s == null and not fallback_kind.is_empty():
		s = _fallback(fallback_kind)
	if s == null:
		return null
	_enable_loop(s)
	_loops[path] = s
	return s

static func _enable_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bytes_per_frame := 4 if s.stereo else 2
		if s.loop_end <= 0 and bytes_per_frame > 0:
			s.loop_end = s.data.size() / bytes_per_frame

static func _fallback(kind: String) -> AudioStream:
	if _synth_cache.has(kind):
		return _synth_cache[kind]
	var synth_kind: String = FALLBACK_KIND.get(kind, kind)
	var s := _generate(synth_kind)
	_synth_cache[kind] = s
	return s

static func _noise(i: int) -> float:
	var x := sin(float(i) * 12.9898) * 43758.5453
	return (x - floor(x)) * 2.0 - 1.0

static func _lhash(i: int, seed_v: int) -> float:
	var x := sin(float(i) * 12.9898 + float(seed_v) * 78.233) * 43758.5453
	return x - floor(x)

## Limitador suave: arredonda picos em vez de cortá-los, evitando estouro
## (clipping) quando camadas de ruído e tons se somam.
static func _soft_clip(v: float) -> float:
	return tanh(v)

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

static func _generate_heartbeat() -> AudioStreamWAV:
	# Loop de 0,78 s: "lub-dub" grave seguido de silêncio até o fim do ciclo,
	# então a emenda é imperceptível. O SfxPlayer altera pitch_scale para
	# acelerar o ritmo (0,89 s a 0,52 s por ciclo) e volume conforme o vigia.
	var dur := 0.78
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for b in 2:
			var bt := t if b == 0 else t - 0.165
			if bt < 0.0 or bt > 0.32:
				continue
			var f0 := 62.0 if b == 0 else 74.0
			var slope := -95.0 if b == 0 else -110.0
			var decay := 25.0 if b == 0 else 33.0
			var amp := 0.8 if b == 0 else 0.62
			var ph := TAU * (f0 * bt + 0.5 * slope * bt * bt)
			var env := minf(1.0, bt * 75.0) * exp(-bt * decay)
			# Harmônicos acima do fundamental dão corpo audível em alto-falantes
			# pequenos, que quase não reproduzem os 50-70 Hz da batida.
			v += (sin(ph) + 0.42 * sin(2.0 * ph) + 0.16 * sin(3.0 * ph)) * env * amp
		var raw := _lhash(i, 77) * 2.0 - 1.0
		lp += (raw - lp) * 0.18
		var thud := 0.0
		if t < 0.32:
			thud = minf(1.0, t * 60.0) * exp(-t * 48.0)
		var dt := t - 0.165
		if dt >= 0.0 and dt < 0.32:
			thud += 0.7 * minf(1.0, dt * 80.0) * exp(-dt * 62.0)
		v += lp * thud * 0.6
		v = _soft_clip(v)
		data.encode_s16(i * 2, int(v * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s

static func _generate_step(variant: int) -> AudioStreamWAV:
	# Três pisadas com timbre e altura diferentes (tênis, terra, salto): a
	# variação evita o efeito metralhadora ao andar ou correr.
	var dur := 0.12
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var thump_f: float = [84.0, 70.0, 97.0][variant]
	var thump_amp: float = [0.56, 0.64, 0.5][variant]
	var noise_amp: float = [0.34, 0.42, 0.28][variant]
	var noise_decay: float = [62.0, 52.0, 72.0][variant]
	var body_f: float = [118.0, 96.0, 134.0][variant]
	var seed_v := 31 + variant * 7
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		# Frequência do baque cai exponencialmente (84 Hz -> ~25 Hz).
		var ph := TAU * thump_f * (1.0 - exp(-t * 10.0)) / 10.0
		var env := minf(1.0, t * 900.0) * exp(-t * 34.0)
		var raw := _lhash(i, seed_v) * 2.0 - 1.0
		lp += (raw - lp) * 0.38
		var nenv := minf(1.0, t * 600.0) * exp(-t * noise_decay)
		var v := sin(ph) * thump_amp * env + sin(TAU * body_f * t) * 0.16 * env
		v += lp * nenv * noise_amp
		v *= minf(1.0, (dur - t) * 240.0)
		v = _soft_clip(v)
		data.encode_s16(i * 2, int(v * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

static func _generate_alert() -> AudioStreamWAV:
	# Sting curto de duas notas ascendentes (Si5 -> Mi6) com corpo grave no
	# ataque: o vigia percebeu algo. Distinto do alarme longo do portão.
	var dur := 0.46
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var freqs := [987.77, 1318.51]
	var starts := [0.0, 0.13]
	var amps := [0.44, 0.58]
	var decays := [13.0, 6.2]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in 2:
			var bt: float = t - float(starts[k])
			if bt < 0.0:
				continue
			var env := minf(1.0, bt * 340.0) * exp(-bt * float(decays[k]))
			var ph := TAU * float(freqs[k]) * bt
			v += (sin(ph) * 0.78 + sin(2.0 * ph) * 0.22 + sin(3.0 * ph) * 0.08) * env * float(amps[k])
		if t < 0.14:
			v += sin(TAU * 155.0 * t) * exp(-t * 32.0) * minf(1.0, t * 180.0) * 0.26
		v *= minf(1.0, (dur - t) * 220.0)
		v = _soft_clip(v)
		data.encode_s16(i * 2, int(v * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

static func _generate_oneshot(kind: String) -> AudioStreamWAV:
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
		"ui_hover": dur = 0.055
		"throw_fly": dur = 0.12
		"jump": dur = 0.17
		"land": dur = 0.24
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var sweep_ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := clampf(t / dur, 0.0, 1.0)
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
			"ui_hover":
				v = (sin(TAU * 1175.0 * t) + 0.32 * sin(TAU * 2350.0 * t)) * minf(1.0, t * 900.0) * exp(-t * 62.0) * 0.26
			"jump":
				# Sopro curto com subida de tom: impulso do salto.
				lp += (_lhash(i, 41) * 2.0 - 1.0 - lp) * 0.34
				sweep_ph += TAU * lerpf(250.0, 560.0, u) / RATE
				var jenv := pow(sin(PI * u), 1.25)
				v = lp * jenv * 0.36 + sin(sweep_ph) * jenv * 0.16
			"land":
				# Impacto grave com peso: baque de 118 Hz caindo + poeira seca.
				sweep_ph += TAU * 118.0 * exp(-t * 8.0) / RATE
				var lenv := minf(1.0, t * 300.0) * exp(-t * 17.0)
				lp += (_lhash(i, 53) * 2.0 - 1.0 - lp) * 0.3
				v = (sin(sweep_ph) + 0.28 * sin(2.0 * sweep_ph)) * lenv * 0.78
				v += lp * minf(1.0, t * 500.0) * exp(-t * 40.0) * 0.42
		# Envelope geral para evitar cliques + limitador suave contra estouro
		v *= minf(1.0, t * 400.0) * minf(1.0, (dur - t) * 250.0)
		v = _soft_clip(v)
		data.encode_s16(i * 2, int(v * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

static func _generate(kind: String) -> AudioStreamWAV:
	match kind:
		"ambient":
			return _generate_ambient()
		"tension":
			return _generate_tension()
		"heartbeat":
			return _generate_heartbeat()
		"step":
			return _generate_step(0)
		"step_2":
			return _generate_step(1)
		"step_3":
			return _generate_step(2)
		"alert":
			return _generate_alert()
	return _generate_oneshot(kind)
