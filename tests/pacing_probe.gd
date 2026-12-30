extends SceneTree
## Sonda de ritmo: roda partidas só com bots (4 bots, sem humano) e mede a duração
## até a primeira extração, alarmes, capturas, ferramentas pegas e velocidade média.
## Uso: godot --headless --path . --script res://tests/pacing_probe.gd [-- <inicio> <qtd> [mapa]]
## O mapa é opcional ("escola" por padrão; "bairro" para o mapa clássico).
## Falha (exit 1) se a mediana sair de [150, 240] s, se alguma partida acabar < 30 s,
## se as capturas passarem de 22 por partida ou se mais de 10 de 30 partidas terminarem
## sem todos escaparem (tempo esgotado). Alvos calibrados para a v0.7.0 (fim da corrida
## do primeiro: a partida só termina quando todos escapam ou o tempo acaba; canal longo
## e barulhento com a luz ligada; blecaute no quadro de energia).

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

const DT := 1.0 / 30.0
const TARGET_MIN_MEDIAN := 150.0
const TARGET_MAX_MEDIAN := 240.0
const TARGET_MIN_DURATION := 30.0
const TARGET_MAX_TIMEOUTS := 10
const TARGET_MAX_CAPTURES := 22.0
const TOOL_TYPES := ["key", "crowbar", "cutter"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var first_seed := 1
	var seed_count := 30
	var map_id := MapRegistry.DEFAULT_MAP
	var nums: Array = []
	for a in args:
		var s := str(a)
		if s == "escola" or s == "bairro":
			map_id = s
		else:
			nums.append(int(s))
	if nums.size() >= 1:
		first_seed = int(nums[0])
	if nums.size() >= 2:
		seed_count = int(nums[1])

	var rows: Array = []
	for i in seed_count:
		rows.append(_run_seed(first_seed + i, map_id))

	print("")
	print("=== RITMO: %d seeds, 4 bots, sem humano, mapa=%s ===" % [seed_count, map_id])
	print("seed | duracao | motivo      | escap | alarmes | blecautes | capturas | sabotagens | ferramentas | vel_bots")
	for r in rows:
		print("%4d | %6.1fs | %-11s | %5d | %7d | %9d | %8d | %10d | %11d | %.2f m/s" % [
			r["seed"], r["duration"], r["reason"], r["escaped"], r["alarms"], r["blackouts"], r["captures"], r["sabotages"],
			r["tool_pickups"], r["mean_speed"]])

	var durations: Array = []
	var total_escaped := 0
	var total_alarms := 0
	var total_blackouts := 0
	var total_captures := 0
	var total_sabotages := 0
	var total_pickups := 0
	var total_speed := 0.0
	var timeouts := 0
	for r in rows:
		durations.append(float(r["duration"]))
		total_escaped += int(r["escaped"])
		total_alarms += int(r["alarms"])
		total_blackouts += int(r["blackouts"])
		total_captures += int(r["captures"])
		total_sabotages += int(r["sabotages"])
		total_pickups += int(r["tool_pickups"])
		total_speed += float(r["mean_speed"])
		if str(r["reason"]) != "all_escaped":
			timeouts += 1
	durations.sort()
	var n: int = durations.size()
	var d_min: float = durations[0]
	var d_max: float = durations[n - 1]
	var d_median: float = _percentile(durations, 0.5)
	var d_p90: float = _percentile(durations, 0.9)
	var d_mean := 0.0
	for d in durations:
		d_mean += d
	d_mean /= float(n)

	print("")
	print("duracao: min=%.1fs  mediana=%.1fs  p90=%.1fs  max=%.1fs  media=%.1fs" % [d_min, d_median, d_p90, d_max, d_mean])
	print("escapados/partida: %.2f   alarmes/partida: %.2f   blecautes/partida: %.2f   capturas/partida: %.2f   sabotagens/partida: %.2f   ferramentas/partida: %.2f   vel_media_bots: %.2f m/s" % [
		float(total_escaped) / n, float(total_alarms) / n, float(total_blackouts) / n, float(total_captures) / n, float(total_sabotages) / n, float(total_pickups) / n, total_speed / n])
	print("partidas sem extracao (tempo esgotado): %d" % timeouts)

	var captures_per_match: float = float(total_captures) / n
	var ok_median: bool = d_median >= TARGET_MIN_MEDIAN and d_median <= TARGET_MAX_MEDIAN
	var ok_min: bool = d_min >= TARGET_MIN_DURATION
	var ok_timeouts: bool = timeouts <= TARGET_MAX_TIMEOUTS
	var ok_captures: bool = captures_per_match < TARGET_MAX_CAPTURES
	print("[%s] mediana %.1fs dentro de [%.0f, %.0f]s" % ["OK" if ok_median else "FALHA", d_median, TARGET_MIN_MEDIAN, TARGET_MAX_MEDIAN])
	print("[%s] menor duracao %.1fs >= %.0fs" % ["OK" if ok_min else "FALHA", d_min, TARGET_MIN_DURATION])
	print("[%s] tempo esgotado em %d partidas (<= %d)" % ["OK" if ok_timeouts else "FALHA", timeouts, TARGET_MAX_TIMEOUTS])
	print("[%s] capturas %.2f por partida (< %.0f)" % ["OK" if ok_captures else "FALHA", captures_per_match, TARGET_MAX_CAPTURES])
	if ok_median and ok_min and ok_timeouts and ok_captures:
		print("=== RITMO: PASSOU ===")
		quit(0)
	else:
		print("=== RITMO: FALHOU ===")
		quit(1)

func _percentile(sorted: Array, q: float) -> float:
	var n: int = sorted.size()
	if n == 0:
		return 0.0
	var pos: float = clampf(q, 0.0, 1.0) * float(n - 1)
	var lo: int = int(floor(pos))
	var hi: int = int(ceil(pos))
	if lo == hi:
		return float(sorted[lo])
	var frac: float = pos - float(lo)
	return float(sorted[lo]) * (1.0 - frac) + float(sorted[hi]) * frac

func _run_seed(seed_v: int, map_id: String = MapRegistry.DEFAULT_MAP) -> Dictionary:
	var sim = MatchSim.new()
	sim.setup(seed_v, ["Bot 1", "Bot 2", "Bot 3", "Bot 4"], [], map_id)
	var max_ticks := int(CFG.MATCH_TIME / DT) + 10
	var prev_pos: Array = []
	for p in sim.players:
		prev_pos.append(p["pos"])
	var alarms := 0
	var blackouts := 0
	var captures := 0
	var sabotages := 0
	var tool_pickups := 0
	var dist_total := 0.0
	var active_time := 0.0
	var ticks := 0
	while not sim.finished and ticks < max_ticks:
		sim.step(DT)
		ticks += 1
		for e in sim.events:
			match str(e["type"]):
				"alarm":
					alarms += 1
				"blackout":
					blackouts += 1
				"captured":
					captures += 1
				"sabotage":
					sabotages += 1
				"pickup":
					if TOOL_TYPES.has(str(e["item"])):
						tool_pickups += 1
		sim.events.clear()
		for i in sim.players.size():
			var p: Dictionary = sim.players[i]
			if p["mode"] == "escaped":
				continue
			active_time += DT
			var d: float = Geom.dxz(p["pos"], prev_pos[i])
			if d < 2.0:
				dist_total += d
			prev_pos[i] = p["pos"]
	var mean_speed: float = dist_total / active_time if active_time > 0.0 else 0.0
	var duration: float = sim.time if sim.finish_reason == "all_escaped" else maxf(sim.time, CFG.MATCH_TIME)
	return {
		"seed": seed_v,
		"duration": duration,
		"reason": str(sim.finish_reason),
		"escaped": sim.count_escaped(),
		"alarms": alarms,
		"blackouts": blackouts,
		"captures": captures,
		"sabotages": sabotages,
		"tool_pickups": tool_pickups,
		"mean_speed": mean_speed,
	}
