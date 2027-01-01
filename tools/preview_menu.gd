extends SceneTree
## Renderiza a tela inicial do jogo para PNG (validação visual do menu).
## Uso: godot --path . --resolution 1280x720 --script res://tools/preview_menu.gd -- <saida.png>

var _frames := 0
var _out := "/tmp/menu.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = str(args[0])
	var packed: PackedScene = load("res://main.tscn")
	root.add_child(packed.instantiate())

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 24:
		var img: Image = root.get_texture().get_image()
		img.save_png(_out)
		print("menu salvo: %s" % _out)
		quit(0)
	return false
