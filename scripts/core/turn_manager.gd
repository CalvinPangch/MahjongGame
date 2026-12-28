class_name TurnManager
extends RefCounted
## Authoritative match state machine. No nodes, timers or rendering, so the same
## class can run on a server later. Clients act only through submit(), and see
## only what view_for() returns.

signal event(ev: Dictionary)

enum Phase { IDLE, DISCARD, CLAIMS, HAND_OVER, MATCH_OVER }

var rules: RuleSet = ZungJungRules.new()
var rng := RandomNumberGenerator.new()
var wall := WallManager.new()
var bonuses: Array = [[], [], [], []]
var flower_draw := false
var hands: Array = [] ## Array[Array[int]]
var melds: Array = [] ## Array[Array[Meld]]
var discards: Array = [] ## per seat: Array[{tile, claimed}]
var discard_log: Array = [] ## [{seat, tile}] in order
var scores: Array[int] = [0, 0, 0, 0]
var dealer := 0
var hand_index := 0
var match_hands := 16
var current := 0
var phase: Phase = Phase.IDLE
var drawn := -1 ## tile just drawn by `current`, or -1 after a claim
var kong_draw := false
var claim_tile := -1
var claim_from := -1
var robbing := false
var options: Array = [[], [], [], []]
var responses: Array = [{}, {}, {}, {}]
var dice: Array[int] = [1, 1, 1]
var last_result := {}


func start_match(p_seed: int, p_hands: int = 16, first_dealer: int = 0) -> void:
	rng.seed = p_seed
	match_hands = p_hands
	scores = [0, 0, 0, 0]
	dealer = first_dealer
	hand_index = 0
	start_hand()


func start_hand() -> void:
	bonuses = [[], [], [], []]
	flower_draw = false
	hands = []
	melds = []
	discards = []
	for s in 4:
		var h: Array[int] = []
		var m: Array[Meld] = []
		hands.append(h)
		melds.append(m)
		discards.append([])
	discard_log = []
	last_result = {}
	drawn = -1
	kong_draw = false
	robbing = false
	_clear_claims()
	dice = [rng.randi_range(1, 6), rng.randi_range(1, 6), rng.randi_range(1, 6)]
	wall.build(rng, rules.tile_count(), rules.dead_wall())
	for i in 13:
		for k in 4:
			hands[(dealer + k) % 4].append(wall.draw())
	for s in 4:
		hands[s].sort()
	current = dealer
	event.emit({"type": "hand_started", "dealer": dealer, "dice": dice.duplicate(), "hand_index": hand_index})
	# Expose the original deal in dealer order before the dealer's first draw.
	for k in 4:
		var seat := (dealer + k) % 4
		for id: int in hands[seat].duplicate():
			if id < TileManager.TILE_COUNT:
				continue
			hands[seat].erase(id)
			var replacement := _replace_bonuses(seat, id, true)
			if replacement < 0:
				_exhausted()
				return
			hands[seat].append(replacement)
			hands[seat].sort()
			event.emit({"type": "refill", "seat": seat, "tile": replacement})
	_begin_turn(dealer, false)


func next_hand() -> bool:
	if phase != Phase.HAND_OVER:
		return false
	var repeat: bool = rules.dealer_repeats_on_win() and last_result.get("winner", -1) == dealer
	if not repeat:
		dealer = (dealer + 1) % 4
		hand_index += 1
	if hand_index >= match_hands:
		phase = Phase.MATCH_OVER
		event.emit({"type": "match_over", "scores": scores.duplicate()})
		return false
	start_hand()
	return true


## 0 East, 1 South, 2 West, 3 North.
func seat_wind(seat: int) -> int:
	return (seat - dealer + 4) % 4


func round_wind() -> int:
	return (hand_index / 4) % 4


# --- Actions --------------------------------------------------------------

func legal_actions(seat: int) -> Array:
	if phase == Phase.CLAIMS:
		return options[seat] if responses[seat].is_empty() else []
	if phase != Phase.DISCARD or seat != current:
		return []
	var out: Array = []
	var hand: Array = hands[seat]
	if drawn >= 0:
		if _meets_minimum(seat, drawn, true):
			out.append({"type": "hu"})
		if wall.remaining() > 0:
			var c := TileManager.counts_of(hand)
			for t in 34:
				if c[t] == 4:
					out.append({"type": "kong_concealed", "tile": t * 4})
			for m: Meld in melds[seat]:
				if m.kind == Meld.Kind.PONG and c[m.base_type()] == 1:
					for id: int in hand:
						if id >> 2 == m.base_type():
							out.append({"type": "kong_added", "tile": id})
	for id: int in hand:
		out.append({"type": "discard", "tile": id})
	return out


