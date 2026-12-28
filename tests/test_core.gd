extends SceneTree
## Rules, scoring, claims, persistence and full simulated matches.
## godot --headless --path . --script res://tests/test_core.gd

var passed := 0
var failed := 0


func _initialize() -> void:
	for t: String in [
		"test_wall", "test_official_scores", "test_every_pattern_is_covered", "test_invalid_hands",
		"test_all_shapes_random", "test_shanten_against_bruteforce", "test_payment", "test_immunity",
		"test_claim_priority", "test_robbing_kong", "test_last_discard", "test_wall_exhaustion",
		"test_view_hides_information", "test_save_resume", "test_simulated_matches", "test_custom_rule_set",
	]:
		var before := failed
		var t0 := Time.get_ticks_msec()
		if call(t) != true:
			failed += 1
			printerr("FAIL %s: did not finish" % t)
		print("%s %s (%d ms)" % ["ok  " if failed == before else "FAIL", t, Time.get_ticks_msec() - t0])
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL " + label)


func eq(a: Variant, b: Variant, label: String) -> void:
	check(a == b, "%s: got %s, expected %s" % [label, a, b])


## melds: Array of [kind, "123m"]. win: "5m" must also be present in `hand`.
func score(hand: String, win: String, melds: Array = [], opts: Dictionary = {}) -> Dictionary:
	var used := {}
	var ms: Array[Meld] = []
	for m: Array in melds:
		ms.append(Meld.make(m[0], TileManager.types_to_ids(TileManager.parse_types(m[1]), used)))
	var ids := TileManager.types_to_ids(TileManager.parse_types(hand), used)
	var wt := TileManager.parse_types(win)[0]
	var wid := -1
	for id in ids:
		if id >> 2 == wt:
			wid = id
	var ctx := {"concealed": ids, "melds": ms, "win_tile": wid, "self_draw": false, "seat_wind": 0}
	ctx.merge(opts, true)
	return ScoringEngine.evaluate(ctx)


var seen_patterns := {}

func expect(label: String, r: Dictionary, points: int, ids: Array) -> void:
	if r.is_empty():
		check(false, label + ": not recognised as a win")
		return
	var got: Array = []
	for p: Dictionary in r["patterns"]:
		seen_patterns[p["id"]] = true
		for i: int in p["count"]:
			got.append(p["id"])
	got.sort()
	ids.sort()
	eq(r["points"], points, label + " points " + str(got))
	eq(got, ids, label + " patterns")


func test_wall() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := WallManager.new()
	w.build(rng)
	eq(w.tiles.size(), 136, "tile count")
	var c := TileManager.counts_of(w.tiles)
	for t in 34:
		eq(c[t], 4, "four copies of type %d" % t)
	eq(w.remaining(), 122, "live wall")
	w.draw_supplement()
	eq(w.remaining(), 121, "supplement keeps the dead wall constant")
	var names := {}
	for t in 34:
		names[TileManager.chinese_of(t)] = true
	eq(names.size(), 34, "distinct names")
	return true


