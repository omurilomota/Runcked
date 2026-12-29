extends RefCounted
## Kit de fachadas detalhadas do "Bairro Abandonado".
## Tudo é visual: janelas recuadas com moldura/peitoril, persianas, grades,
## toldos, calhas, condutores, ar-condicionado, cartazes, manchas, detalhes
## por prédio (oficina, residência, mercado, garagem, pátio, guarita).
## A geometria fica sempre junto à superfície da parede (offset pequeno para
## fora) para não invadir corredores nem portas.

const Batch = preload("res://scripts/world/world_batch.gd")

const POSTER_KEYS := ["poster_a", "poster_b", "poster_c", "poster_d"]

const STYLES := {
	"oficina": {"win_w": 1.08, "win_h": 1.32, "spacing": 2.7, "lit": 0.26, "bars": 0.55, "shutter": 0.26, "ac": 0.12, "poster": 0.55, "flower": 0.0},
	"residencia": {"win_w": 1.0, "win_h": 1.42, "spacing": 2.35, "upper": 0.6, "lit": 0.46, "bars": 0.42, "shutter": 0.34, "ac": 0.1, "poster": 0.15, "flower": 0.5},
	"mercado": {"win_w": 1.9, "win_h": 1.46, "spacing": 3.1, "lit": 0.62, "bars": 0.0, "shutter": 0.0, "ac": 0.12, "poster": 0.5, "flower": 0.0, "no_ac_ground": true},
	"garagem": {"win_w": 0.82, "win_h": 0.44, "spacing": 2.4, "lit": 0.28, "bars": 0.7, "shutter": 0.35, "ac": 0.0, "poster": 0.3, "flower": 0.0, "poster_max": 2},
	"patio_wall": {"no_windows": true, "no_ac": true, "poster": 0.85, "poster_max": 4},
	"patio_inner": {"win_w": 1.1, "win_h": 1.4, "spacing": 2.8, "upper": 0.5, "lit": 0.3, "bars": 0.5, "shutter": 0.15, "ac": 0.35, "poster": 0.42, "flower": 0.0},
	"backalley": {"win_w": 0.95, "win_h": 1.1, "spacing": 3.0, "lit": 0.2, "bars": 0.6, "shutter": 0.3, "ac": 0.3, "poster": 0.45, "flower": 0.0, "ground_skip": true, "pipes": true},
	"industrial_back": {"win_w": 1.1, "win_h": 0.92, "spacing": 3.4, "lit": 0.14, "bars": 0.55, "shutter": 0.25, "ac": 0.25, "poster": 0.45, "flower": 0.0, "ground_skip": true, "pipes": true, "patches": true},
	"perimeter": {"no_windows": true, "no_ac": true, "poster": 0.55, "poster_max": 3, "no_gutter": true, "no_conduit": true},
	"generic": {"win_w": 1.1, "win_h": 1.4, "spacing": 2.6, "upper": 0.5, "lit": 0.3, "bars": 0.42, "shutter": 0.22, "ac": 0.35, "poster": 0.45, "flower": 0.05},
	"depot": {"win_w": 1.0, "win_h": 1.2, "spacing": 2.8, "lit": 0.2, "bars": 0.5, "shutter": 0.4, "ac": 0.2, "poster": 0.6, "flower": 0.0},
}

static func frame(origin: Vector3, yaw_deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), origin)

static func h01(seed_v: int) -> float:
	var x := (seed_v * 374761393 + 668265263) & 0x7FFFFFFF
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7FFFFFFF
	x = x ^ (x >> 16)
	return float(x & 0xFFFFFF) / 16777215.0

static func _box(b: Batch, fr: Transform3D, mat: String, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float) -> void:
	b.add_box(mat, Vector3(cx, cy, cz), Vector3(sx, sy, sz), 0.0, fr)

static func _rot_box(b: Batch, fr: Transform3D, mat: String, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, euler: Vector3) -> void:
	b.add_box_rot(mat, Vector3(cx, cy, cz), Vector3(sx, sy, sz), euler, fr)

static func _in_any(u: float, spans: Array, pad: float) -> bool:
	for sp in spans:
		if u > float(sp[0]) - pad and u < float(sp[1]) + pad:
			return true
	return false

static func _free_spans(length: float, openings: Array, pad: float = 0.4) -> Array:
	var out: Array = []
	var cur := pad
	for o in openings:
		var o0: float = float(o[0])
		var o1: float = float(o[1])
		if o0 - pad > cur + 0.05:
			out.append([cur, o0 - pad])
		cur = maxf(cur, o1 + pad)
	if length - pad > cur + 0.05:
		out.append([cur, length - pad])
	return out

static func _take_span(free: Array, width: float, pad: float) -> Array:
	for sp in free:
		if float(sp[1]) - float(sp[0]) >= width + pad * 2.0:
			var start := float(sp[0]) + pad
			return [start, start + width]
	return []

static func _window_slots(length: float, win_w: float, spacing: float, openings: Array, reserved: Array) -> Array:
	var spans: Array = []
	spans.append_array(openings)
	spans.append_array(reserved)
	var margin := 0.55 + win_w * 0.5
	var usable := length - margin * 2.0
	if usable < 0.0:
		return []
	var count := int(floor(usable / spacing)) + 1
	var start := (length - float(count - 1) * spacing) * 0.5
	var slots: Array = []
	for i in count:
		var u := start + float(i) * spacing
		var a := u - win_w * 0.5 - 0.22
		var c := u + win_w * 0.5 + 0.22
		var ok := true
		for iv in spans:
			if c > float(iv[0]) - 0.25 and a < float(iv[1]) + 0.25:
				ok = false
				break
		if ok:
			slots.append(u)
	return slots

