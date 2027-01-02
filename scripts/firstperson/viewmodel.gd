extends Node3D
## Viewmodel em primeira pessoa do FUGA — braços, mãos e ferramentas procedurais.
##
## Contrato de integração:
##   var vm := preload("res://scripts/firstperson/viewmodel.gd").new()
##   vm.setup(camera, local_pid)          # cria os nós e se pendura na câmera
##   vm.set_state({"visible": true, "item": "crowbar", "crouch": false, "speed": 0.0, "air": false})
##   vm.play("swing")                     # "swing" | "throw" | "door" | "equip"
##   vm.update(delta)                     # todo frame
##
## O viewmodel vive no espaço da câmera (filho dela): -Z é para frente, +X à direita.
## As malhas ficam na layer 2; uma OmniLight presa à câmera ilumina só o viewmodel
## para os braços continuarem legíveis em becos escuros.

const UI = preload("res://scripts/ui/design.gd")
const VM = preload("res://scripts/firstperson/vm_mesh.gd")
const HandRig = preload("res://scripts/firstperson/hand_rig.gd")
const Tools = preload("res://scripts/firstperson/tools.gd")

const ITEM_KEYS := ["crowbar", "bottle", "key", "cutter", "card", "shovel"]
const ACTION_TIME := {"swing": 0.35, "throw": 0.45, "door": 0.35, "equip": 0.20}
const THROW_WINDUP := 0.20

# Pose de descanso do pulso direito por item (espaço da câmera).
# Mãos mais baixas e afastadas do centro: não cobrem a mira nem o prompt.
const RIGHT_POSE := {
	"": {"pos": Vector3(0.246, -0.224, -0.338), "rot": Vector3(0.16, 0.48, -0.40), "curl": 0.44, "thumb": 0.38},
	"crowbar": {"pos": Vector3(0.218, -0.214, -0.330), "rot": Vector3(0.12, 0.52, -0.38), "curl": 0.95, "thumb": 0.88},
	"bottle": {"pos": Vector3(0.210, -0.196, -0.330), "rot": Vector3(0.12, 0.46, -0.32), "curl": 0.84, "thumb": 0.78},
	"key": {"pos": Vector3(0.172, -0.158, -0.318), "rot": Vector3(0.14, 0.18, -0.62), "curl": 0.66, "thumb": 0.72},
	"cutter": {"pos": Vector3(0.212, -0.210, -0.326), "rot": Vector3(0.14, 0.50, -0.38), "curl": 0.92, "thumb": 0.86},
	"card": {"pos": Vector3(0.178, -0.168, -0.318), "rot": Vector3(0.12, 0.22, -0.58), "curl": 0.70, "thumb": 0.74},
	"shovel": {"pos": Vector3(0.214, -0.216, -0.328), "rot": Vector3(0.12, 0.52, -0.40), "curl": 0.94, "thumb": 0.88},
}
# Pose de descanso do pulso esquerdo por item.
const LEFT_POSE := {
	"": {"pos": Vector3(-0.246, -0.222, -0.342), "rot": Vector3(0.16, -0.48, 0.40), "curl": 0.46, "thumb": 0.38},
	"crowbar": {"pos": Vector3(-0.244, -0.234, -0.340), "rot": Vector3(0.14, -0.50, 0.42), "curl": 0.50, "thumb": 0.42},
	"bottle": {"pos": Vector3(-0.242, -0.232, -0.340), "rot": Vector3(0.16, -0.50, 0.38), "curl": 0.44, "thumb": 0.36},
	"key": {"pos": Vector3(-0.232, -0.222, -0.334), "rot": Vector3(0.18, -0.50, 0.38), "curl": 0.50, "thumb": 0.42},
	"cutter": {"pos": Vector3(-0.244, -0.232, -0.340), "rot": Vector3(0.14, -0.50, 0.40), "curl": 0.50, "thumb": 0.42},
	"card": {"pos": Vector3(-0.246, -0.230, -0.340), "rot": Vector3(0.16, -0.50, 0.38), "curl": 0.44, "thumb": 0.36},
	"shovel": {"pos": Vector3(-0.244, -0.232, -0.340), "rot": Vector3(0.14, -0.50, 0.40), "curl": 0.50, "thumb": 0.42},
}
# Encaixe de cada ferramenta no espaço local da mão direita (origem = pega).
const TOOL_POSE := {
	"crowbar": {"pos": Vector3(0.014, -0.026, -0.058), "rot": Vector3(-0.22, -0.42, 0.70), "scale": 0.86},
	"bottle": {"pos": Vector3(0.0, -0.030, -0.058), "rot": Vector3(-0.22, 0.12, 0.26), "scale": 0.94},
	"key": {"pos": Vector3(0.030, -0.006, -0.064), "rot": Vector3(-2.62, 0.0, 2.60), "scale": 1.08},
	"cutter": {"pos": Vector3(0.0, -0.028, -0.060), "rot": Vector3(-0.28, -0.35, 0.92), "scale": 0.90},
	"card": {"pos": Vector3(0.024, -0.010, -0.062), "rot": Vector3(-0.18, 0.16, 0.34), "scale": 1.0},
	"shovel": {"pos": Vector3(0.012, -0.030, -0.058), "rot": Vector3(-0.22, -0.42, 0.72), "scale": 0.78},
}

