class_name WallManager
extends RefCounted
## The shuffled wall. Normal draws come from the front, kong supplements from the back.
## A constant dead wall is never drawn.

var tiles: Array[int] = []
var head := 0
var tail := 0
var dead_wall := 14


func build(rng: RandomNumberGenerator, tile_count: int = TileManager.TILE_COUNT, dead: int = 14) -> void:
	tiles.clear()
	for i in tile_count:
		tiles.append(i)
	for i in range(tile_count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := tiles[i]
		tiles[i] = tiles[j]
		tiles[j] = tmp
	head = 0
	tail = tile_count
	dead_wall = dead


func remaining() -> int:
	return tail - head - dead_wall


func draw() -> int:
	if remaining() <= 0:
		return -1
	head += 1
	return tiles[head - 1]


func draw_supplement() -> int:
	if remaining() <= 0:
		return -1
	tail -= 1
	return tiles[tail]


func to_dict() -> Dictionary:
	return {"tiles": tiles.duplicate(), "head": head, "tail": tail, "dead": dead_wall}


func from_dict(d: Dictionary) -> void:
	tiles.assign(d["tiles"])
	head = d["head"]
	tail = d["tail"]
	dead_wall = d["dead"]