func test_official_scores() -> bool:
	var CH := Meld.Kind.CHI
	var PO := Meld.Kind.PONG
	var KE := Meld.Kind.KONG_EXPOSED
	var KC := Meld.Kind.KONG_CONCEALED
	var SD := {"self_draw": true}
	expect("chicken", score("456p 222s 99p 234m", "4p", [[CH, "123s"]]), 1, ["chicken"])
	expect("pinfu", score("234m 567p 345s 678s 22p", "4m"), 15, ["all_sequences", "concealed_hand", "no_terminals"])
	expect("open run hand", score("567p 345s 678s 22p", "5p", [[CH, "123m"]]), 5, ["all_sequences"])
	expect("mixed one-suit", score("234m 567m 999m 33z", "2m", [[PO, "222z"]]), 40, ["mixed_one_suit"])
	expect("pure one-suit", score("234m 567m 888m 99m", "2m", [[CH, "123m"]]), 80, ["pure_one_suit"])
	expect("nine gates", score("1112345678999m 5m", "5m"), 480, ["nine_gates"])
	expect("not nine gates (wrong wait)", score("1112345678999m 5m", "1m"), 85, ["pure_one_suit", "concealed_hand"])
	expect("value honor dragon", score("234m 567p 11p 678s", "2m", [[PO, "555z"]]), 10, ["value_honor"])
	expect("value honor seat wind", score("234m 567p 11p 678s", "2m", [[PO, "111z"]]), 10, ["value_honor"])
	expect("other wind is worthless", score("234m 567p 11p 678s", "2m", [[PO, "222z"]]), 1, ["chicken"])
	expect("small three dragons", score("234m 567p 77z", "2m", [[PO, "555z"], [PO, "666z"]]), 60, ["small_three_dragons", "value_honor", "value_honor"])
	expect("big three dragons", score("234m 22p", "2m", [[PO, "555z"], [PO, "666z"], [PO, "777z"]]), 160, ["big_three_dragons", "value_honor", "value_honor", "value_honor"])
	expect("small three winds", score("234m 567p 44z", "2m", [[PO, "222z"], [PO, "333z"]]), 30, ["small_three_winds"])
	expect("big three winds", score("234m 22p", "2m", [[PO, "222z"], [PO, "333z"], [PO, "444z"]]), 120, ["big_three_winds"])
	expect("small four winds", score("234m 11z", "2m", [[PO, "222z"], [PO, "333z"], [PO, "444z"]]), 320, ["small_four_winds"])
	expect("big four winds", score("22p", "2p", [[PO, "111z"], [PO, "222z"], [PO, "333z"], [PO, "444z"]]), 400, ["big_four_winds"])
	expect("all honors", score("11z", "1z", [[PO, "222z"], [PO, "333z"], [PO, "555z"], [PO, "666z"]]), 320, ["all_honors"])
	expect("all triplets", score("444p 99s", "4p", [[PO, "222m"], [PO, "777s"], [PO, "555p"]]), 30, ["all_triplets"])
	expect("two concealed", score("444p 777s 99m 123m", "1m", [[CH, "123s"]]), 5, ["two_concealed_triplets"])
	expect("discard spoils the triplet", score("444p 777s 99m 123m", "4p", [[CH, "123s"]]), 1, ["chicken"])
	expect("three concealed", score("444p 777s 222m 99m", "9m", [[CH, "123s"]]), 30, ["three_concealed_triplets"])
	expect("four concealed", score("444p 777s 222m 888m 99s", "9s"), 160, ["four_concealed_triplets", "all_triplets", "concealed_hand"])
	expect("one kong", score("234m 567p 11p 678s", "2m", [[KE, "2222z"]]), 5, ["one_kong"])
	expect("concealed kong keeps the hand concealed", score("234m 567p 11p 678s", "2m", [[KC, "2222z"]]), 10, ["one_kong", "concealed_hand"])
	expect("two kong", score("234m 567p 11p", "2m", [[KE, "2222z"], [KE, "9999s"]]), 20, ["two_kong"])
	expect("three kong", score("234m 11p", "2m", [[KE, "2222z"], [KE, "9999s"], [KE, "7777p"]]), 120, ["three_kong"])
	expect("four kong", score("11p", "1p", [[KE, "2222z"], [KE, "9999s"], [KE, "7777p"], [KE, "3333m"]]), 480, ["four_kong"])
	expect("two identical", score("223344m 777p 99s", "2m", [[CH, "123s"]]), 10, ["two_identical"])
	expect("two identical twice", score("223344m 667788p 99s", "2m"), 70, ["two_identical_twice", "all_sequences", "concealed_hand"])
	expect("three identical", score("222333444m 99s", "2m", [[CH, "123s"]]), 125, ["three_identical", "all_sequences"])
	expect("four identical", score("2222333344445 5m".replace(" ", ""), "5m"), 480, ["four_identical"])
	expect("three similar sequences", score("234m 234p 777p 99s", "7p", [[CH, "234s"]]), 35, ["three_similar_sequences"])
	expect("small three similar triplets", score("33s 678m 456p", "6m", [[PO, "333m"], [PO, "333p"]]), 35, ["small_three_similar", "no_terminals"])
	expect("three similar triplets", score("99s 678m", "6m", [[PO, "333m"], [PO, "333p"], [PO, "333s"]]), 120, ["three_similar_triplets"])
	expect("nine-tile straight", score("456m 789m 555p 22s", "5p", [[CH, "123m"]]), 40, ["nine_tile_straight"])
	expect("three consecutive", score("99s 678p", "6p", [[PO, "333m"], [PO, "444m"], [PO, "555m"]]), 100, ["three_consecutive"])
	expect("four consecutive", score("99s", "9s", [[PO, "333m"], [PO, "444m"], [PO, "555m"], [PO, "666m"]]), 230, ["four_consecutive", "all_triplets"])
	expect("mixed lesser", score("789p 123s 99m", "7p", [[CH, "123m"], [PO, "222z"]]), 40, ["mixed_lesser"])
	expect("pure lesser", score("789p 123s 99m", "7p", [[CH, "123m"], [PO, "111p"]]), 50, ["pure_lesser"])
	expect("mixed greater", score("999p 33z", "3z", [[PO, "111m"], [PO, "222z"], [PO, "111s"]]), 130, ["mixed_greater", "all_triplets"])
	expect("pure greater", score("999p 99m", "9m", [[PO, "111m"], [PO, "999s"], [PO, "111p"]]), 400, ["pure_greater"])
	expect("seven pairs", score("1133m 5577p 2244s 66z", "6z"), 30, ["seven_pairs"])
	expect("seven pairs, simples", score("2233m 5577p 2244s 66s", "6s"), 35, ["seven_pairs", "no_terminals"])
	expect("seven pairs, one suit", score("11224455778899m", "2m"), 110, ["seven_pairs", "pure_one_suit"])
	expect("runs beat seven pairs in one suit", score("11223355778899m", "2m"), 150, ["two_identical_twice", "all_sequences", "concealed_hand", "pure_one_suit"])
	expect("seven pairs, four alike", score("1111m 5577p 2244s 66z", "6z"), 30, ["seven_pairs"])
	expect("two doubled runs beat seven pairs", score("223344m 556677p 88p", "8p"), 75, ["two_identical_twice", "all_sequences", "concealed_hand", "no_terminals"])
	expect("thirteen terminals", score("19m 19p 19s 12345677z", "7z"), 160, ["thirteen_terminals"])
	expect("blessing of heaven", score("234m 567p 345s 678s 22p", "4m", [], {"self_draw": true, "heaven": true}), 170, ["blessing_heaven", "all_sequences", "concealed_hand", "no_terminals"])
	expect("blessing of earth", score("234m 567p 345s 678s 22p", "4m", [], {"earth": true}), 170, ["blessing_earth", "all_sequences", "concealed_hand", "no_terminals"])
	expect("final draw", score("567p 345s 678s 22p", "5p", [[CH, "123m"]], {"self_draw": true, "last_tile": true}), 15, ["all_sequences", "final_draw"])
	expect("final discard", score("567p 345s 678s 22p", "5p", [[CH, "123m"]], {"last_tile": true}), 15, ["all_sequences", "final_discard"])
	expect("win on kong", score("234m 567p 11p 678s", "2m", [[KE, "2222z"]], {"self_draw": true, "kong_draw": true}), 15, ["one_kong", "win_on_kong"])
	expect("robbing a kong", score("567p 345s 678s 22p", "5p", [[CH, "123m"]], {"robbing": true}), 15, ["all_sequences", "robbing_kong"])
	var capped := score("234m 77z", "2m", [[PO, "555z"], [PO, "666z"], [PO, "111z"]], SD)
	eq(capped["points"], 110, "honitsu with small three dragons")
	var compound := score("555m 99m", "5m", [[PO, "222m"], [PO, "333m"], [PO, "444m"]], SD)
	eq(compound["points"], 310, "four consecutive + pure + triplets")
	var limit := score("555m 666m 77m", "7m", [[KC, "3333m"], [KC, "4444m"]], SD)
	eq(limit["points"], 320, "compound limit")
	check(limit["limit"], "limit flag")
	return true


