class_name MahjongRulesEngine
extends RefCounted
## Hand-shape analysis shared by every rule set: winning shapes, all legal
## decompositions, waits, and distance to ready (shanten).

const POW5: Array[int] = [1, 5, 25, 125, 625, 3125, 15625, 78125, 390625]
const HONOR_FLAG := 1 << 30
## Per-suit block table: index m * 2 + p -> best partial sets, -1 = unreachable.
static var _suit_memo: Dictionary = {}
static var _memo_lock := Mutex.new()


# --- Winning shapes -------------------------------------------------------

static func is_seven_pairs(c: PackedInt32Array) -> bool:
	var pairs := 0
	for n in c:
		if n & 1:
			return false
		pairs += n >> 1
	return pairs == 7


static func is_thirteen_orphans(c: PackedInt32Array) -> bool:
	var total := 0
	for t in TileManager.TERMINALS_AND_HONORS:
		if c[t] == 0:
			return false
		total += c[t]
	return total == 14


## Can these concealed tiles, plus `meld_count` declared sets, win?
static func is_winning(c: PackedInt32Array, meld_count: int) -> bool:
	var total := 0
	for n in c:
		total += n
	if total != 14 - meld_count * 3:
		return false
	if meld_count == 0 and (is_seven_pairs(c) or is_thirteen_orphans(c)):
		return true
	return _has_standard(c)


static func _has_standard(src: PackedInt32Array) -> bool:
	var c := src.duplicate()
	for t in 34:
		if c[t] >= 2:
			c[t] -= 2
			if _strip_sets(c, 0):
				return true
			c[t] += 2
	return false


static func _strip_sets(c: PackedInt32Array, from: int) -> bool:
	var i := from
	while i < 34 and c[i] == 0:
		i += 1
	if i == 34:
		return true
	if c[i] >= 3:
		c[i] -= 3
		var ok := _strip_sets(c, i)
		c[i] += 3
		if ok:
			return true
	if i < 27 and i % 9 <= 6 and c[i + 1] > 0 and c[i + 2] > 0:
		c[i] -= 1
		c[i + 1] -= 1
		c[i + 2] -= 1
		var ok2 := _strip_sets(c, i)
		c[i] += 1
		c[i + 1] += 1
		c[i + 2] += 1
		if ok2:
			return true
	return false


## Every distinct way to read the concealed tiles as sets plus one pair.
## Each entry: {"pair": type, "sets": [[is_sequence, base_type], ...]}
static func decompose(src: PackedInt32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in 34:
		if src[t] >= 2:
			var c := src.duplicate()
			c[t] -= 2
			_collect(c, 0, [], t, out)
	return out


static func _collect(c: PackedInt32Array, from: int, sets: Array, pair: int, out: Array[Dictionary]) -> void:
	var i := from
	while i < 34 and c[i] == 0:
		i += 1
	if i == 34:
		out.append({"pair": pair, "sets": sets.duplicate(true)})
		return
	if c[i] >= 3:
		var a := c.duplicate()
		a[i] -= 3
		_collect(a, i, sets + [[false, i]], pair, out)
	if i < 27 and i % 9 <= 6 and c[i + 1] > 0 and c[i + 2] > 0:
		var b := c.duplicate()
		b[i] -= 1
		b[i + 1] -= 1
		b[i + 2] -= 1
		_collect(b, i, sets + [[true, i]], pair, out)


## Tile types that complete the hand. `own_used` holds copies already in own melds.
static func waits(c: PackedInt32Array, meld_count: int, own_used: PackedInt32Array = PackedInt32Array()) -> Array[int]:
	var out: Array[int] = []
	var probe := c.duplicate()
	for t in 34:
		var held := c[t] + (own_used[t] if own_used.size() == 34 else 0)
		if held >= 4:
			continue
		probe[t] += 1
		if is_winning(probe, meld_count):
			out.append(t)
		probe[t] -= 1
	return out


# --- Shanten --------------------------------------------------------------

## -1 = complete, 0 = ready, n = n useful tiles away from ready.
static func shanten(c: PackedInt32Array, meld_count: int) -> int:
	var best := _standard_shanten(c, meld_count)
	if meld_count == 0:
		var pairs := 0
		for n in c:
			pairs += n >> 1
		best = mini(best, 6 - pairs)
		var kinds := 0
		var dup := 0
		for t in TileManager.TERMINALS_AND_HONORS:
			if c[t] > 0:
				kinds += 1
				if c[t] > 1:
					dup = 1
		best = mini(best, 13 - kinds - dup)
	return best


static func _standard_shanten(c: PackedInt32Array, meld_count: int) -> int:
	var acc := PackedInt32Array([0, -1, -1, -1, -1, -1, -1, -1, -1, -1])
	for s in 4:
		var key := 0
		var n := 9 if s < 3 else 7
		var base := s * 9
		for i in n:
			key += c[base + i] * POW5[i]
		if key == 0:
			continue
		var tab := _suit_table(key | (HONOR_FLAG if s == 3 else 0))
		var nxt := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1, -1, -1])
		for a in 10:
			var av := acc[a]
			if av < 0:
				continue
			for b in 10:
				var bv := tab[b]
				if bv < 0 or ((a & 1) and (b & 1)):
					continue
				var m := (a >> 1) + (b >> 1)
				if m > 4:
					continue
				var k := m * 2 + ((a & 1) | (b & 1))
				if av + bv > nxt[k]:
					nxt[k] = av + bv
		acc = nxt
	var best := 8
	for k in 10:
		if acc[k] < 0:
			continue
		var m := (k >> 1) + meld_count
		if m > 4:
			m = 4
		var t := mini(acc[k], 4 - m)
		best = mini(best, 8 - 2 * m - t - (k & 1))
	return best