var _ready_to_animate := false
var _pid := 0

var _sway: Node3D
var _hand_r: Node3D
var _hand_l: Node3D
var _tools: Dictionary = {}
var _fill: OmniLight3D
var _rim: OmniLight3D

# Estado vindo de set_state.
var _visible := true
var _item := ""
var _crouch := false
var _speed := 0.0
var _air := false

# Suavizações e animação.
var _time := 0.0
var _phase := 0.0
var _move := 0.0
var _run := 0.0
var _crouch_w := 0.0
var _air_w := 0.0
var _land := 0.0
var _item_swap := 0.0
# Peso das mãos vazias: 1 = descansam baixas e fora do caminho; 0 = com item.
var _empty_w := 1.0
var _action := ""
var _act_t := 0.0

func setup(camera: Camera3D, local_pid: int) -> void:
	if camera == null:
		return
	_pid = posmod(local_pid, UI.PLAYER_COLORS.size())
	if get_parent() != null and get_parent() != camera:
		get_parent().remove_child(self)
	if get_parent() != camera:
		camera.add_child(self)
	_build()
	visible = _visible
	_apply_pose(0.0, true)
	_ready_to_animate = true

func set_state(state: Dictionary) -> void:
	var vis := bool(state.get("visible", true))
	if vis != _visible:
		_visible = vis
		if _ready_to_animate:
			visible = vis
	var new_item := str(state.get("item", ""))
	if not ITEM_KEYS.has(new_item):
		new_item = ""
	if new_item != _item:
		_item = new_item
		_item_swap = 1.0
		if _action == "" or _action == "equip":
			play("equip")
	_crouch = bool(state.get("crouch", false))
	_speed = maxf(0.0, float(state.get("speed", 0.0)))
	var was_air := _air
	_air = bool(state.get("air", false))
	if was_air and not _air:
		_land = 1.0

func play(action: String) -> void:
	if not ACTION_TIME.has(action):
		return
	_action = action
	_act_t = 0.0
	if action == "equip":
		_item_swap = 1.0