func test_every_pattern_is_covered() -> bool:
	eq(ScoringEngine.PATTERNS.size(), 45, "44 official patterns plus the chicken hand")
	for id: String in ScoringEngine.PATTERNS:
		check(seen_patterns.has(id), "pattern exercised: " + id)
	return true


func test_invalid_hands() -> bool:
	for h: String in ["1234567p 345s 678s 2p", "1122m 5577p 2244s 6z 5z", "19m 19p 19s 1234566m", "234m 567p 345s 678s 2p 3p",
			"890m 111p 222p 333p 4p 5p", "123m 123p 123s 12z 123z", "912m 555p 666p 777p 11s"]:
		check(score(h, h.substr(0, 1) + h[h.find("m") if h.find("m") > 0 and h.find("m") < 9 else h.find("p")]).is_empty(), "rejected: " + h)
	check(not MahjongRulesEngine.is_winning(TileManager.counts_of(TileManager.types_to_ids(TileManager.parse_types("234m 567p 345s 22p"))), 0), "11 tiles need a declared set")
	return true


## Build random legal wins and confirm they are found; perturb and compare with a brute-force check.
func test_all_shapes_random() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var built := 0
	while built < 1500:
		var c := PackedInt32Array()
		c.resize(34)
		for i in 4:
			if rng.randf() < 0.5:
				c[rng.randi_range(0, 33)] += 3
			else:
				var b := rng.randi_range(0, 2) * 9 + rng.randi_range(0, 6)
				for x in 3:
					c[b + x] += 1
		c[rng.randi_range(0, 33)] += 2
		if Array(c).max() > 4:
			continue
		built += 1
		if not MahjongRulesEngine.is_winning(c, 0) or MahjongRulesEngine.shanten(c, 0) != -1 or MahjongRulesEngine.decompose(c).is_empty():
			check(false, "random win missed %s" % c)
		var from := -1
		for t in 34:
			if c[t] > 0:
				from = t
		var to := rng.randi_range(0, 33)
		if c[to] < 4 and to != from:
			c[from] -= 1
			c[to] += 1
			if MahjongRulesEngine.is_winning(c, 0) != (MahjongRulesEngine.shanten(c, 0) == -1):
				check(false, "win test and shanten disagree %s" % c)
	check(true, "random wins")
	return true


