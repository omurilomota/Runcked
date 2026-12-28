extends SceneTree
## Teste headless de ponta a ponta do multiplayer: sobe um servidor dedicado
## local e conecta dois clientes (anfitrião + convidado).
## Uso: godot --headless --path . --script res://tests/net_autotest.gd

const PORT := 19123
const PASSWORD := "senha-teste-123"

func _init() -> void:
	call_deferred("_run")

func _wait_files(paths: Array, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		var all_done := true
		for p in paths:
			if not FileAccess.file_exists(p):
				all_done = false
				break
		if all_done:
			return true
		await create_timer(0.1).timeout
		t += 0.1
	return false

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if typeof(data) == TYPE_DICTIONARY:
		return data
	return {}

func _run() -> void:
	var proj := ProjectSettings.globalize_path("res://")
	var exe := OS.get_executable_path()
	var host_out := ProjectSettings.globalize_path("user://net_test_host.json")
	var guest_out := ProjectSettings.globalize_path("user://net_test_guest.json")
	for p in [host_out, guest_out]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	OS.set_environment("FUGA_PORT", str(PORT))
	OS.set_environment("FUGA_BIND", "127.0.0.1")
	OS.set_environment("FUGA_PASSWORD", PASSWORD)
	OS.set_environment("FUGA_AUTOSTART", "0")
	var srv_pid := OS.create_process(exe, ["--headless", "--path", proj, "--", "--server"])
	if srv_pid <= 0:
		print("[FALHA] não foi possível iniciar o servidor")
		quit(1)
		return
	await create_timer(1.5).timeout
	OS.create_process(exe, ["--headless", "--path", proj, "--script", "res://tests/net_probe.gd", "--", str(PORT), PASSWORD, "Anfitriao", "host", host_out])
	await create_timer(0.6).timeout
	OS.create_process(exe, ["--headless", "--path", proj, "--script", "res://tests/net_probe.gd", "--", str(PORT), PASSWORD, "Convidado", "guest", guest_out])
	await _wait_files([host_out, guest_out], 25.0)
	await create_timer(0.2).timeout
	var host_res := _read_json(host_out)
	var guest_res := _read_json(guest_out)
	var passed := 0
	var failed := 0
	for item in [["host", host_res], ["guest", guest_res]]:
		var label: String = item[0]
		var res: Dictionary = item[1]
		if bool(res.get("ok", false)):
			passed += 1
			print("[OK] %s: %s" % [label, ", ".join(res.get("steps", []))])
		else:
			failed += 1
			print("[FALHA] %s: %s" % [label, str(res.get("error", "sem resultado"))])
	if bool(host_res.get("ok", false)):
		var moved := float(host_res.get("moved", 0.0))
		if moved >= 0.5:
			passed += 1
			print("[OK] host moveu %.2fm no servidor" % moved)
		else:
			failed += 1
			print("[FALHA] host não moveu (%.2fm)" % moved)
		if int(host_res.get("players", 0)) == 4:
			passed += 1
			print("[OK] snapshot com 4 jogadores")
		else:
			failed += 1
			print("[FALHA] snapshot com %s jogadores" % str(host_res.get("players", 0)))
	OS.kill(srv_pid)
	await create_timer(0.3).timeout
	print("=== RESULTADO REDE: %d passaram, %d falharam ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
