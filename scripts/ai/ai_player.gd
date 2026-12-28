class_name AIPlayer
extends RefCounted
## Chooses an action from a TurnManager.view_for() dictionary. It never holds a
## reference to the game, so hidden tiles are unreachable by construction.

enum Level { EASY, NORMAL, EXPERT }

var horizon := 0.62
const READY_REACH := 3.2
const CLAIM_REACH := 1.3
const STAGE_TILES: Array[float] = [4.2, 11.0, 20.0, 30.0, 40.0, 50.0, 58.0]
const STAGE_DELAY := 0.6

var level: Level = Level.NORMAL
var rng := RandomNumberGenerator.new()

# Working state, rebuilt from the view on every decision.
var _v: Dictionary
var _unseen: PackedInt32Array
var _unseen_total: int
var _melds: Array[Meld]
var _seat: int
var _turns: float
## Tunables, exposed so the tournament script can compare settings.
var tempo := 9.0
var flush_width := 0.65
var danger_weight := 0.33 # hand value is paid three times, a deal-in once
var claim_bar := 1.0


func _init(p_level: Level = Level.NORMAL, p_seed: int = 0) -> void:
	level = p_level
	rng.seed = p_seed


func decide(view: Dictionary) -> Dictionary:
	var actions: Array = view["actions"]
	if actions.is_empty():
		return {}
	_load(view)
	for a: Dictionary in actions:
		if a["type"] == "hu":
			return a
	if view["phase"] == TurnManager.Phase.CLAIMS:
		return _decide_claim(actions)
	for a: Dictionary in actions:
		if String(a["type"]).begins_with("kong") and _wants_own_kong(a):
			return a
	return {"type": "discard", "tile": choose_discard(view)}


## Also used for the beginner's recommended-discard hint.
func choose_discard(view: Dictionary) -> int:
	_load(view)
	var hand: Array = view["hand"]
	var ranked := _rank_discards(TileManager.counts_of(hand), _melds)
	var pick: int = ranked[0]["type"]
	if level == Level.EASY and ranked.size() > 1 and rng.randf() < 0.3:
		pick = ranked[rng.randi_range(1, mini(3, ranked.size() - 1))]["type"]
	# Prefer the freshly drawn copy, which gives nothing away.
	if view["drawn"] >= 0 and view["drawn"] >> 2 == pick:
		return view["drawn"]
	for id: int in hand:
		if id >> 2 == pick:
			return id
	return hand[-1]


## Hint text source: {"tile", "shanten", "waits_or_useful": Array[int], "count"}
static func hint(view: Dictionary) -> Dictionary:
	var ai := AIPlayer.new(Level.NORMAL)
	var tile := ai.choose_discard(view)
	var c := TileManager.counts_of(view["hand"])
	c[tile >> 2] -= 1
	var u := MahjongRulesEngine.useful_draws(c, ai._melds.size(), ai._unseen)
	# Only show waits that can actually be claimed under the tai minimum.
	if view.get("rules") == "singapore" and u["shanten"] == 0:
		var sg := SingaporeRules.new()
		var hand: Array = view["hand"].duplicate()
		hand.erase(tile)
		for t: int in u["tiles"].keys():
			var ctx := {"concealed": hand + [t * 4], "melds": ai._melds, "win_tile": t * 4,
				"seat_wind": view["seat_wind"], "round_wind": view["round_wind"],
				"bonuses": view["bonuses"][view["seat"]], "self_draw": false}
			if sg.evaluate(ctx).get("points", 0) < sg.minimum_points():
				u["total"] -= u["tiles"][t]
				u["tiles"].erase(t)
	return {"tile": tile, "shanten": u["shanten"], "useful": u["tiles"].keys(), "count": u["total"]}