func submit(seat: int, action: Dictionary) -> bool:
	var legal := false
	for a: Dictionary in legal_actions(seat):
		if a["type"] == action.get("type") and a.get("tile", -1) == action.get("tile", -1) and a.get("tiles", []) == action.get("tiles", []):
			legal = true
			break
	if not legal:
		return false
	if phase == Phase.CLAIMS:
		responses[seat] = action.duplicate(true)
		_try_resolve_claims()
		return true
	match action["type"]:
		"discard":
			_discard(seat, action["tile"])
		"hu":
			_win(seat, drawn, true, -1)
		"kong_concealed":
			_concealed_kong(seat, action["tile"] >> 2)
		"kong_added":
			_added_kong(seat, action["tile"])
	return true


func _replace_bonuses(seat: int, tile: int, opening: bool) -> int:
	while tile >= TileManager.TILE_COUNT:
		bonuses[seat].append(tile)
		event.emit({"type": "bonus", "seat": seat, "tile": tile, "opening": opening})
		tile = wall.draw_supplement()
	return tile


func _begin_turn(seat: int, supplement: bool) -> void:
	var tile := wall.draw_supplement() if supplement else wall.draw()
	flower_draw = tile >= TileManager.TILE_COUNT
	if flower_draw:
		current = seat
		drawn = -1
		tile = _replace_bonuses(seat, tile, false)
	if tile < 0:
		_exhausted()
		return
	current = seat
	drawn = tile
	kong_draw = supplement
	hands[seat].append(tile)
	phase = Phase.DISCARD
	event.emit({"type": "draw", "seat": seat, "tile": tile, "supplement": supplement or flower_draw})


func _discard(seat: int, tile: int) -> void:
	hands[seat].erase(tile)
	hands[seat].sort()
	discards[seat].append({"tile": tile, "claimed": false})
	discard_log.append({"seat": seat, "tile": tile})
	var from_draw := tile == drawn
	drawn = -1
	kong_draw = false
	flower_draw = false
	event.emit({"type": "discard", "seat": seat, "tile": tile, "from_draw": from_draw})
	_open_claims(seat, tile, false)


func _open_claims(from: int, tile: int, p_robbing: bool) -> void:
	claim_tile = tile
	claim_from = from
	robbing = p_robbing
	options = [[], [], [], []]
	responses = [{}, {}, {}, {}]
	var any := false
	for k in range(1, 4):
		var s := (from + k) % 4
		options[s] = _claim_options(s, k == 1)
		any = any or not options[s].is_empty()
	if any:
		phase = Phase.CLAIMS
		event.emit({"type": "claims_open", "tile": tile, "from": from, "robbing": robbing})
	else:
		_claims_declined()


func _claim_options(seat: int, is_next: bool) -> Array:
	var out: Array = []
	var t := claim_tile >> 2
	var hand: Array = hands[seat]
	if _meets_minimum(seat, claim_tile, false):
		out.append({"type": "hu"})
	# The last discard, and a tile being added to a kong, can only be claimed to win.
	if not robbing and wall.remaining() > 0:
		var same: Array[int] = []
		var by_type := {}
		for id: int in hand:
			by_type[id >> 2] = id
			if id >> 2 == t:
				same.append(id)
		if same.size() == 3:
			out.append({"type": "kong"})
		if same.size() >= 2:
			out.append({"type": "pong"})
		if is_next and rules.allows_chi() and t < 27:
			var r := t % 9
			for lo in range(maxi(0, r - 2), mini(6, r) + 1):
				var need: Array[int] = []
				for x in range(lo, lo + 3):
					if x != r and by_type.has(t - r + x):
						need.append(by_type[t - r + x])
				if need.size() == 2:
					out.append({"type": "chi", "tiles": need})
	if not out.is_empty():
		out.append({"type": "pass"})
	return out


## Highest claim wins: Hu (nearest to the discarder first), then Pong/Kong, then Chi.
## Resolves as soon as no unanswered player could outrank the best answer.
func _try_resolve_claims() -> void:
	for tier: Array in [["hu"], ["pong", "kong"], ["chi"]]:
		for k in range(1, 4):
			var s := (claim_from + k) % 4
			if options[s].is_empty():
				continue
			if responses[s].is_empty():
				for o: Dictionary in options[s]:
					if o["type"] in tier:
						return
			elif responses[s]["type"] in tier:
				_apply_claim(s, responses[s])
				return
	for s in 4:
		if not options[s].is_empty() and responses[s].is_empty():
			return
	_claims_declined()


