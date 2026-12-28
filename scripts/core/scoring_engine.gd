class_name ScoringEngine
extends RefCounted
## Zung Jung v3.3 pattern scoring. Tries every legal reading of the hand and keeps
## the highest ("freedom of count").

const LIMIT := 320

## id: [points, English, Chinese, plain description]
const PATTERNS: Dictionary = {
	"all_sequences": [5, "All Sequences", "平和", "Four runs, no triplets"],
	"concealed_hand": [5, "Concealed Hand", "門前清", "No sets claimed from others"],
	"no_terminals": [5, "No Terminals", "斷么九", "Only number tiles 2 to 8"],
	"mixed_one_suit": [40, "Mixed One-Suit", "混一色", "One suit plus honors"],
	"pure_one_suit": [80, "Pure One-Suit", "清一色", "One suit only"],
	"nine_gates": [480, "Nine Gates", "九蓮寶燈", "Concealed 1112345678999 waiting on nine tiles"],
	"value_honor": [10, "Value Honor", "番牌", "Triplet of dragons or your seat wind"],
	"small_three_dragons": [40, "Small Three Dragons", "小三元", "Two dragon triplets and a dragon pair"],
	"big_three_dragons": [130, "Big Three Dragons", "大三元", "Three dragon triplets"],
	"small_three_winds": [30, "Small Three Winds", "小三風", "Two wind triplets and a wind pair"],
	"big_three_winds": [120, "Big Three Winds", "大三風", "Three wind triplets"],
	"small_four_winds": [320, "Small Four Winds", "小四喜", "Three wind triplets and a wind pair"],
	"big_four_winds": [400, "Big Four Winds", "大四喜", "Four wind triplets"],
	"all_honors": [320, "All Honors", "字一色", "Winds and dragons only"],
	"all_triplets": [30, "All Triplets", "對對和", "Four triplets or kongs"],
	"two_concealed_triplets": [5, "Two Concealed Triplets", "二暗刻", "Two self-drawn triplets"],
	"three_concealed_triplets": [30, "Three Concealed Triplets", "三暗刻", "Three self-drawn triplets"],
	"four_concealed_triplets": [125, "Four Concealed Triplets", "四暗刻", "Four self-drawn triplets"],
	"one_kong": [5, "One Kong", "一槓", "One kong"],
	"two_kong": [20, "Two Kong", "二槓", "Two kongs"],
	"three_kong": [120, "Three Kong", "三槓", "Three kongs"],
	"four_kong": [480, "Four Kong", "四槓", "Four kongs"],
	"two_identical": [10, "Two Identical Sequences", "一般高", "The same run twice in one suit"],
	"two_identical_twice": [60, "Two Identical Sequences Twice", "兩般高", "Two different doubled runs"],
	"three_identical": [120, "Three Identical Sequences", "一色三同順", "The same run three times in one suit"],
	"four_identical": [480, "Four Identical Sequences", "一色四同順", "The same run four times in one suit"],
	"three_similar_sequences": [35, "Three Similar Sequences", "三色同順", "The same run in all three suits"],
	"small_three_similar": [30, "Small Three Similar Triplets", "三色小同刻", "One number: two triplets and a pair across suits"],
	"three_similar_triplets": [120, "Three Similar Triplets", "三色同刻", "The same triplet in all three suits"],
	"nine_tile_straight": [40, "Nine-Tile Straight", "一氣通貫", "123, 456 and 789 in one suit"],
	"three_consecutive": [100, "Three Consecutive Triplets", "三連刻", "Three triplets in a row in one suit"],
	"four_consecutive": [200, "Four Consecutive Triplets", "四連刻", "Four triplets in a row in one suit"],
	"mixed_lesser": [40, "Mixed Lesser Terminals", "混全帶么", "Every set and the pair has a terminal or honor"],
	"pure_lesser": [50, "Pure Lesser Terminals", "純全帶么", "Every set and the pair has a 1 or 9"],
	"mixed_greater": [100, "Mixed Greater Terminals", "混么九", "Only terminals and honors"],
	"pure_greater": [400, "Pure Greater Terminals", "清么九", "Only 1s and 9s"],
	"final_draw": [10, "Final Draw", "海底撈月", "Won on the last tile of the wall"],
	"final_discard": [10, "Final Discard", "河底撈魚", "Won on the last discard"],
	"win_on_kong": [10, "Win on Kong", "嶺上開花", "Won on a kong's replacement tile"],
	"robbing_kong": [10, "Robbing a Kong", "搶槓", "Won on a tile added to a kong"],
	"blessing_heaven": [155, "Blessing of Heaven", "天和", "Dealer wins on the opening hand"],
	"blessing_earth": [155, "Blessing of Earth", "地和", "Won on the dealer's first discard"],
	"thirteen_terminals": [160, "Thirteen Terminals", "十三么九", "Thirteen Orphans: one of each terminal and honor, plus a pair"],
	"seven_pairs": [30, "Seven Pairs", "七對子", "Seven pairs"],
	"chicken": [1, "Chicken Hand", "雞和", "A complete hand with no pattern"],
}