# ---------------------------------------------------------------------------
# Peças de fachada
# ---------------------------------------------------------------------------

static func _add_window(b: Batch, fr: Transform3D, u: float, y: float, w: float, h: float, r: float, cfg: Dictionary, high: bool) -> void:
	# Vão escuro + vidro (alguns acesos, outros apagados) + esquadria saliente.
	_box(b, fr, "frame_dark", u, y, 0.018, w + 0.12, h + 0.12, 0.036)
	var lit := h01(int(r * 100000.0) + 17)
	var p_lit: float = float(cfg.get("lit", 0.3))
	var glass_key := "glass_dark"
	if lit < p_lit * 0.7:
		glass_key = "glass_lit"
	elif lit < p_lit:
		glass_key = "glass_dim"
	_box(b, fr, glass_key, u, y, 0.04, w - 0.12, h - 0.12, 0.02)
	_box(b, fr, "frame", u - w * 0.5 + 0.035, y, 0.062, 0.07, h, 0.11)
	_box(b, fr, "frame", u + w * 0.5 - 0.035, y, 0.062, 0.07, h, 0.11)
	_box(b, fr, "frame", u, y + h * 0.5 - 0.035, 0.062, w, 0.07, 0.11)
	_box(b, fr, "frame", u, y - h * 0.5 + 0.035, 0.062, w, 0.07, 0.11)
	if w > 0.95:
		_box(b, fr, "frame", u, y, 0.064, 0.035, h - 0.12, 0.05)
	if h > 0.9 and not high:
		_box(b, fr, "frame", u, y + h * 0.16, 0.064, w - 0.12, 0.035, 0.05)
	_box(b, fr, "concrete_trim", u, y - h * 0.5 - 0.045, 0.10, w + 0.26, 0.09, 0.26)
	_box(b, fr, "concrete_trim", u, y + h * 0.5 + 0.06, 0.045, w + 0.20, 0.07, 0.13)
	if r < float(cfg.get("bars", 0.4)):
		var n := int(maxf(2.0, w / 0.19))
		for i in n:
			var bu := u - w * 0.5 + 0.10 + (w - 0.20) * float(i + 1) / float(n + 1)
			b.add_cyl_between("metal_dark", Vector3(bu, y - h * 0.5 + 0.06, 0.105), Vector3(bu, y + h * 0.5 - 0.06, 0.105), 0.016, fr, true)
		_box(b, fr, "metal_dark", u, y + h * 0.22, 0.11, w - 0.10, 0.028, 0.028)
		_box(b, fr, "metal_dark", u, y - h * 0.22, 0.11, w - 0.10, 0.028, 0.028)
	if r > 1.0 - float(cfg.get("shutter", 0.2)):
		var sh := h * (0.42 + 0.38 * h01(int(r *100000.0) + 53))
		_box(b, fr, "shutter", u, y + h * 0.5 - sh * 0.5 - 0.03, 0.088, w - 0.10, sh, 0.045)
		_box(b, fr, "metal_dark", u, y + h * 0.5 - sh - 0.03, 0.10, w - 0.06, 0.045, 0.055)

static func _add_flower_box(b: Batch, fr: Transform3D, u: float, y_bottom: float, w: float, r: float) -> void:
	_box(b, fr, "plant_pot", u, y_bottom - 0.10, 0.21, w * 0.82, 0.17, 0.20)
	for i in 4:
		var ox := -w * 0.32 + w * 0.64 * float(i) / 3.0
		b.add_sphere("plant", Vector3(u + ox, y_bottom + 0.01, 0.22), Vector3(0.24, 0.20, 0.20), fr)
	if r > 0.5:
		b.add_sphere("plant_light", Vector3(u + w * 0.18, y_bottom + 0.05, 0.25), Vector3(0.16, 0.14, 0.15), fr)

static func _add_potted_plant(b: Batch, fr: Transform3D, u: float, z: float) -> void:
	b.add_cyl("plant_pot", Vector3(u, 0.2, z), 0.19, 0.4, 0.0, fr)
	b.add_sphere("plant", Vector3(u, 0.62, z), Vector3(0.55, 0.62, 0.55), fr)
	b.add_sphere("plant", Vector3(u + 0.16, 0.8, z + 0.05), Vector3(0.34, 0.4, 0.34), fr)
	b.add_sphere("plant_light", Vector3(u - 0.14, 0.72, z + 0.1), Vector3(0.26, 0.3, 0.26), fr)

static func _add_ac(b: Batch, fr: Transform3D, u: float, y: float) -> void:
	_box(b, fr, "ac_unit", u, y, 0.2, 0.74, 0.46, 0.34)
	_box(b, fr, "ac_vent", u, y, 0.375, 0.56, 0.3, 0.02)
	for i in 4:
		_box(b, fr, "ac_unit", u, y - 0.12 + 0.08 * float(i), 0.39, 0.58, 0.026, 0.02)
	_box(b, fr, "metal_dark", u - 0.25, y - 0.27, 0.18, 0.05, 0.08, 0.36)
	_box(b, fr, "metal_dark", u + 0.25, y - 0.27, 0.18, 0.05, 0.08, 0.36)