func _apply_claim(seat: int, action: Dictionary) -> void:
	var tile := claim_tile
	var from := claim_from
	if action["type"] == "hu":
		if robbing:
			hands[from].erase(tile)
		else:
			discards[from][-1]["claimed"] = true
		_win(seat, tile, false, from)
		return
	var used: Array[int] = []
	var kind := Meld.Kind.CHI
	if action["type"] == "chi":
		used.assign(action["tiles"])
	else:
		var n := 3 if action["type"] == "kong" else 2
		kind = Meld.Kind.KONG_EXPOSED if n == 3 else Meld.Kind.PONG
		for id: int in hands[seat]:
			if id >> 2 == tile >> 2 and used.size() < n:
				used.append(id)
	for id in used:
		hands[seat].erase(id)
	discards[from][-1]["claimed"] = true
	var all: Array[int] = used.duplicate()
	all.append(tile)
	var meld := Meld.make(kind, all, tile, from)
	melds[seat].append(meld)
	_clear_claims()
	event.emit({"type": "meld", "seat": seat, "meld": meld.to_dict(), "action": action["type"]})
	if kind == Meld.Kind.KONG_EXPOSED:
		_begin_turn(seat, true)
	else:
		current = seat
		drawn = -1
		kong_draw = false
		phase = Phase.DISCARD
		event.emit({"type": "turn", "seat": seat})


func _claims_declined() -> void:
	var from := claim_from
	var was_robbing := robbing
	var tile := claim_tile
	_clear_claims()
	if was_robbing:
		_complete_added_kong(from, tile)
	else:
		_begin_turn((from + 1) % 4, false)


func _concealed_kong(seat: int, type: int) -> void:
	var used: Array[int] = [type * 4, type * 4 + 1, type * 4 + 2, type * 4 + 3]
	for id in used:
		hands[seat].erase(id)
	hands[seat].sort()
	var meld := Meld.make(Meld.Kind.KONG_CONCEALED, used)
	melds[seat].append(meld)
	event.emit({"type": "meld", "seat": seat, "meld": meld.to_dict(), "action": "kong_concealed"})
	_begin_turn(seat, true)


func _added_kong(seat: int, tile: int) -> void:
	event.emit({"type": "kong_declared", "seat": seat, "tile": tile})
	_open_claims(seat, tile, true)


func _complete_added_kong(seat: int, tile: int) -> void:
	hands[seat].erase(tile)
	hands[seat].sort()
	for m: Meld in melds[seat]:
		if m.kind == Meld.Kind.PONG and m.base_type() == tile >> 2:
			m.kind = Meld.Kind.KONG_ADDED
			m.tiles.append(tile) # Keep the incoming tile in the top slot.
			event.emit({"type": "meld", "seat": seat, "meld": m.to_dict(), "action": "kong_added", "added": tile})
			break
	_begin_turn(seat, true)


func _clear_claims() -> void:
	claim_tile = -1
	claim_from = -1
	robbing = false
	options = [[], [], [], []]
	responses = [{}, {}, {}, {}]


# --- Ending a hand --------------------------------------------------------

func _win_context(seat: int, tile: int, self_draw: bool) -> Dictionary:
	var conc: Array = hands[seat].duplicate()
	if not self_draw:
		conc.append(tile)
	var untouched := true
	for s in 4:
		untouched = untouched and melds[s].is_empty()
	return {
		"concealed": conc, "melds": melds[seat], "win_tile": tile, "self_draw": self_draw,
		"seat_wind": seat_wind(seat), "round_wind": round_wind(),
		"bonuses": bonuses[seat].duplicate(), "flower_draw": flower_draw and self_draw,
		"last_tile": wall.remaining() == 0,
		"kong_draw": kong_draw and self_draw,
		"robbing": robbing and not self_draw,
		"heaven": self_draw and seat == dealer and discard_log.is_empty() and untouched,
		"earth": not self_draw and not robbing and seat != dealer and claim_from == dealer and discard_log.size() == 1 and untouched,
	}


func _meets_minimum(seat: int, tile: int, self_draw: bool) -> bool:
	var ctx := _win_context(seat, tile, self_draw)
	# Cheap shape test first; full scoring only for real wins.
	if not MahjongRulesEngine.is_winning(TileManager.counts_of(ctx["concealed"]), melds[seat].size()):
		return false
	var r := rules.evaluate(ctx)
	return not r.is_empty() and r["points"] >= rules.minimum_points()


