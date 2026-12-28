extends Node
## Drives the real game and saves screenshots.
## godot --path . --resolution 2796x1290 res://tests/shots.tscn -- --points=932x430 --safe=59,0,59,21 --out=/tmp/shots --only=menu,play

var out := "/tmp/shots"
var only: PackedStringArray = []
var gm: GameManager
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	SaveManager.match_path = "user://test_match.sav"
	SaveManager.stats_path = "user://test_stats.sav"
	SettingsManager.music = 0.0
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func want(n: String) -> bool:
	return only.is_empty() or only.has(n)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func snap(n: String) -> void:
	# Needs --fixed-fps 60: nothing is drawn between shots, so software rendering stays quick.
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
	print("shot ", n)


func until_human(limit: int = 6000) -> void:
	var i := 0
	while gm.state != GameManager.State.HUMAN and gm.state != GameManager.State.RESULT and i < limit:
		await get_tree().process_frame
		i += 1


func _run() -> void:
	await get_tree().process_frame
	gm = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(gm)
	await frames(5)
	if want("menu"):
		await get_tree().create_timer(0.5).timeout
		await snap("menu")
		(gm.ui._screen as MenuScreen)._show_setup(true)
		await get_tree().create_timer(0.5).timeout
		await snap("setup")
	if want("sheets"):
		for w: String in ["settings", "rules", "statistics"]:
			gm.ui.open_sheet(w)
			await get_tree().create_timer(0.4).timeout
			await snap("sheet_" + w)
		gm.ui._sheet.close()
	if want("deal"):
		gm.start_match(1, 16, 77)
		for i in 5:
			await get_tree().create_timer(0.8).timeout
			await snap("deal_%d" % i)
		await until_human()
	if want("play"):
		SettingsManager.reduced_motion = true
		gm.start_match(0, 16, 12)
		await until_human()
		await get_tree().create_timer(0.3).timeout
		await snap("play_start")
		gm._tap_tile(gm.tm.hands[0][3])
		await get_tree().create_timer(0.4).timeout
		await snap("play_selected")
	if want("mid"):
		SettingsManager.reduced_motion = true
		await _mid()
	if want("result"):
		await _result()
	if want("end"):
		gm.ui.show_match_end([184, -40, -96, -48], 1)
		await get_tree().create_timer(0.4).timeout
		await snap("end_win")
		gm.ui.show_match_end([-120, 260, -96, -44], 4)
		await get_tree().create_timer(0.4).timeout
		await snap("end_loss")
	get_tree().quit(1 if fails > 0 else 0)


func _advance_logic(tm: TurnManager, pred: Callable) -> bool:
	var ais: Array = []
	for s in 4:
		ais.append(AIPlayer.new(AIPlayer.Level.NORMAL, s))
	for i in 4000:
		if pred.call(tm):
			return true
		if tm.phase == TurnManager.Phase.HAND_OVER:
			if not tm.next_hand():
				return false
			continue
		for s in 4:
			var v := tm.view_for(s)
			if not v["actions"].is_empty():
				tm.submit(s, ais[s].decide(v))
				break
	return false


func _load(tm: TurnManager, lv: int) -> void:
	if gm.state != GameManager.State.MENU:
		gm.leave() # as in the game: stops any animation still running
	SaveManager.save_match({"tm": tm.to_dict(), "level": lv})
	gm.resume()
	await frames(4)


## Late positions with melds everywhere, and a claim prompt with several options.
func _mid() -> void:
	for sd in range(1, 400):
		var tm := TurnManager.new()
		tm.start_match(sd, 16)
		var ok := _advance_logic(tm, func(t: TurnManager) -> bool:
			return t.phase == TurnManager.Phase.DISCARD and t.current == 0 and t.drawn >= 0 and t.wall.remaining() < 34 and t.melds[0].size() >= 2 and t.melds[1].size() + t.melds[2].size() + t.melds[3].size() >= 5)
		if ok:
			await _load(tm, 0)
			await get_tree().create_timer(0.5).timeout
			await snap("mid_melds")
			break
	for sd in range(1, 600):
		var tm := TurnManager.new()
		tm.start_match(sd, 16)
		var ok := _advance_logic(tm, func(t: TurnManager) -> bool:
			return t.phase == TurnManager.Phase.CLAIMS and t.options[0].size() >= 5 and t.options[1].is_empty() and t.options[2].is_empty())
		if ok:
			await _load(tm, 1)
			await get_tree().create_timer(0.5).timeout
			await snap("mid_claims")
			break


func _result() -> void:
	for cfg: Array in [["win", 0, 40], ["lose", 2, 60]]:
		for sd in range(1, 900):
			var tm := TurnManager.new()
			tm.start_match(sd, 16)
			var ok := _advance_logic(tm, func(t: TurnManager) -> bool:
				return t.phase == TurnManager.Phase.HAND_OVER and t.last_result["winner"] == cfg[1] and t.last_result["score"]["points"] >= cfg[2] and t.last_result["score"]["patterns"].size() >= 3)
			if ok:
				await _load(tm, 1)
				await get_tree().create_timer(0.6).timeout
				await snap("result_" + cfg[0])
				(gm.ui._screen.find_child("ViewTable", true, false) as Button).pressed.emit()
				await snap("table_" + cfg[0])
				break