func test_shanten_against_bruteforce() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Ready (0) must agree with an exhaustive search for waits.
	for i in 1500:
		var c := PackedInt32Array()
		c.resize(34)
		var n := 0
		var span := 9 if i % 2 == 0 else 14
		while n < 13:
			var t := rng.randi_range(0, span)
			if c[t] < 4:
				c[t] += 1
				n += 1
		var ready := false
		var p := c.duplicate()
		for t in 34:
			p[t] += 1
			if MahjongRulesEngine.is_winning(p, 0):
				ready = true
			p[t] -= 1
		if ready != (MahjongRulesEngine.shanten(c, 0) == 0):
			check(false, "shanten 0 mismatch %s" % c)
	check(true, "shanten agrees")
	return true


func test_payment() -> bool:
	var z := ZungJungRules.new()
	eq(z.settle(70, 0, 2), [210, -25, -160, -25] as Array[int], "official 70 point example")
	eq(z.settle(25, 1, 3), [-25, 75, -25, -25] as Array[int], "25 or less is shared")
	eq(z.settle(40, 3, -1), [-40, -40, -40, 120] as Array[int], "self-draw")
	eq(z.settle(320, 0, 1), [960, -910, -25, -25] as Array[int], "limit")
	return true


func test_immunity() -> bool:
	var z := ZungJungRules.new()
	var L := func(rows: Array) -> Array: return rows.map(func(r: Array) -> Dictionary: return {"seat": r[0], "tile": r[1] * 4})
	eq(z.responsible_for(0, 2, 5, L.call([[0, 9], [1, 3], [2, 5]])), 2, "plain discard")
	eq(z.responsible_for(0, 2, 5, L.call([[0, 9], [1, 5], [2, 5]])), 1, "first to release it this turn pays")
	eq(z.responsible_for(0, 2, 5, L.call([[1, 5], [0, 9], [1, 3], [2, 5]])), 2, "older discards do not count")
	eq(z.responsible_for(0, 2, 5, L.call([[0, 5], [1, 3], [2, 5]])), -1, "winner just discarded it")
	return true