static func _add_poster(b: Batch, fr: Transform3D, u: float, y: float, r: float) -> void:
	var key: String = POSTER_KEYS[int(r * 997.0) % POSTER_KEYS.size()]
	var w := 0.42 + 0.22 * h01(int(r * 100000.0) + 7)
	var h := 0.58 + 0.24 * h01(int(r * 100000.0) + 9)
	_box(b, fr, key, u, y, 0.03, w, h, 0.02)
	_box(b, fr, "poster_ink", u, y + h * 0.18, 0.044, w * 0.72, h * 0.16, 0.012)
	_box(b, fr, "poster_ink", u, y - h * 0.12, 0.044, w * 0.58, h * 0.07, 0.012)
	_box(b, fr, "poster_ink", u, y - h * 0.26, 0.044, w * 0.48, h * 0.06, 0.012)

static func _add_stain(b: Batch, fr: Transform3D, u: float, y: float, r: float) -> void:
	var w := 0.38 + 0.55 * h01(int(r * 100000.0) + 3)
	var h := 0.9 + 1.5 * h01(int(r * 100000.0) + 5)
	_box(b, fr, "stain", u, y, 0.014, w, h, 0.012)

static func _add_roller_door(b: Batch, fr: Transform3D, u0: float, u1: float, bh: float) -> void:
	var bw := u1 - u0
	var u := (u0 + u1) * 0.5
	_box(b, fr, "frame_dark", u, bh * 0.5 + 0.03, 0.026, bw + 0.20, bh + 0.14, 0.05)
	_box(b, fr, "shutter", u, bh * 0.5 + 0.03, 0.064, bw, bh, 0.06)
	var ribs := int(bh / 0.32)
	for i in range(1, ribs + 1):
		var ry := 0.05 + bh * float(i) / float(ribs)
		_box(b, fr, "metal_dark", u, ry, 0.097, bw, 0.026, 0.022)
	_box(b, fr, "frame", u0 - 0.07, bh * 0.5 + 0.05, 0.075, 0.14, bh + 0.16, 0.16)
	_box(b, fr, "frame", u1 + 0.07, bh * 0.5 + 0.05, 0.075, 0.14, bh + 0.16, 0.16)
	_box(b, fr, "frame", u, bh + 0.14, 0.10, bw + 0.36, 0.22, 0.20)
	_box(b, fr, "hazard_stripe", u, 0.14, 0.098, bw * 0.9, 0.10, 0.02)
	_box(b, fr, "metal_dark", u, 0.95, 0.12, 0.22, 0.05, 0.04)

static func _add_awning(b: Batch, fr: Transform3D, u0: float, u1: float) -> void:
	var idx := 0
	var u := u0
	while u < u1 - 0.02:
		var w := minf(0.44, u1 - u)
		var key := "awning_orange" if (idx % 2 == 0) else "awning_cream"
		_rot_box(b, fr, key, u + w * 0.5, 2.78, 0.42, w, 0.045, 0.94, Vector3(0.22, 0.0, 0.0))
		_box(b, fr, key, u + w * 0.5, 2.55, 0.87, w, 0.24, 0.045)
		u += 0.44
		idx += 1
	for su in [u0 + 0.12, u1 - 0.12]:
		b.add_cyl_between("metal_dark", Vector3(su, 2.28, 0.03), Vector3(su, 2.55, 0.86), 0.022, fr, true)
	# Luminárias pendentes sob o toldo.
	var lamp_us: Array = [u0 + 0.7]
	if u1 - u0 > 6.0:
		lamp_us.append((u0 + u1) * 0.5)
	if u1 - u0 > 2.0:
		lamp_us.append(u1 - 0.7)
	for lu in lamp_us:
		_box(b, fr, "metal_dark", lu, 2.64, 0.44, 0.34, 0.06, 0.16)
		_box(b, fr, "fixture_warm", lu, 2.6, 0.44, 0.26, 0.035, 0.1)

static func _add_price_board(b: Batch, fr: Transform3D, u: float, y: float = 1.62) -> void:
	_box(b, fr, "frame", u, y, 0.05, 0.86, 1.20, 0.08)
	_box(b, fr, "board", u, y, 0.095, 0.72, 1.04, 0.03)
	_box(b, fr, "price_tag", u, y + 0.38, 0.115, 0.52, 0.14, 0.015)
	for i in 4:
		_box(b, fr, "chalk", u - (0.03 if i % 2 == 1 else 0.0), y + 0.14 - 0.15 * float(i), 0.115, 0.48 if i % 2 == 0 else 0.38, 0.045, 0.012)

static func _add_fence_top(b: Batch, fr: Transform3D, length: float, height: float) -> void:
	var top_y := height + 0.98
	var u := 0.25
	while u <= length - 0.2:
		_box(b, fr, "metal_dark", u, height + 0.5, 0.02, 0.075, 1.0, 0.075)
		u += 1.7
	_box(b, fr, "metal_dark", length * 0.5, top_y, 0.02, length - 0.1, 0.055, 0.055)
	_box(b, fr, "metal_dark", length * 0.5, height + 0.52, 0.02, length - 0.1, 0.05, 0.05)
	var bu := 0.45
	while bu < length - 0.3:
		_box(b, fr, "fence_mesh", bu, height + 0.5, 0.02, 0.022, 0.92, 0.022)
		bu += 0.19
	b.add_cyl_between("cable", Vector3(0.05, top_y + 0.12, 0.03), Vector3(length - 0.05, top_y + 0.12, 0.03), 0.012, fr, true)
	b.add_cyl_between("cable", Vector3(0.05, top_y + 0.22, -0.01), Vector3(length - 0.05, top_y + 0.22, -0.01), 0.012, fr, true)