func _win(seat: int, tile: int, self_draw: bool, from: int) -> void:
	var score := rules.evaluate(_win_context(seat, tile, self_draw))
	var responsible := -1 if self_draw else rules.responsible_for(seat, from, tile >> 2, discard_log)
	var delta := rules.settle(score["points"], seat, responsible)
	for s in 4:
		scores[s] += delta[s]
	if not self_draw:
		hands[seat].append(tile)
	last_result = {
		"type": "win", "winner": seat, "from": from, "tile": tile, "self_draw": self_draw,
		"score": score, "responsible": responsible, "delta": delta, "scores": scores.duplicate(),
	}
	_finish()


func _exhausted() -> void:
	last_result = {"type": "draw", "winner": -1, "delta": [0, 0, 0, 0], "scores": scores.duplicate()}
	_finish()


func _finish() -> void:
	phase = Phase.HAND_OVER
	_clear_claims()
	event.emit({"type": "hand_over", "result": last_result.duplicate(true)})


# --- Views and persistence ------------------------------------------------

## What one player is allowed to know. Other hands appear only as a tile count.
func view_for(seat: int) -> Dictionary:
	var counts: Array[int] = []
	var shown: Array = []
	for s in 4:
		counts.append(hands[s].size())
		var ms: Array = []
		for m: Meld in melds[s]:
			ms.append(m.to_dict())
		shown.append(ms)
	return {
		"rules": rules.id(), "round_wind": round_wind(), "bonuses": bonuses.duplicate(true),
		"seat": seat, "hand": hands[seat].duplicate(), "hand_counts": counts, "melds": shown,
		"discards": discards.duplicate(true), "discard_log": discard_log.duplicate(true),
		"scores": scores.duplicate(), "dealer": dealer, "seat_wind": seat_wind(seat),
		"wall": wall.remaining(), "phase": int(phase), "current": current,
		"drawn": drawn if current == seat else -1,
		"claim_tile": claim_tile, "claim_from": claim_from, "robbing": robbing,
		"hand_index": hand_index, "match_hands": match_hands,
		"actions": legal_actions(seat).duplicate(true),
	}


func to_dict() -> Dictionary:
	var ms: Array = []
	for s in 4:
		var row: Array = []
		for m: Meld in melds[s]:
			row.append(m.to_dict())
		ms.append(row)
	return {
		"bonuses": bonuses.duplicate(true), "flower_draw": flower_draw,
		"rules": rules.id(), "rng_seed": rng.seed, "rng_state": rng.state, "wall": wall.to_dict(),
		"hands": hands.duplicate(true), "melds": ms, "discards": discards.duplicate(true),
		"log": discard_log.duplicate(true), "scores": scores.duplicate(), "dealer": dealer,
		"hand_index": hand_index, "match_hands": match_hands, "current": current, "phase": int(phase),
		"drawn": drawn, "kong_draw": kong_draw, "claim_tile": claim_tile, "claim_from": claim_from,
		"robbing": robbing, "options": options.duplicate(true), "responses": responses.duplicate(true),
		"dice": dice.duplicate(), "result": last_result.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	rules = RuleSet.create(d["rules"])
	rng.seed = d["rng_seed"]
	rng.state = d["rng_state"]
	wall.from_dict(d["wall"])
	bonuses = d.get("bonuses", [[], [], [], []]).duplicate(true)
	flower_draw = d.get("flower_draw", false)
	hands = []
	melds = []
	for s in 4:
		var h: Array[int] = []
		h.assign(d["hands"][s])
		hands.append(h)
		var row: Array[Meld] = []
		for m: Dictionary in d["melds"][s]:
			row.append(Meld.from_dict(m))
		melds.append(row)
	discards = d["discards"].duplicate(true)
	discard_log = d["log"].duplicate(true)
	scores.assign(d["scores"])
	dealer = d["dealer"]
	hand_index = d["hand_index"]
	match_hands = d["match_hands"]
	current = d["current"]
	phase = d["phase"] as Phase
	drawn = d["drawn"]
	kong_draw = d["kong_draw"]
	claim_tile = d["claim_tile"]
	claim_from = d["claim_from"]
	robbing = d["robbing"]
	options = d["options"].duplicate(true)
	responses = d["responses"].duplicate(true)
	dice.assign(d["dice"])
	last_result = d["result"].duplicate(true)
