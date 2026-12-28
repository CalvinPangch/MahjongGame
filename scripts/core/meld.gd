class_name Meld
extends RefCounted
## A declared set. Concealed kongs are declared too, and are shown to everyone
## as the Zung Jung rules require.

enum Kind { CHI, PONG, KONG_EXPOSED, KONG_ADDED, KONG_CONCEALED }

var kind: Kind = Kind.CHI
var tiles: Array[int] = []
var claimed := -1 ## physical id taken from another player, or -1
var from_seat := -1


static func make(p_kind: Kind, p_tiles: Array[int], p_claimed: int = -1, p_from: int = -1) -> Meld:
	var m := Meld.new()
	m.kind = p_kind
	m.tiles = p_tiles.duplicate()
	# The last physical tile of an upgraded pong is its cap, even after a reload.
	if p_kind != Kind.KONG_ADDED:
		m.tiles.sort()
	m.claimed = p_claimed
	m.from_seat = p_from
	return m


## Lowest tile type in the set.
func base_type() -> int:
	return tiles[0] >> 2


func is_kong() -> bool:
	return kind >= Kind.KONG_EXPOSED


func is_concealed() -> bool:
	return kind == Kind.KONG_CONCEALED


func to_dict() -> Dictionary:
	return {"kind": int(kind), "tiles": tiles.duplicate(), "claimed": claimed, "from": from_seat}


static func from_dict(d: Dictionary) -> Meld:
	var t: Array[int] = []
	t.assign(d["tiles"])
	return make(d["kind"] as Kind, t, d["claimed"], d["from"])