func update(delta: float) -> void:
	if not _ready_to_animate:
		return
	delta = clampf(delta, 0.0, 0.05)
	if not _visible:
		return
	_time += delta

	# Suavização dos estados contínuos.
	var target_move := clampf(_speed / 4.2, 0.0, 1.0)
	var target_run := clampf((_speed - 3.8) / 1.4, 0.0, 1.0)
	_move = lerpf(_move, target_move, 1.0 - exp(-7.0 * delta))
	_run = lerpf(_run, target_run, 1.0 - exp(-5.0 * delta))
	_crouch_w = lerpf(_crouch_w, 1.0 if _crouch else 0.0, 1.0 - exp(-9.0 * delta))
	_air_w = lerpf(_air_w, 1.0 if _air else 0.0, 1.0 - exp(-10.0 * delta))
	_land = maxf(0.0, _land - delta / 0.24)
	_item_swap = maxf(0.0, _item_swap - delta / 0.20)
	_empty_w = lerpf(_empty_w, 1.0 if _item == "" else 0.0, 1.0 - exp(-7.0 * delta))

	# Avança o passo (frequência acompanha velocidade; some quando parado).
	if _speed > 0.08:
		_phase += delta * lerpf(6.6, 9.9, _run)
	if _phase > TAU * 1000.0:
		_phase -= TAU * 1000.0

	# Tempo da ação corrente.
	var act_p := 0.0
	if _action != "":
		_act_t += delta
		var dur: float = float(ACTION_TIME[_action])
		if _act_t >= dur:
			_action = ""
			_act_t = 0.0
			act_p = 0.0
		else:
			act_p = _act_t / dur

	_apply_pose(act_p, false)

func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_tools.clear()

	_sway = Node3D.new()
	_sway.name = "Sway"
	add_child(_sway)

	var base: Color = UI.PLAYER_COLORS[_pid]
	_hand_l = HandRig.new()
	_hand_l.name = "HandL"
	_sway.add_child(_hand_l)
	_hand_l.build(true, base)

	_hand_r = HandRig.new()
	_hand_r.name = "HandR"
	_sway.add_child(_hand_r)
	_hand_r.build(false, base)

	var builders := {
		"crowbar": func() -> Node3D: return Tools.make_crowbar(base),
		"bottle": func() -> Node3D: return Tools.make_bottle(base),
		"key": func() -> Node3D: return Tools.make_key(base),
		"cutter": func() -> Node3D: return Tools.make_cutter(base),
		"card": func() -> Node3D: return Tools.make_card(base),
		"shovel": func() -> Node3D: return Tools.make_shovel(base),
	}
	for k in ITEM_KEYS:
		var tool: Node3D = builders[k].call()
		var tp: Dictionary = TOOL_POSE[k]
		tool.position = tp["pos"]
		tool.rotation = tp["rot"]
		tool.scale = Vector3.ONE * float(tp["scale"])
		tool.visible = false
		_hand_r.add_child(tool)
		_tools[k] = tool

	# Luz de preenchimento quente presa à câmera: só atinge a layer do viewmodel.
	_fill = OmniLight3D.new()
	_fill.name = "Fill"
	_fill.light_color = Color("#FFE9D4")
	_fill.light_energy = 0.52
	_fill.omni_range = 2.2
	_fill.omni_attenuation = 1.4
	_fill.shadow_enabled = false
	_fill.light_cull_mask = VM.VM_LAYER
	_fill.position = Vector3(-0.26, 0.30, -0.04)
	add_child(_fill)

	# Recorte frio vindo de trás/direita para dar volume às luvas escuras.
	_rim = OmniLight3D.new()
	_rim.name = "Rim"
	_rim.light_color = Color("#7FA6D9")
	_rim.light_energy = 0.34
	_rim.omni_range = 2.0
	_rim.omni_attenuation = 1.6
	_rim.shadow_enabled = false
	_rim.light_cull_mask = VM.VM_LAYER
	_rim.position = Vector3(0.30, 0.04, 0.12)
	add_child(_rim)

	_ready_to_animate = false

func _rhs(item: String, table: Dictionary) -> Dictionary:
	if table.has(item):
		return table[item]
	return table[""]

