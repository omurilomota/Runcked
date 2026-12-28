extends SceneTree
## Roda uma partida só com bots e imprime a linha do tempo de eventos.
## Uso: godot --headless --path . --script res://tests/trace_match.gd -- <seed> [human=0/1]

const CFG = preload("res://scripts/autoload/game_config.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

func _initialize() -> void:
	var seed_v := 42
	var humans: Array = []
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		seed_v = int(args[0])
	if args.size() > 1 and args[1] == "human":
		humans = [0]
	var sim = MatchSim.new()
	sim.setup(seed_v, ["Você", "Bot A2", "Bot B1", "Bot B2"], humans)
	print("seed=%d spawns: crowbar=%s key=%s" % [seed_v, str(sim.item_spawn["crowbar"]), str(sim.item_spawn["key"])])
	var dt := 1.0 / 30.0
	var ticks := 0
	while not sim.finished and ticks < int(CFG.MATCH_TIME / dt) + 10:
		sim.step(dt)
		ticks += 1
		for e in sim.events:
			if e["type"] in ["pickup", "door", "door_force", "alarm", "captured", "rescued", "auto_released", "escaped", "hide", "unhide", "stun_guard", "stun_player", "match_end"]:
				var who := ""
				if e.has("pid") and e["type"] != "noise":
					var p = sim.player_by_id(int(e["pid"]))
					who = " " + str(p.get("name", "?"))
				print("  t=%6.1f %s%s %s" % [sim.time, e["type"], who, str(e.get("item", e.get("door", e.get("by", ""))))])
		sim.events.clear()
	print("FIM t=%.1f finished=%s winner=%d reason=%s A=%d B=%d" % [sim.time, str(sim.finished), sim.winner, sim.finish_reason, sim.count_escaped(0), sim.count_escaped(1)])
	quit(0)
