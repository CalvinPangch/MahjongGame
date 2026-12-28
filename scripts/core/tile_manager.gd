class_name TileManager
extends RefCounted
## Tile identity helpers. Pure data: no nodes, no rendering.
##
## A playable tile has id 0..135. Its type is id / 4 (0..33):
##   0..8   Characters 1-9      9..17  Circles 1-9     18..26 Bamboo 1-9
##   27..30 East South West North                      31..33 Red Green White

const TILE_COUNT := 136
const TYPE_COUNT := 34
# Bonus tiles are singletons, never part of the 34-type hand histogram.
const BONUS_NAMES := ["Plum", "Orchid", "Chrysanthemum", "Bamboo plant", "Spring", "Summer", "Autumn", "Winter", "Cat", "Mouse", "Rooster", "Centipede"]
const MAX_TILES := TILE_COUNT + 12
const EAST := 27
const SOUTH := 28
const WEST := 29
const NORTH := 30
const RED := 31
const GREEN := 32
const WHITE := 33
const WIND_NAMES: Array[String] = ["East", "South", "West", "North"]
const WIND_GLYPHS: Array[String] = ["東", "南", "西", "北"]
const SUIT_NAMES: Array[String] = ["Characters", "Circles", "Bamboo"]
const NUMERALS: Array[String] = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
const TERMINALS_AND_HONORS: Array[int] = [0, 8, 9, 17, 18, 26, 27, 28, 29, 30, 31, 32, 33]


static func type_of(id: int) -> int:
	return id >> 2


static func is_honor(type: int) -> bool:
	return type >= 27


static func is_wind(type: int) -> bool:
	return type >= 27 and type <= 30


static func is_dragon(type: int) -> bool:
	return type >= 31


## 0..2 for number suits, 3 for honors.
static func suit_of(type: int) -> int:
	return 3 if type >= 27 else type / 9


## 1..9 for number tiles, 0 for honors.
static func rank_of(type: int) -> int:
	return 0 if type >= 27 else type % 9 + 1


static func is_terminal(type: int) -> bool:
	return type < 27 and (type % 9 == 0 or type % 9 == 8)


static func is_terminal_or_honor(type: int) -> bool:
	return type >= 27 or type % 9 == 0 or type % 9 == 8


static func name_of(type: int) -> String:
	if type < 27:
		return "%d %s" % [rank_of(type), SUIT_NAMES[suit_of(type)]]
	if type <= NORTH:
		return WIND_NAMES[type - EAST] + " Wind"
	return ["Red Dragon", "Green Dragon", "White Dragon"][type - RED]


## Verified Chinese name, used for accessibility labels and the rules reference.
static func chinese_of(type: int) -> String:
	if type < 27:
		return NUMERALS[rank_of(type) - 1] + ["萬", "筒", "索"][suit_of(type)]
	if type <= NORTH:
		return WIND_GLYPHS[type - EAST]
	return ["中", "發", "白"][type - RED]


static func counts_of(ids: Array) -> PackedInt32Array:
	var c := PackedInt32Array()
	c.resize(TYPE_COUNT)
	for id: int in ids:
		c[id >> 2] += 1
	return c


static func sort_ids(ids: Array[int]) -> void:
	ids.sort()


## Parses compact notation used by tests: "123m 456p 789s 1122z".
## z: 1-4 = E S W N, 5 = Red, 6 = Green, 7 = White.
static func parse_types(text: String) -> Array[int]:
	var out: Array[int] = []
	var digits: Array[int] = []
	for ch in text:
		if ch >= "1" and ch <= "9":
			digits.append(int(ch))
		elif ch in ["m", "p", "s", "z"]:
			var base: int = {"m": 0, "p": 9, "s": 18, "z": 27}[ch]
			for d in digits:
				out.append(base + d - 1)
			digits.clear()
	return out


## Turns types into distinct physical ids. `used` prevents reuse across calls.
static func types_to_ids(types: Array[int], used: Dictionary = {}) -> Array[int]:
	var out: Array[int] = []
	for t in types:
		for k in 4:
			var id := t * 4 + k
			if not used.has(id):
				used[id] = true
				out.append(id)
				break
	return out
