extends SceneTree
## Measures AI strength: one challenger against three opponents, seats rotated.
## godot --headless --path . --script res://tests/ai_tournament.gd -- <challenger> <field> <matches>

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var ch := int(a[0])
	var field := int(a[1])
	var matches := int(a[2])
	var total := 0
	var sq := 0.0
	var wins := 0
	var hands := 0
	var dealt := 0
	var value := 0
	var field_wins := 0
	var field_value := 0
	for g in matches:
		var me := g % 4
		var ais: Array[AIPlayer] = []
		for s in 4:
			ais.append(AIPlayer.new((ch if s == me else field) as AIPlayer.Level, g * 4 + s))
		for i in range(3, a.size()):
			var kv := a[i].split("=")
			ais[me].set(kv[0], float(kv[1]))
		var tm := TurnManager.new()
		tm.start_match(int(OS.get_environment("SEED_BASE") if OS.has_environment("SEED_BASE") else "9000") + g / 4, 16)
		while tm.phase != TurnManager.Phase.MATCH_OVER:
			if tm.phase == TurnManager.Phase.HAND_OVER:
				var r := tm.last_result
				hands += 1
				sq += pow(r["delta"][me], 2)
				if r["winner"] == me:
					wins += 1
					value += r["score"]["points"]
				elif r["winner"] >= 0:
					field_wins += 1
					field_value += r["score"]["points"]
					if r["responsible"] == me:
						dealt += 1
				tm.next_hand()
				continue
			for s in 4:
				var v := tm.view_for(s)
				if not v["actions"].is_empty():
					tm.submit(s, ais[s].decide(v))
					break
		total += tm.scores[me]
	print(" ".join(a.slice(3)), " challenger %d vs %d: %d hands, %.2f points/hand (se %.2f), win %.1f%% avg %.1f, responsible %.1f%%, field win %.1f%% each avg %.1f" % [
		ch, field, hands, float(total) / hands, sqrt(sq / hands) / sqrt(hands), 100.0 * wins / hands, float(value) / maxi(1, wins),
		100.0 * dealt / hands, 100.0 * field_wins / hands / 3.0, float(field_value) / maxi(1, field_wins)])
	quit()