static func _add_wire_top(b: Batch, fr: Transform3D, length: float, height: float) -> void:
	for i in 3:
		var zz := 0.04 - 0.05 * float(i)
		var yy := height + 0.17 + 0.06 * float(i)
		b.add_cyl_between("cable", Vector3(0.05, yy, zz), Vector3(length - 0.05, yy, zz), 0.011, fr, true)
	var u := 0.4
	while u < length - 0.2:
		_box(b, fr, "metal_dark", u, height + 0.22, 0.0, 0.05, 0.48, 0.05)
		u += 2.4

static func _add_vent(b: Batch, fr: Transform3D, u: float, y: float) -> void:
	_box(b, fr, "frame", u, y, 0.045, 0.72, 0.46, 0.09)
	for i in 4:
		_box(b, fr, "ac_vent", u, y - 0.14 + 0.09 * float(i), 0.092, 0.58, 0.035, 0.02)

static func _add_pipe(b: Batch, fr: Transform3D, u: float, height: float, rad: float = 0.065) -> void:
	b.add_cyl_between("metal_dark", Vector3(u, 0.12, 0.16), Vector3(u, height - 0.1, 0.16), rad, fr)
	for yy in [height * 0.35, height * 0.7]:
		_box(b, fr, "metal_dark", u, yy, 0.09, rad * 3.2, 0.05, 0.16)

static func _add_tire_stack(b: Batch, fr: Transform3D, u: float, z: float, n: int, seed_v: int) -> void:
	for i in n:
		var ox := 0.035 * sin(float(seed_v + i) * 2.1)
		b.add_mesh_xf("torus", "rubber", Transform3D(Basis.IDENTITY.scaled(Vector3(0.64, 0.64, 0.64)), Vector3(u + ox, 0.10 + 0.15 * float(i), z + ox * 0.5)), fr)

static func _add_roof_kit(b: Batch, fr: Transform3D, length: float, height: float, r: float) -> void:
	if length < 4.2:
		return
	var u := length * (0.28 + 0.4 * h01(int(r * 1000.0) + 3))
	b.add_cyl("tank", Vector3(u, height + 0.68, -0.45), 0.42, 1.05, 0.0, fr)
	b.add_cyl("metal_dark", Vector3(u, height + 1.23, -0.45), 0.46, 0.07, 0.0, fr)
	b.add_cyl("metal_dark", Vector3(u, height + 0.16, -0.45), 0.46, 0.1, 0.0, fr)
	var au := clampf(u + 1.6, 0.6, length - 0.6)
	b.add_cyl_between("metal_dark", Vector3(au, height + 0.1, -0.4), Vector3(au, height + 1.95, -0.4), 0.022, fr, true)
	_box(b, fr, "metal_dark", au, height + 1.45, -0.4, 0.7, 0.028, 0.028)
	_box(b, fr, "metal_dark", au, height + 1.68, -0.4, 0.5, 0.028, 0.028)

static func _corrugated_cladding(b: Batch, fr: Transform3D, length: float, height: float, openings: Array) -> void:
	for sp in _free_spans(length, openings, 0.05):
		var w: float = float(sp[1]) - float(sp[0])
		var cx: float = (float(sp[0]) + float(sp[1])) * 0.5
		_box(b, fr, "corrugated", cx, height * 0.5 - 0.02, 0.028, w, height - 0.06, 0.05)
		var u: float = float(sp[0]) + 0.3
		while u < float(sp[1]) - 0.1:
			_box(b, fr, "metal_dark", u, height * 0.5, 0.058, 0.05, height - 0.12, 0.045)
			u += 1.15
		_box(b, fr, "corrugated_rust", cx, 0.22, 0.062, w, 0.44, 0.05)

static func _corrugated_patch(b: Batch, fr: Transform3D, length: float, height: float, r: float, openings: Array) -> void:
	if length < 3.2:
		return
	var pw := 1.7 + 1.3 * h01(int(r * 100000.0) + 11)
	var ph := 0.8 + 0.45 * h01(int(r * 100000.0) + 13)
	var lo := 0.45 + pw * 0.5
	var hi := maxf(lo, length - 0.45 - pw * 0.5)
	var pu := clampf(lo + (hi - lo) * h01(int(r * 100000.0) + 17), lo, hi)
	if _in_any(pu, openings, pw * 0.5 + 0.1):
		return
	var py := height - 0.32 - ph * 0.5
	var key := "corrugated" if h01(int(r * 100000.0) + 19) < 0.5 else "corrugated_rust"
	_box(b, fr, key, pu, py, 0.03, pw, ph, 0.045)
	_box(b, fr, "metal_dark", pu, py + ph * 0.5 - 0.03, 0.055, pw + 0.04, 0.04, 0.03)
	_box(b, fr, "metal_dark", pu, py - ph * 0.5 + 0.03, 0.055, pw + 0.04, 0.04, 0.03)

# ---------------------------------------------------------------------------
# Fachada completa
# ---------------------------------------------------------------------------

