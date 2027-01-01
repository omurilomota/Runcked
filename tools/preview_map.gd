extends SceneTree
## Renderiza uma vista da cena assada de um mapa para PNG (validação visual).
## Uso: godot --path . --resolution 1280x720 --script res://tools/preview_map.gd -- \
##        <mapa> <x> <y> <z> <yaw_deg> <pitch_deg> <saida.png>

var _frames := 0
var _out := ""
var _root3d: Node3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var map_id := str(args[0]) if args.size() > 0 else "mercado"
	var px := float(args[1]) if args.size() > 1 else 0.0
	var py := float(args[2]) if args.size() > 2 else 1.65
	var pz := float(args[3]) if args.size() > 3 else 0.0
	var yaw := float(args[4]) if args.size() > 4 else 0.0
	var pitch := float(args[5]) if args.size() > 5 else 0.0
	_out = str(args[6]) if args.size() > 6 else "/tmp/preview.png"
	var scene_path := "res://scenes/%s.tscn" % map_id
	_root3d = Node3D.new()
	root.add_child(_root3d)
	var packed: PackedScene = load(scene_path)
	_root3d.add_child(packed.instantiate())
	var cam := Camera3D.new()
	cam.fov = 76.0
	cam.far = 160.0
	cam.near = 0.05
	_root3d.add_child(cam)
	cam.position = Vector3(px, py, pz)
	cam.rotation_degrees = Vector3(pitch, yaw, 0.0)
	cam.current = true

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 8:
		var img: Image = root.get_texture().get_image()
		img.save_png(_out)
		print("preview salvo: %s" % _out)
		quit(0)
	return false
