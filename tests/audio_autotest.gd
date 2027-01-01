extends SceneTree
## Autoteste headless do Áudio 3.0: confirma que toda família do registro
## (e os kinds legados) resolve para um stream não nulo com duração > 0.05 s,
## que nenhum arquivo está faltando e que o SfxPlayer funciona com o
## default_bus_layout.tres (Master/Music/SFX/Ambient/UI).
## Uso: godot --headless --path . --script res://tests/audio_autotest.gd

const Sfx = preload("res://scripts/world/sfx.gd")
const SfxPlayer = preload("res://scripts/world/sfx_player.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")

const MIN_LEN := 0.05

const LEGACY_KINDS := [
	"step", "step_2", "step_3", "door", "door_force", "alarm", "hit", "pickup",
	"throw_fly", "capture", "escape", "win", "lose", "stun", "ui", "ui_hover",
	"jump", "land", "bottle_break", "alert", "door_open", "door_close",
]

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	test_buses()
	test_registry()
	test_legacy_kinds()
	test_bottle_break()
	test_bottle_sim()
	test_loops()
	await test_player()
	print("")
	print("=== RESULTADO: %d passaram, %d falharam ===" % [passed, failed])
	for f in failures:
		print("FALHA: " + str(f))
	quit(0 if failed == 0 else 1)