static func _suit_table(key: int) -> PackedInt32Array:
	# Hints and bot turns share this cache. Lock once for the whole recursive
	# lookup and publish only complete, read-only tables to callers.
	_memo_lock.lock()
	var result := _suit_table_locked(key)
	_memo_lock.unlock()
	return result


static func _suit_table_locked(key: int) -> PackedInt32Array:
	if _suit_memo.has(key):
		return _suit_memo[key]
	var honor := (key & HONOR_FLAG) != 0
	var raw := key & ~HONOR_FLAG
	var flag := HONOR_FLAG if honor else 0
	var res := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1, -1, -1])
	if raw == 0:
		res[0] = 0
		_suit_memo[key] = res
		return res
	var i := 0
	while (raw / POW5[i]) % 5 == 0:
		i += 1
	var p := POW5[i]
	var n := (raw / p) % 5
	_merge(res, _suit_table_locked((raw - p) | flag), 0, 0, 0)
	if n >= 2:
		var rest := _suit_table_locked((raw - 2 * p) | flag)
		_merge(res, rest, 0, 1, 0)
		_merge(res, rest, 0, 0, 1)
	if n >= 3:
		_merge(res, _suit_table_locked((raw - 3 * p) | flag), 1, 0, 0)
	if not honor:
		var n1 := (raw / POW5[i + 1]) % 5 if i <= 7 else 0
		var n2 := (raw / POW5[i + 2]) % 5 if i <= 6 else 0
		if n1 > 0:
			_merge(res, _suit_table_locked(raw - p - POW5[i + 1]), 0, 0, 1)
		if n2 > 0:
			_merge(res, _suit_table_locked(raw - p - POW5[i + 2]), 0, 0, 1)
		if n1 > 0 and n2 > 0:
			_merge(res, _suit_table_locked(raw - p - POW5[i + 1] - POW5[i + 2]), 1, 0, 0)
	_suit_memo[key] = res
	return res


static func _merge(res: PackedInt32Array, src: PackedInt32Array, dm: int, dp: int, dt: int) -> void:
	for k in 10:
		var v := src[k]
		if v < 0 or (dp == 1 and (k & 1) == 1):
			continue
		var m := (k >> 1) + dm
		if m > 4:
			continue
		var j := m * 2 + ((k & 1) | dp)
		if v + dt > res[j]:
			res[j] = v + dt


## Useful draws for a 13-tile (3n+1) hand: {"shanten", "tiles": {type: unseen}, "total"}.
static func useful_draws(c: PackedInt32Array, meld_count: int, unseen: PackedInt32Array) -> Dictionary:
	var base := shanten(c, meld_count)
	var probe := c.duplicate()
	var found := {}
	var total := 0
	for t in 34:
		if unseen[t] <= 0 or c[t] >= 4:
			continue
		# An isolated tile can only help Thirteen Orphans.
		if not _touches(c, t) and not (meld_count == 0 and TileManager.is_terminal_or_honor(t)):
			continue
		probe[t] += 1
		if shanten(probe, meld_count) < base:
			found[t] = unseen[t]
			total += unseen[t]
		probe[t] -= 1
	return {"shanten": base, "tiles": found, "total": total}


static func _touches(c: PackedInt32Array, t: int) -> bool:
	if c[t] > 0:
		return true
	if t >= 27:
		return false
	var r := t % 9
	return (r >= 1 and c[t - 1] > 0) or (r >= 2 and c[t - 2] > 0) or (r <= 7 and c[t + 1] > 0) or (r <= 6 and c[t + 2] > 0)
