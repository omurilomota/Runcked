extends SceneTree
## Gera res://scenes/estacao.tscn a partir do EstacaoBuilder (bake offline).
## Uso: godot --headless --path . --script res://tools/bake_estacao.gd

const OUT_PATH := "res://scenes/estacao.tscn"

func _init() -> void:
	call_deferred("_run")

func _count(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count(c)
	return n

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var builder = load("res://scripts/world/estacao_builder.gd")
	if builder == null:
		push_error("bake_estacao: nao foi possivel carregar o EstacaoBuilder")
		quit(1)
		return
	var root: Node3D = builder.build_scene()
	if root == null:
		push_error("bake_estacao: build_scene() retornou nulo")
		quit(1)
		return
	builder.set_owners(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("bake_estacao: falha ao empacotar cena (%d)" % err)
		root.free()
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes"))
	err = ResourceSaver.save(packed, OUT_PATH)
	if err != OK:
		push_error("bake_estacao: falha ao salvar %s (%d)" % [OUT_PATH, err])
		root.free()
		quit(1)
		return
	print("bake_estacao: %s salvo em %d ms (%d nós)" % [OUT_PATH, Time.get_ticks_msec() - t0, _count(root)])
	root.free()
	quit(0)