static func build_facade(b: Batch, origin: Vector3, yaw_deg: float, length: float, height: float, style: String, openings: Array = [], seed_v: int = 1) -> void:
	var fr := frame(origin, yaw_deg)
	var cfg: Dictionary = STYLES.get(style, STYLES["generic"])
	var trim: String = "metal_dark" if style == "garagem" else "concrete_trim"
	var reserved: Array = []
	var shutter_spans: Array = []

	# 1) Grandes vãos: portas enroladas, vitrines.
	var free := _free_spans(length, openings, 0.45)
	if style == "oficina":
		var pl := _take_span(free, 2.65, 0.3)
		if pl.size() == 2:
			shutter_spans.append([pl[0], pl[1], 2.55])
			reserved.append([float(pl[0]) - 0.05, float(pl[1]) + 0.05])
	elif style == "depot":
		var pl2 := _take_span(free, 1.9, 0.35)
		if pl2.size() == 2:
			shutter_spans.append([pl2[0], pl2[1], 2.5])
			reserved.append([float(pl2[0]) - 0.1, float(pl2[1]) + 0.1])
	elif style == "garagem":
		for sp in free:
			if float(sp[1]) - float(sp[0]) >= 3.95:
				var u0: float = float(sp[0]) + 0.35
				shutter_spans.append([u0, u0 + 3.25, 2.85])
				reserved.append([u0 - 0.1, u0 + 3.35])
				break
	elif style == "mercado" and length >= 7.5:
		reserved.append([0.3, 1.5])

	# 2) Fileiras e posições das janelas.
	var win_w: float = float(cfg.get("win_w", 1.05))
	var win_h: float = float(cfg.get("win_h", 1.35))
	var rows: Array = []
	var slots: Array = []
	var no_win: bool = bool(cfg.get("no_windows", false))
	if not no_win:
		if style == "garagem":
			rows.append([3.3, 0.44, true])
		elif height >= 4.7:
			rows.append([1.95, win_h, false])
			rows.append([3.88, minf(win_h, 1.22), true])
		else:
			if not bool(cfg.get("ground_skip", false)):
				rows.append([1.92, win_h, false])
			if bool(cfg.get("ground_skip", false)) or h01(seed_v * 31 + 7) < float(cfg.get("upper", 0.0)):
				rows.append([3.32, 0.66, true])
		slots = _window_slots(length, win_w, float(cfg.get("spacing", 2.6)), openings, reserved)

	# 3) Revestimento (chapa corrugada na garagem e remendos nos fundos).
	if style == "garagem":
		_corrugated_cladding(b, fr, length, height, openings)
	elif bool(cfg.get("patches", false)) or style == "backalley":
		var np := 1 + int(h01(seed_v * 83) * 2.0)
		for i in np:
			_corrugated_patch(b, fr, length, height, float(seed_v * 89 + i * 41), openings)

	# 4) Rodapé, platibanda, frisos e cornija.
	if style != "garagem":
		_box(b, fr, "concrete_dark", length * 0.5, 0.26, 0.035, length, 0.52, 0.07)
	if style != "perimeter":
		_box(b, fr, trim, length * 0.5, height + 0.08, 0.04, length + 0.04, 0.22, 0.26)
		_box(b, fr, trim, length * 0.5, height - 0.42, 0.03, length, 0.12, 0.13)
	if height >= 4.7:
		_box(b, fr, trim, length * 0.5, 2.98, 0.02, length, 0.09, 0.09)

	# 5) Calha e condutores verticais.
	if not bool(cfg.get("no_gutter", false)):
		b.add_cyl_between("metal_dark", Vector3(0.06, height - 0.16, 0.15), Vector3(length - 0.06, height - 0.16, 0.15), 0.052, fr)
		var dp_us: Array = [0.22, length - 0.22]
		var mid := 7.5
		while mid < length - 1.0:
			dp_us.append(mid)
			mid += 7.5
		for du in dp_us:
			if _in_any(float(du), openings, 0.25):
				continue
			b.add_cyl_between("metal_dark", Vector3(du, 0.12, 0.15), Vector3(du, height - 0.18, 0.15), 0.045, fr)
			_box(b, fr, "metal_dark", du, 0.12, 0.2, 0.26, 0.07, 0.1)

	# 6) Eletroduto + caixa de junção + cabo.
	if not bool(cfg.get("no_conduit", false)) and style != "perimeter":
		var cu := length * (0.14 + 0.12 * h01(seed_v * 7 + 2))
		if _in_any(cu, openings, 0.25) or _in_any(cu, reserved, 0.2):
			cu = length - 0.55
		_box(b, fr, "metal_dark", cu, height * 0.5, 0.035, 0.055, height - 0.7, 0.035)
		_box(b, fr, "frame_dark", cu, 1.55, 0.055, 0.19, 0.25, 0.075)
		_box(b, fr, "cable", cu * 0.5, 2.86, 0.03, cu, 0.022, 0.022)

	# 7) Janelas.
	for ri in rows.size():
		var row: Array = rows[ri]
		var high: bool = bool(row[2])
		for si in slots.size():
			var su: float = float(slots[si])
			var r := h01(seed_v * 131 + ri * 37 + si * 11 + 3)
			var h_i: float = float(row[1])
			_add_window(b, fr, su, float(row[0]), win_w, h_i, r, cfg, high)
			var low_y: float = float(row[0]) - h_i * 0.5
			if not high:
				if bool(cfg.get("no_ac_ground", false)):
					continue
				if r < float(cfg.get("flower", 0.0)):
					_add_flower_box(b, fr, su, low_y, win_w, r)
				elif r > 1.0 - float(cfg.get("ac", 0.2)):
					_add_ac(b, fr, su + win_w * 0.2, low_y - 0.4)
			elif height >= 4.7 and not bool(cfg.get("no_ac", false)) and r < float(cfg.get("ac", 0.2)):
				_add_ac(b, fr, su - win_w * 0.16, float(row[0]) - h_i * 0.5 - 0.36)

	# 8) Portas enroladas grandes.
	for sp in shutter_spans:
		_add_roller_door(b, fr, float(sp[0]), float(sp[1]), float(sp[2]))

	# 9) Detalhes por prédio.
	if style == "mercado":
		for sp in _free_spans(length, openings, 0.55):
			_add_awning(b, fr, float(sp[0]), float(sp[1]))
		if length >= 7.5:
			_add_price_board(b, fr, 0.9, 1.62)
	elif style == "oficina":
		if not shutter_spans.is_empty():
			var sp0: Array = shutter_spans[0]
			var tx: float = minf(float(sp0[1]) + 0.5, length - 0.55)
			if not _in_any(tx, openings, 0.4):
				_add_tire_stack(b, fr, tx, 0.56, 3, seed_v)
				_add_tire_stack(b, fr, tx - 0.62, 0.56, 2, seed_v + 5)
	elif style == "residencia":
		if not _in_any(0.5, openings, 0.45):
			_add_potted_plant(b, fr, 0.52, 0.38)
		if not _in_any(length - 0.5, openings, 0.45):
			_add_potted_plant(b, fr, length - 0.52, 0.38)
	elif style == "patio_wall":
		_add_fence_top(b, fr, length, height)
	elif style == "perimeter":
		_add_wire_top(b, fr, length, height)
	if bool(cfg.get("pipes", false)) or style == "backalley":
		var n_pipes := int(length / 6.0)
		for i in n_pipes:
			var pu := length * float(i + 1) / float(n_pipes + 1)
			if not _in_any(pu, openings, 0.5):
				_add_pipe(b, fr, pu, height, 0.065)
		if length > 5.0:
			_box(b, fr, "metal_dark", length * 0.5, height - 0.78, 0.055, length - 0.4, 0.16, 0.11)
		var n_vents := int(length / 8.0)
		for i in n_vents:
			var vu := length * (float(i + 1) / float(n_vents + 1)) + 0.6
			if vu < length - 0.6 and not _in_any(vu, openings, 0.7) and h01(seed_v * 149 + i * 13) < 0.75:
				_add_vent(b, fr, vu, height - 1.55)

	# 10) Cartazes.
	var blocked: Array = []
	blocked.append_array(openings)
	blocked.append_array(reserved)
	if not rows.is_empty():
		for su in slots:
			blocked.append([float(su) - win_w * 0.5 - 0.1, float(su) + win_w * 0.5 + 0.1])
	blocked.append_array(shutter_spans)
	var poster_chance: float = float(cfg.get("poster", 0.4))
	var poster_max: int = int(cfg.get("poster_max", 3))
	var placed := 0
	for t in 7:
		if placed >= poster_max:
			break
		var pu2 := 0.5 + (length - 1.0) * h01(seed_v * 53 + t * 19 + 1)
		if _in_any(pu2, blocked, 0.32):
			continue
		if h01(seed_v * 59 + t * 23) < poster_chance:
			var py := 1.32 + 0.36 * h01(seed_v * 61 + t * 7)
			_add_poster(b, fr, pu2, py, h01(seed_v * 67 + t * 13))
			placed += 1

	# 11) Manchas de umidade.
	for i in 4:
		var su2 := 0.5 + (length - 1.0) * h01(seed_v * 71 + i * 29)
		_add_stain(b, fr, su2, height - 1.0 - 1.3 * h01(seed_v * 73 + i * 31), h01(seed_v * 79 + i * 17))

	# 12) Silhueta de telhado (caixa d'água + antena) recuada para dentro do lote.
	if style in ["generic", "backalley", "industrial_back", "patio_inner"]:
		_add_roof_kit(b, fr, length, height, float(seed_v))