func check(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [OK] " + name)
	else:
		failed += 1
		var line := name + (" — " + detail if detail != "" else "")
		failures.append(line)
		print("  [FALHA] " + line)

func _valid(stream: AudioStream) -> bool:
	return stream != null and stream.get_length() > MIN_LEN

func test_buses() -> void:
	print("-- barramentos")
	for bus_name in ["Master", "Music", "SFX", "Ambient", "UI"]:
		var idx := AudioServer.get_bus_index(bus_name)
		check(idx >= 0, "barramento %s existe" % bus_name)
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		check(AudioServer.get_bus_effect_count(master) >= 2, "Master tem compressor + limitador")
	for bus_name in ["SFX", "Ambient"]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			check(AudioServer.get_bus_effect_count(idx) >= 1, "%s tem reverb" % bus_name)

func test_registry() -> void:
	print("-- registro de famílias")
	var fams: Array = Sfx.families()
	check(fams.size() >= 28, "registro cobre todas as famílias (%d)" % fams.size())
	for fam in fams:
		var vars: Array = Sfx.variants(fam)
		check(vars.size() >= 1, "família %s tem variações (%d)" % [fam, vars.size()])
		var all_ok := true
		for rel in vars:
			var res_path: String = Sfx.SFX_ROOT + str(rel)
			var sample: AudioStream = Sfx._load_sample(res_path)
			if sample == null:
				all_ok = false
				failures.append("arquivo ausente: " + res_path)
			elif sample.get_length() <= MIN_LEN:
				all_ok = false
				failures.append("amostra curta (%.3fs): %s" % [sample.get_length(), res_path])
		var picked: AudioStream = Sfx.stream(fam)
		if not _valid(picked):
			all_ok = false
			failures.append("stream() inválido para " + str(fam))
		check(all_ok, "família %s resolve sons > %.2fs (%d variações)" % [fam, MIN_LEN, vars.size()])
	for surface in Sfx.STEP_SURFACES:
		var fam := Sfx.step_kind(surface)
		check(Sfx.has_family(fam) and not Sfx.variants(fam).is_empty(), "superfície de passo %s registrada" % surface)

func test_legacy_kinds() -> void:
	print("-- kinds legados")
	for kind in LEGACY_KINDS:
		var s: AudioStream = Sfx.stream(kind)
		check(_valid(s), "stream('%s') resolve (%.2fs)" % [kind, s.get_length() if s != null else -1.0])

## Garrafa quebrando: a família existe, os arquivos resolvem, o barramento SFX
## não está mudo/zerado e o SfxPlayer toca o som (3D + reforço 2D).
func test_bottle_break() -> void:
	print("-- garrafa quebrando")
	check(Sfx.has_family("bottle_break"), "família bottle_break registrada no mapa de sons")
	var vars: Array = Sfx.variants("bottle_break")
	check(vars.size() >= 3, "bottle_break tem variações de vidro (%d)" % vars.size())
	for rel in vars:
		var sample: AudioStream = Sfx._load_sample(Sfx.SFX_ROOT + str(rel))
		check(sample != null and sample.get_length() > MIN_LEN, "amostra %s carrega (%.2fs)" % [str(rel), sample.get_length() if sample != null else -1.0])
	var sfx_idx := AudioServer.get_bus_index("SFX")
	check(sfx_idx >= 0, "barramento SFX existe")
	if sfx_idx >= 0:
		check(not AudioServer.is_bus_mute(sfx_idx), "SFX não está mudo")
		check(AudioServer.get_bus_volume_db(sfx_idx) > -12.0, "volume do SFX não está zerado (%.1f dB)" % AudioServer.get_bus_volume_db(sfx_idx))
	var m_idx := AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		check(AudioServer.get_bus_volume_db(m_idx) > -12.0, "volume do Master não está zerado (%.1f dB)" % AudioServer.get_bus_volume_db(m_idx))
	var player := SfxPlayer.new()
	root.add_child(player)
	player.play_bottle_break(Vector3(4.0, 0.0, 4.0))
	var found := false
	for p in player._pool3d:
		var p3 := p as AudioStreamPlayer3D
		if p3 != null and p3.playing and p3.stream != null and p3.stream.get_length() <= 0.6 and p3.stream.get_length() > MIN_LEN:
			found = p3.volume_db > -20.0 and p3.bus == "SFX"
	check(found, "play_bottle_break toca no bus SFX (3D) e audível")
	player.play_2d("bottle_break", -5.0)
	var found2 := false
	for p in player._pool2d:
		var p2 := p as AudioStreamPlayer
		if p2 != null and p2.playing and p2.stream != null:
			found2 = true
	check(found2, "reforço 2D da garrafa também toca")
	player.queue_free()

## O sim emite bottle_break quando a garrafa arremessada colide e os bots
## arremessam garrafas em partida real (offline, 1 humano + 3 bots).
func test_bottle_sim() -> void:
	print("-- garrafa no sim (bots arremessam e quebra)")
	var sess = OfflineSession.new(1234, "Você", "escola")
	var throws := 0
	var bot_throws := 0
	var breaks := 0
	var dt := 1.0 / 30.0
	var t := 0.0
	var inp := {"move": Vector2.ZERO, "yaw": 0.0}
	while t < 300.0 and not sess.sim.finished and breaks < 1:
		sess.step_offline(dt, inp)
		t += dt
		for e in sess.snapshot().get("events", []):
			var et := str(e.get("type", ""))
			if et == "throw":
				throws += 1
				if int(e.get("pid", 0)) != 0:
					bot_throws += 1
			elif et == "bottle_break":
				breaks += 1
	check(throws >= 1, "bot arremessa garrafa no sim (%d arremessos)" % throws)
	check(bot_throws >= 1, "arremessos vieram de bots (%d)" % bot_throws)
	check(breaks >= 1, "garrafa arremessada quebra e emite bottle_break (%d)" % breaks)

func test_loops() -> void:
	print("-- loops")
	var amb: AudioStream = Sfx.ambient_stream()
	check(_valid(amb) and amb.get_length() > 1.0, "ambience CC0 carregada (%.2fs)" % (amb.get_length() if amb != null else -1.0))
	var ten: AudioStream = Sfx.tension_stream()
	check(_valid(ten) and ten.get_length() > 1.0, "tensão CC0 carregada (%.2fs)" % (ten.get_length() if ten != null else -1.0))
	var hb: AudioStream = Sfx.heartbeat_stream()
	check(_valid(hb), "batimento cardíaco disponível (%.2fs)" % (hb.get_length() if hb != null else -1.0))
	var cr: AudioStream = Sfx.crickets_stream()
	check(_valid(cr), "grilos CC0 carregados (%.2fs)" % (cr.get_length() if cr != null else -1.0))

func test_player() -> void:
	print("-- SfxPlayer")
	var player := SfxPlayer.new()
	root.add_child(player)
	check(player._pool2d.size() == SfxPlayer.POOL_2D_SIZE, "pool 2D criado (%d)" % player._pool2d.size())
	check(player._pool3d.size() == SfxPlayer.POOL_3D_SIZE, "pool 3D criado (%d)" % player._pool3d.size())
	check(player._ambient_players.size() >= 2, "camadas de ambiência iniciadas (%d)" % player._ambient_players.size())
	player.play_ui("ui_click", -6.0)
	player.play_ui("step", -15.0)
	player.play_ui("pickup", -5.0)
	player.play_at("door", Vector3(1, 0, 2), -3.0)
	player.play_at("door_force", Vector3(1, 0, 2))
	player.play_at("alarm", Vector3(1, 0, 2), 4.0)
	player.play_step_at(Vector3.ZERO, "grass")
	player.play_door_at(Vector3.ZERO, "locked")
	player.play_gate_at(Vector3.ZERO, "open")
	player.play_route_at(Vector3.ZERO, "fence_cut")
	player.play_item_at(Vector3.ZERO, "crowbar")
	player.play_stinger("win")
	player.play_ui_sound("hover")
	player.play_ui_sound("error")
	player.play_2d("ui_click", -6.0)
	player.set_step_surface("concrete")
	player.play_ui("step")
	check(player.get_step_surface() == "concrete", "set_step_surface aplicado")
	player.set_tension(true)
	player.set_guard_proximity(2.0, true)
	await process_frame
	await process_frame
	check(player.is_tension_active(), "tensão ativa após set_tension(true)")
	check(player.is_guard_proximity_active(), "batimento ativo com vigia perto")
	var playing := 0
	for p in player._pool2d:
		if p.playing:
			playing += 1
	check(playing > 0, "pool 2D tocou sons (playing=%d)" % playing)
	player.set_tension(false)
	player.set_guard_proximity(-1.0, false)
	await process_frame
	check(not player.is_tension_active(), "tensão desligada")
	check(not player.is_guard_proximity_active(), "batimento desligado")
	player.queue_free()
	await process_frame
