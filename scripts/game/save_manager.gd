extends Node
## Autoload. Match save, statistics and history. Writes go to a temporary file first,
## so an interrupted save never destroys the previous one.

const VERSION := 1
var match_path := "user://match.sav"
var stats_path := "user://stats.sav"
var stats := {}


func _ready() -> void:
	var d: Variant = _read(stats_path)
	stats = _blank_stats()
	if d is Dictionary:
		stats.merge(d, true)


func _blank_stats() -> Dictionary:
	return {"hands": 0, "wins": 0, "self_draws": 0, "responsible": 0, "points": 0, "best": 0, "best_name": "", "matches": 0, "first": 0, "patterns": {}, "history": []}


func _slot(mode: String) -> String:
	return match_path + ".sg" if mode == "singapore" else match_path


func save_match(state: Dictionary) -> bool:
	return _write(_slot(state.get("tm", {}).get("rules", "zung_jung")), state)


func load_match(mode: String = "zung_jung") -> Dictionary:
	var d: Variant = _read(_slot(mode))
	if d is Dictionary and d.has("tm") and d.has("level"):
		return d
	return {}


func has_match(mode: String = "zung_jung") -> bool:
	return not load_match(mode).is_empty()


func clear_match(mode: String = "zung_jung") -> void:
	var path := _slot(mode)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# Zung Jung records keep their original keys for existing installations.
# Never average tai and Zung Jung points together.
func _ledger(mode: String) -> Dictionary:
	if mode != "singapore":
		return stats
	if not stats.has(mode):
		stats[mode] = _blank_stats()
	return stats[mode]


func record_hand(r: Dictionary, mode: String = "zung_jung") -> void:
	var ledger := _ledger(mode)
	ledger["hands"] += 1
	if r["winner"] == 0:
		var pts: int = r["score"]["points"]
		ledger["wins"] += 1
		ledger["points"] += pts
		if r["self_draw"]:
			ledger["self_draws"] += 1
		if pts > ledger["best"]:
			ledger["best"] = pts
			ledger["best_name"] = r["score"]["patterns"][0]["name"]
		for p: Dictionary in r["score"]["patterns"]:
			ledger["patterns"][p["id"]] = ledger["patterns"].get(p["id"], 0) + 1
	elif r.get("responsible", -1) == 0:
		ledger["responsible"] += 1
	_write(stats_path, stats)


func record_match(scores: Array, level: int, hands: int, mode: String = "zung_jung") -> int:
	var ledger := _ledger(mode)
	var place := 1
	for s in range(1, 4):
		if scores[s] > scores[0]:
			place += 1
	ledger["matches"] += 1
	if place == 1:
		ledger["first"] += 1
	var h: Array = ledger["history"]
	h.push_front({"date": Time.get_date_string_from_system(), "level": level, "hands": hands, "scores": scores.duplicate(), "place": place})
	if h.size() > 50:
		h.resize(50)
	_write(stats_path, stats)
	return place


func reset_stats() -> void:
	stats = _blank_stats()
	_write(stats_path, stats)


func _write(path: String, data: Dictionary) -> bool:
	var body := var_to_bytes(data)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_32(VERSION)
	f.store_32(body.size())
	f.store_32(hash(body))
	f.store_buffer(body)
	f.flush()
	var complete := f.get_error() == OK and f.get_length() == body.size() + 12
	f.close()
	if complete and DirAccess.rename_absolute(path + ".tmp", path) == OK:
		return true
	# Keep the previous save if the device is full or replacement fails.
	DirAccess.remove_absolute(path + ".tmp")
	return false


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 12 or f.get_32() != VERSION:
		return null
	var size := f.get_32()
	var sum := f.get_32()
	var body := f.get_buffer(size)
	if body.size() != size or hash(body) != sum:
		return null
	return bytes_to_var(body)