func _apply_pose(act_p: float, snap: bool) -> void:
	if _sway == null:
		return
	var rp: Dictionary = _rhs(_item, RIGHT_POSE)
	var lp: Dictionary = _rhs(_item, LEFT_POSE)
	var r_pos: Vector3 = rp["pos"]
	var r_rot: Vector3 = rp["rot"]
	var r_curl: float = float(rp["curl"])
	var r_thumb: float = float(rp["thumb"])
	var l_pos: Vector3 = lp["pos"]
	var l_rot: Vector3 = lp["rot"]
	var l_curl: float = float(lp["curl"])
	var l_thumb: float = float(lp["thumb"])

	# --- Respiração e micro-sway ---
	var breath := sin(_time * 1.55)
	var micro_x := sin(_time * 0.71 + 0.4) * 0.0022
	var micro_y := sin(_time * 1.03) * 0.0020

	# --- Balanço de caminhada/corrida ---
	var gait := _move * (1.0 + 0.5 * _run)
	var bob_x := cos(_phase) * 0.013 * gait
	var bob_y := -absf(sin(_phase)) * 0.012 * gait
	var bob_roll := cos(_phase) * 0.024 * gait

	var sway_pos := Vector3(bob_x + micro_x, bob_y + breath * 0.0045 + micro_y, 0.0)
	var sway_rot := Vector3(
		breath * 0.007 + 0.020 * _run * _move + 0.06 * _air_w,
		micro_x * 0.5,
		-bob_roll - 0.035 * _crouch_w + micro_x * 0.45
	)

	# --- Agachar: recolhe e abaixa um pouco ---
	sway_pos.y -= 0.030 * _crouch_w
	sway_pos.z += 0.020 * _crouch_w
	r_pos.y -= 0.012 * _crouch_w
	l_pos.y -= 0.012 * _crouch_w

	# --- Pulo: mãos sobem e recolhem ---
	sway_pos.y += 0.028 * _air_w - 0.030 * sin(_land * PI)
	sway_pos.z += 0.028 * _air_w
	r_pos += Vector3(0.0, 0.016, 0.034) * _air_w
	l_pos += Vector3(0.0, 0.014, 0.034) * _air_w
	r_rot.x += 0.14 * _air_w
	l_rot.x += 0.12 * _air_w
	r_curl = lerpf(r_curl, maxf(r_curl, 0.5), 0.35 * _air_w)
	l_curl = lerpf(l_curl, maxf(l_curl, 0.5), 0.35 * _air_w)

	# --- Balanço secundário individual das mãos ---
	r_pos.x += sin(_phase + 0.7) * 0.0055 * gait
	r_pos.y += cos(_phase * 2.0 + 0.4) * 0.0040 * gait
	r_rot.z += cos(_phase + 0.2) * 0.025 * gait
	l_pos.x += sin(_phase + 2.5) * 0.0050 * gait
	l_pos.y += cos(_phase * 2.0 + 1.1) * 0.0040 * gait
	l_rot.z -= cos(_phase + 0.4) * 0.022 * gait

	# --- Troca de item: pequeno mergulho ---
	var swap_dip := sin(_item_swap * PI)
	r_pos.y -= 0.028 * swap_dip
	l_pos.y -= 0.020 * swap_dip

	# --- Mãos vazias: descansam mais baixas e recuadas, fora do caminho ---
	# O peso `_empty_w` sobe ao esvaziar o inventário e desce ao equipar um item,
	# então as mãos abaixam e sobem suavemente sem mexer nas poses dos itens.
	r_pos += Vector3(0.014, -0.118, 0.034) * _empty_w
	l_pos += Vector3(-0.014, -0.118, 0.034) * _empty_w
	r_rot += Vector3(0.26, 0.0, -0.10) * _empty_w
	l_rot += Vector3(0.26, 0.0, 0.10) * _empty_w
	r_curl = lerpf(r_curl, 0.30, 0.55 * _empty_w)
	r_thumb = lerpf(r_thumb, 0.26, 0.55 * _empty_w)
	l_curl = lerpf(l_curl, 0.30, 0.55 * _empty_w)
	l_thumb = lerpf(l_thumb, 0.26, 0.55 * _empty_w)

	# --- Ações ---
	match _action:
		"swing":
			var wind := smoothstep(0.0, 0.26, act_p) * (1.0 - smoothstep(0.26, 0.48, act_p))
			var hit := smoothstep(0.23, 0.48, act_p) * (1.0 - smoothstep(0.52, 1.0, act_p))
			r_pos += Vector3(0.045, 0.045, 0.025) * wind
			r_rot += Vector3(0.25, 0.14, 0.58) * wind
			r_pos += Vector3(-0.105, -0.045, -0.060) * hit
			r_rot += Vector3(-0.38, -0.45, -1.50) * hit
			sway_rot.z += -0.055 * hit + 0.030 * wind
			sway_pos.x += -0.010 * hit
			sway_pos.z += -0.015 * hit
			l_pos += Vector3(-0.030, 0.018, 0.020) * wind
			l_pos += Vector3(0.035, -0.012, -0.020) * hit
			l_rot += Vector3(0.10, 0.18, 0.28) * hit
			r_curl = lerpf(r_curl, 1.0, 0.25 * hit)
		"throw":
			var rel_p := THROW_WINDUP / float(ACTION_TIME["throw"])
			var wind := smoothstep(0.0, rel_p, act_p) * (1.0 - smoothstep(rel_p, rel_p + 0.14, act_p))
			var rel := smoothstep(rel_p, rel_p + 0.16, act_p) * (1.0 - smoothstep(rel_p + 0.20, 1.0, act_p))
			var open := smoothstep(rel_p - 0.02, rel_p + 0.11, act_p) * (1.0 - smoothstep(rel_p + 0.22, 1.0, act_p))
			r_pos += Vector3(0.055, 0.068, 0.050) * wind
			r_rot += Vector3(0.58, 0.22, 0.42) * wind
			r_pos += Vector3(-0.105, 0.020, -0.095) * rel
			r_rot += Vector3(-0.05, -0.10, -0.25) * rel
			r_curl = lerpf(r_curl, 0.06, open)
			r_thumb = lerpf(r_thumb, 0.06, open)
			sway_rot.x += 0.035 * wind - 0.030 * rel
			sway_pos.z += 0.014 * wind - 0.018 * rel
			l_pos += Vector3(-0.020, 0.010, 0.025) * wind
			l_pos += Vector3(0.040, 0.000, -0.020) * rel
			l_rot += Vector3(-0.22, 0.26, 0.15) * rel
		"door":
			var push := smoothstep(0.0, 0.20, act_p) * (1.0 - smoothstep(0.76, 1.0, act_p))
			var turn := sin(smoothstep(0.18, 0.86, act_p) * PI * 2.0) * push
			r_pos += Vector3(-0.025, 0.045, -0.060) * push
			r_rot += Vector3(-0.06, 0.04, 0.0) * push
			r_rot.z += turn * 0.60
			sway_pos.z += -0.010 * push
			sway_rot.z += turn * 0.015
			l_pos += Vector3(0.020, 0.012, -0.020) * push
			l_rot += Vector3(-0.14, 0.16, 0.10) * push
		"equip":
			var k := pow(1.0 - act_p, 2.0)
			r_pos.y -= 0.150 * k
			r_pos.x += 0.020 * k
			r_rot.x += 0.48 * k
			l_pos.y -= 0.120 * k
			l_rot.x += 0.40 * k

	if snap:
		r_pos = rp["pos"]
		r_rot = rp["rot"]
		l_pos = lp["pos"]
		l_rot = lp["rot"]
		sway_pos = Vector3.ZERO
		sway_rot = Vector3.ZERO
		_empty_w = 1.0 if _item == "" else 0.0
		if _item == "":
			r_pos += Vector3(0.014, -0.118, 0.034)
			l_pos += Vector3(-0.014, -0.118, 0.034)
			r_rot += Vector3(0.26, 0.0, -0.10)
			l_rot += Vector3(0.26, 0.0, 0.10)

	_sway.position = sway_pos
	_sway.rotation = sway_rot
	_hand_r.position = r_pos
	_hand_r.rotation = r_rot
	_hand_r.set_pose(r_curl, r_thumb)
	_hand_l.position = l_pos
	_hand_l.rotation = l_rot
	_hand_l.set_pose(l_curl, l_thumb)
	_update_tools(act_p)

func _update_tools(act_p: float) -> void:
	var release_p := THROW_WINDUP / float(ACTION_TIME["throw"])
	for k in _tools.keys():
		var node: Node3D = _tools[k]
		var show: bool = (k == _item)
		if show and _action == "throw" and k == "bottle" and act_p >= release_p:
			show = false
		node.visible = show