## Rigs a position: seat 0 is about to discard `tile`.
func rig(tile: String, hand1: String, hand2: String, hand3: String) -> TurnManager:
	var tm := TurnManager.new()
	tm.start_match(1)
	var used := {}
	var t := TileManager.types_to_ids(TileManager.parse_types(tile), used)
	var hs: Array = [hand1, hand2, hand3].map(func(h: String) -> Array: return TileManager.types_to_ids(TileManager.parse_types(h), used))
	var filler: Array[int] = []
	for id in range(135, -1, -1):
		if not used.has(id) and filler.size() < 13:
			filler.append(id)
			used[id] = true
	filler.append(t[0])
	tm.hands = [filler, hs[0], hs[1], hs[2]]
	var rest: Array[int] = []
	for id in 136:
		if not used.has(id):
			rest.append(id)
	# Keep the live wall length: drawn tiles in front, everything unseen behind.
	var front: Array[int] = []
	for h: Array in tm.hands:
		front.append_array(h)
	tm.wall.tiles.assign(front + rest)
	tm.wall.head = front.size()
	tm.wall.tail = 136
	tm.drawn = t[0]
	return tm


func types_of(actions: Array) -> Array:
	var out: Array = []
	for a: Dictionary in actions:
		if not out.has(a["type"]):
			out.append(a["type"])
	return out


func test_claim_priority() -> bool:
	# 5m: seat 1 can chi, seat 2 can pong, seat 3 can win.
	var tm := rig("5m", "46m 1379p 1379s 123z", "55m 2468p 2468s 124z", "34m 234p 567p 234s 99s")
	check(tm.submit(0, {"type": "discard", "tile": tm.drawn}), "discard accepted")
	eq(types_of(tm.legal_actions(1)), ["chi", "pass"], "next player may chi")
	eq(types_of(tm.legal_actions(2)), ["pong", "pass"], "across may pong only")
	eq(types_of(tm.legal_actions(3)), ["hu", "pass"], "left may win, not chi")
	tm.submit(1, tm.legal_actions(1)[0])
	eq(tm.phase, TurnManager.Phase.CLAIMS, "chi waits for higher claims")
	tm.submit(2, {"type": "pong"})
	eq(tm.phase, TurnManager.Phase.CLAIMS, "pong waits for a possible win")
	tm.submit(3, {"type": "pass"})
	eq(tm.melds[2].size(), 1, "pong beats chi")
	eq(tm.current, 2, "pong player discards next")
	eq(types_of(tm.legal_actions(2)), ["discard"], "no kong or win right after a claim")
	check(not tm.submit(1, {"type": "discard", "tile": tm.hands[1][0]}), "out-of-turn discard refused")
	check(not tm.submit(2, {"type": "discard", "tile": tm.hands[1][0]}), "cannot discard someone else's tile")
	# Two winners: nearest to the discarder intercepts.
	var t2 := rig("5m", "46m 234p 567p 234s 88s", "34m 345p 678p 345s 77s", "1379m 1379p 1379s 1z")
	t2.submit(0, {"type": "discard", "tile": t2.drawn})
	t2.submit(2, {"type": "hu"})
	eq(t2.phase, TurnManager.Phase.CLAIMS, "farther winner waits")
	t2.submit(1, {"type": "hu"})
	eq(t2.last_result.get("winner"), 1, "nearest winner takes it")
	eq(t2.last_result["score"]["patterns"].any(func(p: Dictionary) -> bool: return p["id"] == "blessing_earth"), true, "win on dealer's first discard")
	eq(t2.scores.reduce(func(a: int, b: int) -> int: return a + b), 0, "scores sum to zero")
	return true