## ctx keys:
##   concealed: Array[int]  physical ids in hand, INCLUDING the winning tile
##   melds: Array[Meld]
##   win_tile: int          physical id
##   self_draw: bool
##   seat_wind: int         0 East .. 3 North
##   last_tile, kong_draw, robbing, heaven, earth: bool (optional)
static func evaluate(ctx: Dictionary) -> Dictionary:
	var melds: Array = ctx["melds"]
	var concealed: Array = ctx["concealed"]
	var c := TileManager.counts_of(concealed)
	if not MahjongRulesEngine.is_winning(c, melds.size()):
		return {}
	var candidates: Array = []
	for d in MahjongRulesEngine.decompose(c):
		candidates.append(_score_standard(d, c, ctx))
	if melds.is_empty():
		if MahjongRulesEngine.is_thirteen_orphans(c):
			candidates.append(["thirteen_terminals"])
		if MahjongRulesEngine.is_seven_pairs(c):
			candidates.append(_score_seven_pairs(c))
	var best := {}
	for ids: Array in candidates:
		var r := _total(ids + _incidental(ctx))
		if best.is_empty() or r["raw"] > best["raw"] or (r["raw"] == best["raw"] and r["points"] > best["points"]):
			best = r
	return best


static func _total(ids: Array) -> Dictionary:
	var tally := {}
	var sum := 0
	var top_id := ""
	var top := 0
	for id: String in ids:
		var pts: int = PATTERNS[id][0]
		tally[id] = tally.get(id, 0) + 1
		sum += pts
		if pts > top:
			top = pts
			top_id = id
	var rows: Array[Dictionary] = []
	if top >= LIMIT:
		rows.append(_row(top_id, 1))
		return {"points": top, "raw": 100000 + top, "patterns": rows, "limit": true}
	if sum == 0:
		rows.append(_row("chicken", 1))
		return {"points": 1, "raw": 1, "patterns": rows, "limit": false}
	for id: String in tally:
		rows.append(_row(id, tally[id]))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["points"] > b["points"])
	return {"points": mini(sum, LIMIT), "raw": sum, "patterns": rows, "limit": sum >= LIMIT}


static func _row(id: String, n: int) -> Dictionary:
	var p: Array = PATTERNS[id]
	return {"id": id, "count": n, "points": int(p[0]) * n, "name": p[1], "chinese": p[2], "desc": p[3]}


static func _incidental(ctx: Dictionary) -> Array:
	var out: Array = []
	if ctx.get("last_tile", false):
		out.append("final_draw" if ctx["self_draw"] else "final_discard")
	if ctx.get("kong_draw", false) and ctx["self_draw"]:
		out.append("win_on_kong")
	if ctx.get("robbing", false):
		out.append("robbing_kong")
	if ctx.get("heaven", false):
		out.append("blessing_heaven")
	if ctx.get("earth", false):
		out.append("blessing_earth")
	return out


## Patterns that depend only on which tiles are present.
static func _composition(c: PackedInt32Array) -> Array:
	var suits := {}
	var honors := false
	var simples_only := true
	var ends_only := true
	for t in 34:
		if c[t] == 0:
			continue
		if t >= 27:
			honors = true
		else:
			suits[t / 9] = true
		if TileManager.is_terminal_or_honor(t):
			simples_only = false
		else:
			ends_only = false
	var out: Array = []
	if simples_only:
		out.append("no_terminals")
	if suits.is_empty():
		out.append("all_honors")
	elif suits.size() == 1:
		out.append("mixed_one_suit" if honors else "pure_one_suit")
	if ends_only and not suits.is_empty():
		out.append("mixed_greater" if honors else "pure_greater")
	return out


static func _score_seven_pairs(c: PackedInt32Array) -> Array:
	return ["seven_pairs"] + _composition(c)


