class_name SingaporeRules
extends RuleSet
## Jade Table's Singapore house rules. Points on the result card are tai.
## The score ledger uses chips. No mid-hand side payments.

# English, simplified Chinese, traditional Chinese, tai.
const PATTERNS := {
	"own_flower": ["Seat flower", "正花", "正花", 1],
	"own_season": ["Seat season", "正季", "正季", 1],
	"animals": ["Animals", "动物牌", "動物牌", 1],
	"garden": ["Complete flowers", "花齐", "花齊", 1],
	"year": ["Four seasons", "四季齐", "四季齊", 1],
	"zoo": ["Four animals", "四兽齐", "四獸齊", 1],
	"replacement": ["Replacement win", "杠上开花", "槓上開花", 1],
	"rob": ["Robbing a kong", "抢杠和", "搶槓和", 1],
	"last": ["Last tile win", "海底和", "海底和", 1],
	"closed": ["Concealed self-draw", "门清自摸", "門清自摸", 1],
	"dragon": ["Dragon sets", "三元刻", "三元刻", 1],
	"seat": ["Seat wind set", "门风刻", "門風刻", 1],
	"round": ["Round wind set", "圈风刻", "圈風刻", 1],
	"little": ["Small Ping Hu", "臭平和", "臭平和", 1],
	"ping": ["Ping Hu", "平和", "平和", 4],
	"trips": ["All triplets", "碰碰和", "碰碰和", 2],
	"half": ["Half flush", "混一色", "混一色", 2],
	"pure": ["Full flush", "清一色", "清一色", 4],
	"honors": ["Honors only", "字一色", "字一色", 5],
	"pairs": ["Seven pairs", "七对", "七對", 2],
	"orphans": ["Thirteen orphans", "十三幺", "十三么", 5],
	"dragons": ["Big three dragons", "大三元", "大三元", 5],
	"winds": ["Big four winds", "大四喜", "大四喜", 5],
	"first": ["Opening win", "天和或地和", "天和或地和", 5],
}


func id() -> String: return "singapore"
func display_name() -> String: return "Singapore Mahjong"
func tile_count() -> int: return TileManager.MAX_TILES
func dead_wall() -> int: return 15
func minimum_points() -> int: return 1
func dealer_repeats_on_win() -> bool: return true


static func _add(rows: Array, key: String, count: int = 1) -> void:
	if count <= 0:
		return
	var p: Array = PATTERNS[key]
	rows.append({"id": "sg_" + key, "name": p[0], "chinese": p[2], "desc": p[0],
		"points": p[3] * count, "count": count})


static func bonus_rows(ids: Array, wind: int) -> Array:
	var rows := []
	var groups := [0, 0, 0]
	for id: int in ids:
		var index := id - TileManager.TILE_COUNT
		groups[index / 4] += 1
		if index == wind:
			_add(rows, "own_flower")
		elif index == wind + 4:
			_add(rows, "own_season")
	_add(rows, "animals", groups[2])
	for i in 3:
		if groups[i] == 4:
			_add(rows, ["garden", "year", "zoo"][i])
	return rows


static func _score(rows: Array) -> Dictionary:
	var raw := 0
	for row: Dictionary in rows:
		raw += row["points"]
	return {"patterns": rows, "raw": raw, "points": mini(raw, 5), "limit": raw >= 5}


func evaluate(ctx: Dictionary) -> Dictionary:
	var c := TileManager.counts_of(ctx["concealed"])
	var melds: Array = ctx["melds"]
	if not MahjongRulesEngine.is_winning(c, melds.size()):
		return {}
	var flowers: Array = ctx.get("bonuses", [])
	var rows := bonus_rows(flowers, ctx["seat_wind"])
	if ctx.get("flower_draw", false) or ctx.get("kong_draw", false):
		_add(rows, "replacement")
	if ctx.get("robbing", false):
		_add(rows, "rob")
	if ctx.get("last_tile", false):
		_add(rows, "last")
	if ctx.get("heaven", false) or ctx.get("earth", false):
		_add(rows, "first")
	var all := c.duplicate()
	var closed: bool = ctx["self_draw"]
	var exposed_trips: Array[int] = []
	for m: Meld in melds:
		closed = closed and m.is_concealed()
		if m.kind != Meld.Kind.CHI:
			exposed_trips.append(m.base_type())
		for tile: int in m.tiles:
			all[tile >> 2] += 1
	if closed:
		_add(rows, "closed")
	var suits := {}
	var honors := false
	for t in 34:
		if all[t] > 0:
			if t >= 27:
				honors = true
			else:
				suits[t / 9] = true
	if suits.is_empty():
		_add(rows, "honors")
	elif suits.size() == 1:
		_add(rows, "half" if honors else "pure")
	var best := {}
	if melds.is_empty():
		if MahjongRulesEngine.is_thirteen_orphans(c):
			_add(rows, "orphans")
			return _score(rows)
		if MahjongRulesEngine.is_seven_pairs(c):
			var pairs := rows.duplicate()
			_add(pairs, "pairs")
			best = _score(pairs)
	var own: int = 27 + ctx["seat_wind"]
	var prevailing: int = 27 + ctx.get("round_wind", 0)
	for d in MahjongRulesEngine.decompose(c):
		var parts := rows.duplicate()
		var trips := exposed_trips.duplicate()
		for group: Array in d["sets"]:
			if not group[0]:
				trips.append(group[1])
		var dragons := 0
		var winds := 0
		for t: int in trips:
			if t >= 31:
				dragons += 1
			elif t >= 27:
				winds += 1
			if t == own:
				_add(parts, "seat")
			if t == prevailing:
				_add(parts, "round")
		if dragons == 3:
			_add(parts, "dragons")
		else:
			_add(parts, "dragon", dragons)
		if winds == 4:
			_add(parts, "winds")
		if trips.size() == 4:
			_add(parts, "trips")
		elif trips.is_empty() and d["pair"] < 31 and d["pair"] not in [own, prevailing]:
			var before := c.duplicate()
			before[ctx["win_tile"] >> 2] -= 1
			if ctx["self_draw"] or MahjongRulesEngine.waits(before, melds.size()).size() > 1:
				_add(parts, "ping" if flowers.is_empty() else "little")
		var candidate := _score(parts)
		if candidate["raw"] > best.get("raw", -1):
			best = candidate
	return best


func settle(value: int, winner: int, responsible: int) -> Array[int]:
	var base := 1 << (clampi(value, 1, 5) - 1)
	var delta: Array[int] = [0, 0, 0, 0]
	for s in 4:
		if s == winner:
			continue
		delta[s] = -base * (2 if responsible == -1 or responsible == s else 1)
		delta[winner] -= delta[s]
	return delta