func test_robbing_kong() -> bool:
	var tm := rig("9p", "34m 234p 678p 234s 99s", "1379m 2468p 1379s 1z", "258m 1379p 1468s 23z")
	# Seat 0 already has an exposed pong of 5m and draws the fourth.
	var five: Array[int] = [16, 17, 18]
	tm.hands[0] = [19] as Array[int] + tm.hands[0].filter(func(id: int) -> bool: return not (id in [16, 17, 18, 19])).slice(0, 10)
	tm.melds[0] = [Meld.make(Meld.Kind.PONG, five, 16, 2)] as Array[Meld]
	tm.drawn = 19
	check(types_of(tm.legal_actions(0)).has("kong_added"), "added kong offered")
	tm.submit(0, {"type": "kong_added", "tile": 19})
	eq(types_of(tm.legal_actions(1)), ["hu", "pass"], "only a win can take the tile")
	tm.submit(1, {"type": "hu"})
	eq(tm.last_result["winner"], 1, "robbed")
	eq(tm.last_result["responsible"], 0, "kong player pays")
	check(tm.last_result["score"]["patterns"].any(func(p: Dictionary) -> bool: return p["id"] == "robbing_kong"), "bonus scored")
	return true


func test_last_discard() -> bool:
	var tm := rig("5m", "46m 1379p 1379s 123z", "55m 2468p 2468s 124z", "34m 234p 567p 234s 99s")
	tm.wall.head = tm.wall.tail - tm.wall.dead_wall
	check(not types_of(tm.legal_actions(0)).has("kong_concealed"), "no kong without a replacement tile")
	tm.submit(0, {"type": "discard", "tile": tm.drawn})
	eq(types_of(tm.legal_actions(1)), [], "last discard cannot be claimed for chi")
	eq(types_of(tm.legal_actions(3)), ["hu", "pass"], "last discard can be won")
	tm.submit(3, {"type": "pass"})
	eq(tm.last_result["type"], "draw", "hand ends without a winner")
	return true


func test_wall_exhaustion() -> bool:
	var tm := TurnManager.new()
	tm.start_match(3)
	var guard := 0
	while tm.phase != TurnManager.Phase.HAND_OVER and guard < 1000:
		guard += 1
		for s in 4:
			var a := tm.legal_actions(s)
			if not a.is_empty():
				tm.submit(s, {"type": "pass"} if tm.phase == TurnManager.Phase.CLAIMS else a[-1])
				break
	eq(tm.last_result["type"], "draw", "drawn hand")
	eq(tm.wall.remaining(), 0, "wall empty")
	eq(tm.scores, [0, 0, 0, 0] as Array[int], "nobody pays")
	eq(tm.wall.tail - tm.wall.head, 14, "14 tiles left")
	var d := tm.dealer
	tm.next_hand()
	eq(tm.dealer, (d + 1) % 4, "deal passes every hand")
	return true


func test_view_hides_information() -> bool:
	var tm := TurnManager.new()
	tm.start_match(11)
	for s in 4:
		var text := var_to_str(tm.view_for(s))
		check(not tm.view_for(s).has("hands") and not text.contains("rng"), "no hidden keys")
		# Replacing every hidden tile must not change the view at all.
		var twin := TurnManager.new()
		twin.from_dict(tm.to_dict())
		var pool: Array[int] = []
		for o in 4:
			if o != s:
				pool.append_array(twin.hands[o])
		pool.append_array(twin.wall.tiles.slice(twin.wall.head))
		pool.reverse()
		var i := 0
		for o in 4:
			if o != s:
				for k: int in twin.hands[o].size():
					twin.hands[o][k] = pool[i]
					i += 1
		for k in range(twin.wall.head, 136):
			twin.wall.tiles[k] = pool[i]
			i += 1
		eq(var_to_str(twin.view_for(s)) == text, true, "seat %d sees nothing hidden" % s)
	return true


func test_save_resume() -> bool:
	var a := TurnManager.new()
	a.start_match(2024, 4)
	var ais := _ais([1, 1, 1, 1], 5)
	_play(a, ais, 60)
	var bytes := var_to_bytes(a.to_dict())
	var b := TurnManager.new()
	b.from_dict(bytes_to_var(bytes))
	eq(var_to_str(b.to_dict()), var_to_str(a.to_dict()), "state round-trips")
	_play(a, _ais([1, 1, 1, 1], 9), 100000)
	_play(b, _ais([1, 1, 1, 1], 9), 100000)
	eq(b.scores, a.scores, "resumed match finishes identically")
	eq(b.phase, TurnManager.Phase.MATCH_OVER, "match over")
	return true