# ---------------------------------------------------------------------------
# Portas: batentes, degrau, toldo e sinalização de cor
# ---------------------------------------------------------------------------

static func dress_door(b: Batch, d: Dictionary) -> void:
	var x: float = d["x"]
	var z: float = d["z"]
	var w: float = d["w"]
	var h: float = d["h"]
	var yaw := 90.0 if d["axis"] == "z" else 0.0
	var fr := frame(Vector3(x, 0.0, z), yaw)
	var dtype: String = str(d.get("type", "normal"))
	var accent := "door_trim_" + dtype
	if w >= 2.8:
		for sx in [-1.0, 1.0]:
			_box(b, fr, "concrete_trim", sx * (w * 0.5 + 0.16), (h + 0.25) * 0.5, 0.0, 0.32, h + 0.5, 0.62)
		_box(b, fr, "concrete_trim", 0.0, h + 0.22, 0.0, w + 0.7, 0.26, 0.66)
		_box(b, fr, accent, 0.0, h + 0.44, 0.04, w * 0.5, 0.08, 0.06)
		_box(b, fr, "frame", 0.0, h + 0.66, 0.26, 0.54, 0.16, 0.24)
		_box(b, fr, "fixture_amber", 0.0, h + 0.795, 0.26, 0.38, 0.11, 0.18)
		return
	# Batentes e verga.
	_box(b, fr, "frame", -w * 0.5 - 0.07, h * 0.5 + 0.04, 0.0, 0.14, h + 0.16, 0.30)
	_box(b, fr, "frame", w * 0.5 + 0.07, h * 0.5 + 0.04, 0.0, 0.14, h + 0.16, 0.30)
	_box(b, fr, "frame", 0.0, h + 0.10, 0.0, w + 0.28, 0.14, 0.30)
	# Faixa colorida do tipo (reforça o código de cor da porta).
	_box(b, fr, accent, 0.0, h + 0.10, 0.16, w * 0.55, 0.075, 0.03)
	# Degrau + soleira.
	_box(b, fr, "concrete_trim", 0.0, 0.05, 0.05, w + 0.46, 0.10, 0.72)
	_box(b, fr, "hazard_stripe", 0.0, 0.108, 0.14, w + 0.12, 0.018, 0.16)
	# Toldo metálico inclinado + haste.
	_rot_box(b, fr, "metal_dark", 0.0, h + 0.5, 0.30, w + 0.46, 0.055, 0.70, Vector3(0.2, 0.0, 0.0))
	_box(b, fr, accent, 0.0, h + 0.36, 0.63, w + 0.46, 0.10, 0.045)
	for sx in [-1.0, 1.0]:
		b.add_cyl_between("metal_dark", Vector3(sx * (w * 0.5 + 0.02), h + 0.03, 0.03), Vector3(sx * (w * 0.5 + 0.02), h + 0.4, 0.60), 0.022, fr, true)
	# Luminária de parede sobre a porta.
	_box(b, fr, "frame", 0.0, h + 0.86, 0.10, 0.24, 0.15, 0.16)
	_box(b, fr, "fixture_warm", 0.0, h + 0.78, 0.16, 0.16, 0.075, 0.10)