static func _score_standard(d: Dictionary, conc: PackedInt32Array, ctx: Dictionary) -> Array:
	var melds: Array = ctx["melds"]
	var win_type: int = ctx["win_tile"] >> 2
	var self_draw: bool = ctx["self_draw"]
	var pair: int = d["pair"]
	var seqs: Array[int] = []
	var trips: Array[int] = []
	var kongs := 0
	var exposed := false
	var hidden_trips := 0
	var all := conc.duplicate()
	var win_fits_elsewhere := pair == win_type
	var win_in_trip := false
	for s: Array in d["sets"]:
		var b: int = s[1]
		if s[0]:
			seqs.append(b)
			if win_type >= b and win_type <= b + 2:
				win_fits_elsewhere = true
		else:
			trips.append(b)
			hidden_trips += 1
			if b == win_type:
				win_in_trip = true
	if win_in_trip and not self_draw and not win_fits_elsewhere:
		hidden_trips -= 1
	for m: Meld in melds:
		for id in m.tiles:
			all[id >> 2] += 1
		if m.kind == Meld.Kind.CHI:
			seqs.append(m.base_type())
		else:
			trips.append(m.base_type())
		if m.is_kong():
			kongs += 1
		if m.is_concealed():
			hidden_trips += 1
		else:
			exposed = true

	var out: Array = _composition(all)
	# 1. Trivial
	if seqs.size() == 4:
		out.append("all_sequences")
	if not exposed:
		out.append("concealed_hand")
	# 2. Nine Gates: the 13 tiles before the winning tile must be 1112345678999.
	if melds.is_empty() and out.has("pure_one_suit") and _is_nine_gates(conc, win_type):
		out.append("nine_gates")
	# 3. Honors
	var seat: int = TileManager.EAST + int(ctx["seat_wind"])
	var dragons := 0
	var winds := 0
	for t in trips:
		if TileManager.is_dragon(t):
			dragons += 1
			out.append("value_honor")
		elif TileManager.is_wind(t):
			winds += 1
			if t == seat:
				out.append("value_honor")
	if dragons == 3:
		out.append("big_three_dragons")
	elif dragons == 2 and TileManager.is_dragon(pair):
		out.append("small_three_dragons")
	var wind_pair := TileManager.is_wind(pair)
	if winds == 4:
		out.append("big_four_winds")
	elif winds == 3:
		out.append("small_four_winds" if wind_pair else "big_three_winds")
	elif winds == 2 and wind_pair:
		out.append("small_three_winds")
	# 4. Triplets and kongs
	if trips.size() == 4:
		out.append("all_triplets")
	if hidden_trips >= 2:
		out.append(["two_concealed_triplets", "three_concealed_triplets", "four_concealed_triplets"][hidden_trips - 2])
	if kongs >= 1:
		out.append(["one_kong", "two_kong", "three_kong", "four_kong"][kongs - 1])
	# 5. Identical sequences
	var seq_n := {}
	for b in seqs:
		seq_n[b] = seq_n.get(b, 0) + 1
	var twos := 0
	var most := 0
	for b: int in seq_n:
		most = maxi(most, seq_n[b])
		if seq_n[b] == 2:
			twos += 1
	if most == 4:
		out.append("four_identical")
	elif most == 3:
		out.append("three_identical")
	elif twos == 2:
		out.append("two_identical_twice")
	elif twos == 1:
		out.append("two_identical")
	# 6. Similar sets
	for r in 7:
		if seq_n.has(r) and seq_n.has(r + 9) and seq_n.has(r + 18):
			out.append("three_similar_sequences")
			break
	for r in 9:
		var hit := 0
		for s in 3:
			if trips.has(r + s * 9):
				hit += 1
		if hit == 3:
			out.append("three_similar_triplets")
			break
		if hit == 2 and pair < 27 and pair % 9 == r and not trips.has(pair):
			out.append("small_three_similar")
			break
	# 7. Consecutive sets
	for s in 3:
		if seq_n.has(s * 9) and seq_n.has(s * 9 + 3) and seq_n.has(s * 9 + 6):
			out.append("nine_tile_straight")
	var run := 0
	var longest := 0
	for t in 27:
		if t % 9 == 0:
			run = 0
		run = run + 1 if trips.has(t) else 0
		longest = maxi(longest, run)
	if longest == 4:
		out.append("four_consecutive")
	elif longest == 3:
		out.append("three_consecutive")
	# 8. Terminals (the Greater forms were decided by composition)
	if not out.has("mixed_greater") and not out.has("pure_greater") and not out.has("all_honors"):
		var every := TileManager.is_terminal_or_honor(pair)
		var honors := pair >= 27
		for t in trips:
			every = every and TileManager.is_terminal_or_honor(t)
			honors = honors or t >= 27
		for b in seqs:
			every = every and (b % 9 == 0 or b % 9 == 6)
		if every:
			out.append("mixed_lesser" if honors else "pure_lesser")
	return out


static func _is_nine_gates(c: PackedInt32Array, win_type: int) -> bool:
	if win_type >= 27:
		return false
	var base := win_type / 9 * 9
	for i in 9:
		var need := 3 if i == 0 or i == 8 else 1
		var have := c[base + i] - (1 if base + i == win_type else 0)
		if have != need:
			return false
	return true