func _load(view: Dictionary) -> void:
	_v = view
	_seat = view["seat"]
	_melds = []
	for d: Dictionary in view["melds"][_seat]:
		_melds.append(Meld.from_dict(d))
	_unseen = PackedInt32Array()
	_unseen.resize(34)
	_unseen.fill(4)
	for id: int in view["hand"]:
		_unseen[id >> 2] -= 1
	for s in 4:
		for d: Dictionary in view["melds"][s]:
			for id: int in d["tiles"]:
				_unseen[id >> 2] -= 1
		for d: Dictionary in view["discards"][s]:
			if not d["claimed"]:
				_unseen[d["tile"] >> 2] -= 1
	_unseen_total = 0
	for n in _unseen:
		_unseen_total += n
	_turns = maxf(0.5, view["wall"] / 4.0)


# --- Discards -------------------------------------------------------------

func _rank_discards(c: PackedInt32Array, melds: Array[Meld]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var probe := c.duplicate()
	var best_sh := 99
	for t in 34:
		if c[t] == 0:
			continue
		probe[t] -= 1
		var sh := MahjongRulesEngine.shanten(probe, melds.size())
		probe[t] += 1
		best_sh = mini(best_sh, sh)
		out.append({"type": t, "sh": sh, "score": 0.0})
	var threat := _threats() if level != Level.EASY else []
	var defend: bool = level == Level.NORMAL and best_sh >= 2 and threat.any(func(x: Dictionary) -> bool: return x["level"] >= 0.45)
	for d: Dictionary in out:
		var t: int = d["type"]
		probe[t] -= 1
		match level:
			Level.EASY:
				d["score"] = -10.0 * d["sh"] + _keep_value(c, t) * -0.5
			Level.NORMAL:
				d["score"] = -100.0 * d["sh"] - _keep_value(c, t) * 0.3
				if d["sh"] == best_sh:
					d["score"] += MahjongRulesEngine.useful_draws(probe, melds.size(), _unseen)["total"]
				if defend:
					d["score"] = -_danger(t, threat) * 100.0 - d["sh"]
			Level.EXPERT:
				d["utility"] = _hand_utility(probe, melds, d["sh"], d["sh"] <= best_sh + 1)
				d["score"] = d["utility"] - _danger(t, threat) * danger_weight - _keep_value(c, t) * 0.02
		probe[t] += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	return out


## Small preference for keeping flexible tiles: tie-breaker only.
func _keep_value(c: PackedInt32Array, t: int) -> float:
	if t >= 27:
		var useful := _is_value(t)
		return (3.0 if useful else 1.0) * (c[t] - 1) + (0.6 if useful else 0.0)
	var r := t % 9
	return 1.0 + minf(r, 8 - r) * 0.6 + (c[t] - 1) * 1.5


# --- Expert valuation -----------------------------------------------------

## Expected points of a 3n+1 hand: the best plan's value times its chance to finish.
func _hand_utility(c: PackedInt32Array, melds: Array[Meld], sh: int, deep: bool) -> float:
	# Winning also spares us the average cost of losing the hand.
	var base_value := _base_value(c, melds) + tempo
	var best := 0.0
	if sh == 0:
		best = _ready_utility(c, melds)
	elif sh == 1 and deep:
		best = _nearly_ready_utility(c, melds)
	else:
		var tiles := -1.0
		if deep or sh <= 2:
			tiles = MahjongRulesEngine.useful_draws(c, melds.size(), _unseen)["total"]
		best = _finish_chance(sh, tiles) * base_value
	# One-suit plan
	for s in 3:
		if melds.any(func(m: Meld) -> bool: return m.base_type() < 27 and m.base_type() / 9 != s):
			continue
		var sub := PackedInt32Array()
		sub.resize(34)
		var off := 0
		var honors := 0
		for t in 34:
			if t / 9 == s and t < 27:
				sub[t] = c[t]
			elif t >= 27:
				sub[t] = c[t]
				honors += c[t]
			else:
				off += c[t]
		if off > 5 or off == 0 and sh == 0:
			continue
		var fsh := maxi(_flush_shanten(sub, melds.size()), 0)
		var v := base_value + (72.0 if honors <= 1 and off <= 3 else 40.0)
		best = maxf(best, _finish_chance(fsh, -1.0, flush_width) * v)
	# All-triplets plan
	if not melds.any(func(m: Meld) -> bool: return m.kind == Meld.Kind.CHI):
		var trips := melds.size()
		var pairs := 0
		for t in 34:
			if c[t] >= 3:
				trips += 1
			elif c[t] == 2 and _unseen[t] > 0:
				pairs += 1
		var tsh := 8 - 2 * trips - mini(pairs, 5 - trips)
		if tsh <= 3 and not (sh == 0 and tsh == 0):
			best = maxf(best, _finish_chance(tsh, 2.0 + pairs * 2.0, 0.4) * (base_value + 34.0))
	return best


func _flush_shanten(c: PackedInt32Array, meld_count: int) -> int:
	return MahjongRulesEngine._standard_shanten(c, meld_count)


## One tile from ready: follow every useful draw to the best ready hand it allows,
## using that hand's real waits and real score.
func _nearly_ready_utility(c: PackedInt32Array, melds: Array[Meld]) -> float:
	var draws: Dictionary = MahjongRulesEngine.useful_draws(c, melds.size(), _unseen)
	if draws["total"] == 0:
		return 0.0
	var probe := c.duplicate()
	var waits_sum := 0.0
	var value_sum := 0.0
	for t: int in draws["tiles"]:
		var n: int = draws["tiles"][t]
		probe[t] += 1
		_unseen[t] -= 1
		var top := 0.0
		var top_live := 0.0
		var top_value := 0.0
		for d in 34:
			if probe[d] == 0:
				continue
			probe[d] -= 1
			if MahjongRulesEngine.shanten(probe, melds.size()) == 0:
				var w := _ready_waits(probe, melds)
				var worth: float = w.x * (w.y + tempo)
				if worth > top:
					top = worth
					top_live = w.x
					top_value = w.y
			probe[d] += 1
		_unseen[t] += 1
		probe[t] -= 1
		waits_sum += n * top_live
		value_sum += n * top_value
	var total: int = draws["total"]
	return _finish_chance(1, total, 1.0, waits_sum / total) * (value_sum / total + tempo)


func _ready_utility(c: PackedInt32Array, melds: Array[Meld]) -> float:
	var w := _ready_waits(c, melds)
	return _finish_chance(0, w.x) * (w.y + tempo) if w.x > 0.0 else 0.0


## Exact scoring over the actual waits of a ready hand: (live tiles, average points).
func _ready_waits(c: PackedInt32Array, melds: Array[Meld]) -> Vector2:
	var ids: Array[int] = []
	for t in 34:
		for k in c[t]:
			ids.append(t * 4 + k)
	var sum := 0.0
	var live := 0
	for t in 34:
		if _unseen[t] <= 0 or c[t] >= 4 or (melds.size() > 0 and not MahjongRulesEngine._touches(c, t)):
			continue
		var probe := c.duplicate()
		probe[t] += 1
		if not MahjongRulesEngine.is_winning(probe, melds.size()):
			continue
		var with: Array[int] = ids.duplicate()
		with.append(t * 4 + c[t])
		var ctx := {"concealed": with, "melds": melds, "win_tile": with[-1], "self_draw": false, "seat_wind": _v["seat_wind"]}
		if _v.get("rules") == "singapore":
			ctx["bonuses"] = _v["bonuses"][_seat]
			ctx["round_wind"] = _v["round_wind"]
			var sg := SingaporeRules.new()
			var value: int = sg.evaluate(ctx).get("points", 0)
			if value == 0:
				continue
			sum += (1 << value) * _unseen[t]
		else:
			sum += ScoringEngine.evaluate(ctx)["points"] * _unseen[t]
		live += _unseen[t]
	return Vector2(live, sum / live) if live > 0 else Vector2.ZERO


## Rough points this hand will score if completed the ordinary way.
func _base_value(c: PackedInt32Array, melds: Array[Meld]) -> float:
	var v := 4.0
	var exposed := false
	var ends := 0
	for t in 34:
		if TileManager.is_terminal_or_honor(t):
			ends += c[t]
	for m in melds:
		exposed = exposed or not m.is_concealed()
		if _is_value(m.base_type()) and m.kind != Meld.Kind.CHI:
			v += 10.0
		if m.is_kong():
			v += 5.0
		for id in m.tiles:
			if TileManager.is_terminal_or_honor(id >> 2):
				ends += 1
	if not exposed:
		v += 5.0
	if ends <= 1:
		v += 4.0
	for t in range(27, 34):
		if _is_value(t):
			if c[t] >= 3:
				v += 10.0
			elif c[t] == 2 and _unseen[t] > 0:
				v += 4.0
	return v


func _is_value(t: int) -> bool:
	return t >= TileManager.RED or t - 27 == _v["seat_wind"] or (_v.get("rules") == "singapore" and t - 27 == _v["round_wind"])


## Chance to complete `sh + 1` more useful draws before the hand ends.
## Each stage takes a random number of turns, so the finish time is treated as a
## sum of waits (Poisson tail). `horizon` shortens the wall because another player
## usually wins first.
func _finish_chance(sh: int, tiles_now: float, width: float = 1.0, last_wait: float = -1.0) -> float:
	var need := 0.0
	for k in range(sh, -1, -1):
		var n := tiles_now if k == sh and tiles_now >= 0.0 else STAGE_TILES[mini(k, 6)] * width
		if k == 0 and last_wait >= 0.0:
			n = last_wait
		if n <= 0.0:
			return 0.0
		# A ready hand can win from any discard; earlier stages can only claim some.
		need += _unseen_total / (n * (READY_REACH if k == 0 else CLAIM_REACH)) + STAGE_DELAY
	var stages := sh + 1
	var rate := _turns * horizon * stages / need
	var term := exp(-rate)
	var below := 0.0
	for i in stages:
		below += term
		term *= rate / (i + 1)
	return 1.0 - below


# --- Reading opponents ----------------------------------------------------

func _threats() -> Array:
	var out: Array = []
	for k in range(1, 4):
		var s := (_seat + k) % 4
		var exposed := 0
		var value := 8.0
		var suits := {}
		var trips := 0
		for d: Dictionary in _v["melds"][s]:
			var t: int = d["tiles"][0] >> 2
			if d["kind"] != Meld.Kind.KONG_CONCEALED:
				exposed += 1
			if d["kind"] != Meld.Kind.CHI:
				trips += 1
				if t >= TileManager.RED or t - 27 == (s - _v["dealer"] + 4) % 4:
					value += 10.0
			if t < 27:
				suits[t / 9] = true
		var flush := -1
		if exposed >= 2 and suits.size() <= 1:
			# Few discards of the suit they are collecting confirms the read.
			flush = suits.keys()[0] if suits.size() == 1 else -1
			var in_suit := 0
			for d: Dictionary in _v["discards"][s]:
				if d["tile"] >> 2 < 27 and (d["tile"] >> 2) / 9 == flush:
					in_suit += 1
			if in_suit <= 2:
				value += 40.0
			else:
				flush = -1
		if trips >= 3:
			value += 25.0
		var progress := clampf(_v["discards"][s].size() / 17.0, 0.0, 1.0)
		var ready := clampf(0.05 + 0.16 * exposed + 0.4 * progress, 0.0, 0.92)
		# Tiles released since their last discard cost us nothing extra (same-turn immunity).
		var immune := {}
		var lg: Array = _v["discard_log"]
		for i in range(lg.size() - 1, -1, -1):
			immune[lg[i]["tile"] >> 2] = true
			if lg[i]["seat"] == s:
				break
		var own := {}
		for d: Dictionary in _v["discards"][s]:
			own[d["tile"] >> 2] = true
		out.append({"seat": s, "level": ready, "value": value, "flush": flush, "immune": immune, "own": own})
	return out


## Expected extra points lost by discarding this type now.
func _danger(t: int, threats: Array) -> float:
	var sum := 0.0
	for th: Dictionary in threats:
		if _v.get("rules") != "singapore" and th["immune"].has(t):
			continue
		var p := 0.0
		if t >= 27:
			p = [0.0, 0.025, 0.055, 0.07, 0.075][clampi(_unseen[t], 0, 4)]
		else:
			var r := t % 9
			p = 0.05 + 0.012 * minf(r, 8 - r)
			if th["own"].has(t):
				p *= 0.45
		if th["flush"] >= 0:
			p *= 2.4 if (t >= 27 or t / 9 == th["flush"]) else 0.15
		var v: float = th["value"]
		var loss := 2.0 * v if v <= 25.0 else 3.0 * v - 50.0
		if v <= 25.0:
			loss = v * 0.4 # small hands are shared equally whoever discards
		sum += th["level"] * p * loss
	return sum


# --- Claims ---------------------------------------------------------------

func _decide_claim(actions: Array) -> Dictionary:
	var pass_action := {"type": "pass"}
	var c := TileManager.counts_of(_v["hand"])
	var t: int = _v["claim_tile"] >> 2
	var now_sh := MahjongRulesEngine.shanten(c, _melds.size())
	var is_open := _melds.any(func(m: Meld) -> bool: return not m.is_concealed())
	var best := pass_action
	var best_score := -1e9
	if level == Level.EXPERT:
		best_score = _hand_utility(c, _melds, now_sh, true) * claim_bar
	for a: Dictionary in actions:
		if a["type"] == "pass":
			continue
		var after := c.duplicate()
		var new_melds: Array[Meld] = _melds.duplicate()
		var ids: Array[int] = [_v["claim_tile"]]
		if a["type"] == "chi":
			for id: int in a["tiles"]:
				after[id >> 2] -= 1
				ids.append(id)
		else:
			var n := 3 if a["type"] == "kong" else 2
			after[t] -= n
			for k in 4:
				if t * 4 + k != _v["claim_tile"] and ids.size() <= n:
					ids.append(t * 4 + k)
		var kind := {"chi": Meld.Kind.CHI, "pong": Meld.Kind.PONG, "kong": Meld.Kind.KONG_EXPOSED}[a["type"]] as Meld.Kind
		new_melds.append(Meld.make(kind, ids, _v["claim_tile"]))
		if a["type"] == "kong":
			var ksh := MahjongRulesEngine.shanten(after, new_melds.size())
			var kscore := _hand_utility(after, new_melds, ksh, true) * 1.1 if level == Level.EXPERT else (50.0 if ksh <= now_sh and level == Level.NORMAL else -1e9)
			if kscore > best_score:
				best_score = kscore
				best = a
			continue
		match level:
			Level.EASY:
				var esh := _best_after_discard(after, new_melds.size())
				var chance := 0.8 if a["type"] == "pong" and _is_value(t) else 0.45
				if esh < now_sh and rng.randf() < chance:
					return a
			Level.NORMAL:
				var nsh := _best_after_discard(after, new_melds.size())
				var s := -1e9
				if a["type"] == "pong" and _is_value(t) and nsh <= now_sh:
					s = 100.0
				elif nsh < now_sh and (is_open or now_sh <= 2 or _turns < 9.0):
					s = 60.0 - nsh * 10.0 + (3.0 if a["type"] == "chi" else 0.0)
				if s > best_score:
					best_score = s
					best = a
			Level.EXPERT:
				var top := _rank_discards(after, new_melds)[0]
				# Compare hands with hands: the discard's own risk exists on either path.
				if top["utility"] > best_score:
					best_score = top["utility"]
					best = a
	return best


func _best_after_discard(c: PackedInt32Array, meld_count: int) -> int:
	var best := 99
	for t in 34:
		if c[t] > 0:
			c[t] -= 1
			best = mini(best, MahjongRulesEngine.shanten(c, meld_count))
			c[t] += 1
	return best


func _wants_own_kong(a: Dictionary) -> bool:
	var c := TileManager.counts_of(_v["hand"])
	var before := _best_after_discard(c.duplicate(), _melds.size())
	var t: int = a["tile"] >> 2
	if a["type"] == "kong_added":
		c[t] -= 1
		return MahjongRulesEngine.shanten(c, _melds.size()) <= before
	c[t] -= 4
	return MahjongRulesEngine.shanten(c, _melds.size() + 1) <= before