func _ais(levels: Array, sd: int) -> Array[AIPlayer]:
	var out: Array[AIPlayer] = []
	for s in 4:
		out.append(AIPlayer.new(levels[s] as AIPlayer.Level, sd + s))
	return out


## Plays with full invariants checked after every action.
func _play(tm: TurnManager, ais: Array[AIPlayer], max_steps: int, stats: Dictionary = {}) -> void:
	var steps := 0
	while tm.phase != TurnManager.Phase.MATCH_OVER and steps < max_steps:
		steps += 1
		if tm.phase == TurnManager.Phase.HAND_OVER:
			var r := tm.last_result
			stats["hands"] = stats.get("hands", 0) + 1
			if r["winner"] >= 0:
				stats["wins_%d" % r["winner"]] = stats.get("wins_%d" % r["winner"], 0) + 1
				stats["points_%d" % r["winner"]] = stats.get("points_%d" % r["winner"], 0) + r["score"]["points"]
				stats["sum"] = stats.get("sum", 0) + r["score"]["points"]
				if not r["self_draw"]:
					stats["dealt_%d" % r["from"]] = stats.get("dealt_%d" % r["from"], 0) + 1
			else:
				stats["draws"] = stats.get("draws", 0) + 1
			tm.next_hand()
			continue
		var acted := false
		for s in 4:
			var v := tm.view_for(s)
			if v["actions"].is_empty():
				continue
			var t0 := Time.get_ticks_usec()
			var act := ais[s].decide(v)
			var us := Time.get_ticks_usec() - t0
			var k := "us_%d" % ais[s].level
			stats[k] = stats.get(k, 0) + us
			stats[k + "_n"] = stats.get(k + "_n", 0) + 1
			stats[k + "_max"] = maxi(stats.get(k + "_max", 0), us)
			if not tm.submit(s, act):
				check(false, "AI level %d illegal action %s" % [ais[s].level, act])
				return
			acted = true
			break
		if not acted:
			check(false, "stuck in phase %d" % tm.phase)
			return
		if not _tiles_conserved(tm):
			check(false, "tile conservation broken")
			return


func _tiles_conserved(tm: TurnManager) -> bool:
	var all := {}
	var n := 0
	var bags: Array = [tm.wall.tiles.slice(tm.wall.head, tm.wall.tail)]
	for s in 4:
		bags.append(tm.hands[s])
		for m: Meld in tm.melds[s]:
			bags.append(m.tiles)
		for d: Dictionary in tm.discards[s]:
			if not d["claimed"]:
				bags.append([d["tile"]])
	for b: Array in bags:
		for id: int in b:
			all[id] = true
			n += 1
	return n == 136 and all.size() == 136


func test_simulated_matches() -> bool:
	for levels: Array in [[0, 0, 0, 0], [1, 1, 1, 1], [2, 2, 2, 2], [0, 1, 2, 1]]:
		var st := {}
		for g in 2:
			var tm := TurnManager.new()
			tm.start_match(100 + g, 8)
			_play(tm, _ais(levels, g * 10), 100000, st)
			eq(tm.phase, TurnManager.Phase.MATCH_OVER, "match %s finished" % str(levels))
			eq(tm.scores.reduce(func(a: int, b: int) -> int: return a + b), 0, "zero-sum")
		print("     levels %s: %s" % [levels, st])
	return true


class TwentyPointRules extends ZungJungRules:
	func minimum_points() -> int: return 20
	func allows_chi() -> bool: return false


func test_custom_rule_set() -> bool:
	var tm := TurnManager.new()
	tm.rules = TwentyPointRules.new()
	tm.event.connect(func(ev: Dictionary) -> void:
		if ev["type"] == "hand_over" and ev["result"]["winner"] >= 0:
			check(ev["result"]["score"]["points"] >= 20, "variant minimum enforced")
		if ev["type"] == "meld":
			check(ev["action"] != "chi", "variant forbids chi"))
	tm.start_match(8, 4)
	_play(tm, _ais([1, 1, 1, 1], 1), 100000)
	eq(tm.phase, TurnManager.Phase.MATCH_OVER, "variant match finished")
	return true