# ---------------------------------------------------------------------------
# Guarita (posto do vigia)
# ---------------------------------------------------------------------------

static func build_booth(b: Batch, bx0: float, bx1: float, bz0: float, bz1: float, y0: float, h: float) -> void:
	var cx := (bx0 + bx1) * 0.5
	var cz := (bz0 + bz1) * 0.5
	var w := bx1 - bx0
	var d := bz1 - bz0
	# Pernas de apoio dentro do footprint + travessas.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.add_box("metal_dark", Vector3(cx + sx * (w * 0.5 - 0.16), y0 * 0.5, cz + sz * (d * 0.5 - 0.16)), Vector3(0.13, y0, 0.13))
	b.add_box("metal_dark", Vector3(cx, y0 * 0.55, cz - d * 0.5 + 0.16), Vector3(w - 0.5, 0.09, 0.09))
	b.add_box("metal_dark", Vector3(cx, y0 * 0.55, cz + d * 0.5 - 0.16), Vector3(w - 0.5, 0.09, 0.09))
	b.add_box("concrete_dark", Vector3(cx, y0 - 0.06, cz), Vector3(w + 0.12, 0.12, d + 0.12))
	# Faixa de janelas na frente (voltada para a rua, z = bz0).
	var gy := y0 + h * 0.56
	b.add_box("frame_dark", Vector3(cx, gy, bz0 - 0.012), Vector3(w - 0.5, 1.02, 0.03))
	b.add_box("glass_lit", Vector3(cx, gy, bz0 - 0.03), Vector3(w - 0.68, 0.88, 0.02))
	b.add_box("frame", Vector3(cx, gy + 0.47, bz0 - 0.05), Vector3(w - 0.42, 0.07, 0.1))
	b.add_box("frame", Vector3(cx, gy - 0.47, bz0 - 0.05), Vector3(w - 0.42, 0.07, 0.1))
	b.add_box("frame", Vector3(cx, gy, bz0 - 0.05), Vector3(0.06, 0.92, 0.06))
	for sx in [-1.0, 1.0]:
		b.add_box("frame", Vector3(cx + sx * (w * 0.5 - 0.27), gy, bz0 - 0.05), Vector3(0.07, 1.02, 0.1))
	# Janela lateral (face oeste).
	b.add_box("glass_dim", Vector3(bx0 - 0.03, gy, cz), Vector3(0.02, 0.72, d - 0.9))
	b.add_box("frame", Vector3(bx0 - 0.05, gy, cz), Vector3(0.07, 0.08, d - 0.8))
	# Cobertura com beiral + chapa corrugada.
	b.add_box("metal_dark", Vector3(cx, y0 + h + 0.09, cz), Vector3(w + 0.42, 0.12, d + 0.42))
	b.add_box("corrugated", Vector3(cx, y0 + h + 0.17, cz), Vector3(w + 0.36, 0.05, d + 0.36))
	# Faixa de luz âmbar na testada da cobertura.
	b.add_box("fixture_warm", Vector3(cx, y0 + h + 0.02, bz0 - 0.2), Vector3(w - 0.5, 0.09, 0.08))
	# Luminária embaixo do beiral.
	b.add_box("frame", Vector3(cx, y0 + h - 0.05, bz0 + 0.1), Vector3(0.26, 0.12, 0.2))
	b.add_box("fixture_warm", Vector3(cx, y0 + h - 0.13, bz0 + 0.1), Vector3(0.18, 0.06, 0.14))
	# Antena + prato.
	b.add_cyl_between("metal_dark", Vector3(cx + 0.8, y0 + h + 0.18, cz - 0.35), Vector3(cx + 0.8, y0 + h + 2.0, cz - 0.35), 0.022)
	b.add_box("metal_dark", Vector3(cx + 0.8, y0 + h + 1.62, cz - 0.35), Vector3(0.7, 0.028, 0.028))
	b.add_box("metal_dark", Vector3(cx + 0.8, y0 + h + 1.84, cz - 0.35), Vector3(0.5, 0.028, 0.028))
	b.add_cyl("ac_unit", Vector3(cx + 0.5, y0 + h + 0.55, cz - 0.35), 0.28, 0.12, 0.0)
	# Escada de acesso na face leste (dentro do alinhamento da guarita).
	for rz in [-0.28, 0.28]:
		b.add_cyl_between("metal_dark", Vector3(bx1 + 0.06, 0.15, cz + rz), Vector3(bx1 + 0.06, y0 + h + 0.05, cz + rz), 0.026, Transform3D.IDENTITY, true)
	var ry := 0.45
	while ry < y0 + h - 0.1:
		b.add_box("metal_dark", Vector3(bx1 + 0.06, ry, cz), Vector3(0.045, 0.035, 0.56))
		ry += 0.4

# ---------------------------------------------------------------------------
# Lista de fachadas do mapa "Bairro Abandonado"
# ---------------------------------------------------------------------------

static func build_all(b: Batch) -> void:
	var facades: Array = [
		# --- Rua Principal, lado norte (z = -5.0, normal +z) ---
		[Vector3(-32.1, 0.0, -5.0), 0.0, 3.7, 5.0, "depot", [], 11],
		[Vector3(-28.4, 0.0, -5.0), 0.0, 6.4, 4.0, "oficina", [], 21],
		[Vector3(-20.4, 0.0, -5.0), 0.0, 8.8, 4.0, "oficina", [], 22],
		[Vector3(-7.4, 0.0, -5.0), 0.0, 6.4, 4.0, "residencia", [], 31],
		[Vector3(0.6, 0.0, -5.0), 0.0, 7.8, 4.0, "residencia", [], 32],
		[Vector3(8.4, 0.0, -5.0), 0.0, 3.2, 5.0, "generic", [], 41],
		[Vector3(12.0, 0.0, -5.0), 0.0, 4.0, 4.0, "patio_wall", [], 51],
		[Vector3(21.0, 0.0, -5.0), 0.0, 11.1, 4.0, "patio_wall", [], 52],
		# --- Rua Principal, lado sul (z = 5.0, normal -z) ---
		[Vector3(-11.6, 0.0, 5.0), 180.0, 10.8, 4.0, "mercado", [], 61],
		[Vector3(-24.0, 0.0, 5.0), 180.0, 8.4, 4.0, "mercado", [], 62],
		[Vector3(8.0, 0.0, 5.0), 180.0, 6.4, 4.0, "garagem", [], 71],
		[Vector3(0.0, 0.0, 5.0), 180.0, 8.0, 4.0, "garagem", [], 72],
		[Vector3(32.1, 0.0, 5.0), 180.0, 20.1, 5.0, "generic", [], 81],
		# --- Becos e pátio, faces voltadas para +x ---
		[Vector3(-11.6, 0.0, -22.4), 90.0, 5.7, 5.0, "backalley", [], 91],
		[Vector3(-11.6, 0.0, -5.0), 90.0, 17.4, 4.0, "backalley", [[10.4, 12.0]], 92],
		[Vector3(12.0, 0.0, -23.4), 90.0, 4.6, 4.0, "patio_inner", [], 93],
		[Vector3(11.6, 0.0, -5.0), 90.0, 18.4, 5.0, "patio_inner", [], 94],
		[Vector3(8.0, 0.0, 20.0), 90.0, 14.6, 4.0, "backalley", [], 95],
		[Vector3(-12.0, 0.0, 19.8), 90.0, 14.4, 4.0, "backalley", [], 96],
		[Vector3(12.0, 0.0, 24.0), 90.0, 19.0, 5.0, "backalley", [], 97],
		# --- Faces voltadas para -x ---
		[Vector3(32.1, 0.0, -28.0), -90.0, 33.0, 4.0, "perimeter", [], 101],
		[Vector3(-7.4, 0.0, -23.4), -90.0, 18.4, 4.0, "backalley", [], 102],
		[Vector3(11.6, 0.0, -28.0), -90.0, 4.6, 4.0, "backalley", [[1.4, 3.4]], 103],
		# --- Fundos voltados para +z (viela sul e corredor norte) ---
		[Vector3(-32.1, 0.0, 20.4), 0.0, 6.1, 4.0, "backalley", [], 111],
		[Vector3(-24.4, 0.0, 20.4), 0.0, 12.8, 4.0, "backalley", [], 112],
		[Vector3(-8.0, 0.0, 20.4), 0.0, 8.0, 4.0, "backalley", [], 113],
		[Vector3(1.6, 0.0, 20.4), 0.0, 6.4, 4.0, "backalley", [], 114],
		[Vector3(-11.6, 0.0, -28.1), 0.0, 33.1, 4.0, "perimeter", [], 115],
		[Vector3(24.5, 0.0, -28.1), 0.0, 7.6, 4.0, "perimeter", [], 116],
		# --- Fundos voltados para -z ---
		[Vector3(12.0, 0.0, 24.0), 180.0, 43.5, 5.0, "industrial_back", [], 121],
		[Vector3(8.4, 0.0, -23.4), 180.0, 4.8, 4.0, "backalley", [], 122],
		[Vector3(2.0, 0.0, -23.4), 180.0, 9.4, 4.0, "backalley", [], 123],
		[Vector3(11.6, 0.0, -23.4), 180.0, 3.2, 5.0, "backalley", [], 124],
		# --- Muro oeste junto ao Portão Principal ---
		[Vector3(-32.1, 0.0, 5.0), 90.0, 3.0, 4.0, "perimeter", [], 131],
		[Vector3(-32.1, 0.0, -2.0), 90.0, 3.0, 4.0, "perimeter", [], 132],
	]
	for f in facades:
		build_facade(b, f[0], float(f[1]), float(f[2]), float(f[3]), str(f[4]), f[5], int(f[6]))
