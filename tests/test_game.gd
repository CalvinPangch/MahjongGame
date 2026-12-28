extends Node
## End-to-end: runs the real scene headlessly through real input events.
## godot --headless --fixed-fps 60 --path . res://tests/test_game.tscn -- --points=932x430 --safe=59,0,59,21

var gm: GameManager
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL " + label)


func _ready() -> void:
	SaveManager.match_path = "user://test_match.sav"
	SaveManager.stats_path = "user://test_stats.sav"
	SaveManager.clear_match()
	SaveManager.clear_match("singapore")
	SaveManager.reset_stats()
	SettingsManager.music = 0.0
	SettingsManager.reduced_motion = false
	SettingsManager.fast = false
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func until(pred: Callable, limit: int = 40000) -> bool:
	for i in limit:
		if pred.call():
			return true
		await get_tree().process_frame
	return false


func tap(p: Vector2) -> void:
	# Real touch events; Godot turns them into the mouse events the UI uses.
	var k := get_tree().root.get_screen_transform()
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = k * p
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)


func center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func settled() -> bool:
	return gm.state != GameManager.State.BUSY


func _tiles_match_layout() -> bool:
	var lay := gm.table.layout(gm.tm.to_dict())
	for id in lay.size():
		var node := gm.table.tiles[id]
		if (lay[id] == null) == node.visible:
			return false
		if lay[id] != null and (not node.transform.is_equal_approx(lay[id]["xf"]) or not is_equal_approx(node.get_instance_shader_parameter("face"), lay[id]["face"])):
			return false
	return true


func _run() -> void:
	gm = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(gm)
	await frames(5)
	await _pause_and_save_errors()
	await _touch()
	await _save_and_resume()
	await _language()
	await _claim_safety()
	await _result_card()
	await _animation_checks()
	await _full_match()
	await _singapore()
	_corrupt_save()
	await _duo_transition()
	await _layouts()
	await _memory()
	print("Results: %d passed, %d failed" % [passed, failed])
	SaveManager.clear_match()
	get_tree().quit(1 if failed > 0 else 0)


func _pause_and_save_errors() -> void:
	gm.start_match(1, 16, 4242)
	await frames(18)
	await tap(center(gm.ui.hud._menu))
	var before := var_to_str(gm.tm.to_dict())
	var xf := gm.table.tiles[0].transform
	check(get_tree().paused and gm.ui.sheet_open(), "pause during opening")
	await frames(1320)
	check(before == var_to_str(gm.tm.to_dict()), "no moves while paused for 22 seconds")
	check(xf.is_equal_approx(gm.table.tiles[0].transform), "deal animation is frozen")
	gm.notification(NOTIFICATION_APPLICATION_PAUSED)
	gm.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(get_tree().paused, "foregrounding preserves manual pause")
	gm.ui.open_sheet("rules")
	await frames(3)
	gm.ui._sheet.close()
	await frames(4)
	check(get_tree().paused and gm.ui._sheet.find_child("SaveAndLeave", true, false) != null, "rules return to pause")
	var path := SaveManager.match_path
	# A regular save file cannot be a parent directory.
	SaveManager.match_path = path + "/invalid.sav"
	var leave := gm.ui._sheet.find_child("SaveAndLeave", true, false) as Button
	await tap(center(leave))
	check(get_tree().paused and gm.state != GameManager.State.MENU, "failed save keeps the match")
	check(leave.text.contains("failed"), "failed save offers retry")
	SaveManager.match_path = path
	await tap(center(leave))
	await frames(3)
	check(gm.state == GameManager.State.MENU and not get_tree().paused, "retry saves and leaves")
	check(SaveManager.has_match(), "retry wrote a recoverable match")
	gm.resume()
	check(await until(settled), "resumed the interrupted deal")
	await frames(40)
	check(_tiles_match_layout(), "old deal cannot overwrite resumed tiles")
	SaveManager.match_path = path + "/invalid.sav"
	check(not gm.save() and gm.ui._save_warning.visible, "autosave failure visible")
	SaveManager.match_path = path
	await frames(3)
	await tap(center(gm.ui._save_warning))
	check(not gm.ui._save_warning.visible, "retry clears the warning")
	gm.ui.open_sheet("pause")
	await frames(3)
	gm.ui._sheet.close()
	await frames(3)
	check(not get_tree().paused, "resume releases pause")
	gm.leave()
	SaveManager.clear_match()
	gm.ui.show_menu()
	await frames(6)


func _touch() -> void:
	var menu := gm.ui._screen as MenuScreen
	await tap(center(menu._home.get_children().filter(func(c: Node) -> bool: return c is Button and c.text == "New match")[0]))
	check(menu._setup.visible, "tap New match opens setup")
	gm.start_match(1, 16, 4242)
	check(await until(func() -> bool: return gm.table.dice_focus > 0.99, 300), "camera moves to dice")
	await frames(26)
	var faces := true
	for i in 3:
		var up: Vector3 = AnimationManager.DIE_UP[gm.tm.dice[i]]
		var top := gm.table.dice[i].basis * up
		faces = faces and top.is_equal_approx(Vector3.UP * 2.0)
	check(faces, "each large die lands on its actual roll")
	check(await until(func() -> bool: return not gm.table.hand_slots.is_empty(), 180), "deal begins")
	check(gm.table.dice.all(func(d: Node3D) -> bool: return not d.visible), "dice cleared before dealing")
	check(is_zero_approx(gm.table.dice_focus), "wide camera restored before placing the rack")
	check(await until(settled), "first turn reached")
	while gm.tm.phase != TurnManager.Phase.DISCARD:
		gm._submit_human({"type": "pass"})
		await until(settled)
	await frames(40)
	check(_tiles_match_layout(), "tiles rest exactly on their layout after the deal")
	var small := 0
	for id: int in gm.table.hand_slots:
		var r: Rect2 = gm.table.hand_slots[id]
		if r.size.x < 44.0 or r.size.y < 44.0:
			small += 1
	check(small == 0, "hand touch targets are at least 44 pt (%d small)" % small)
	var ids: Array = gm.table.hand_slots.keys()
	var a: int = ids[2]
	var b: int = ids[6]
	await tap(gm.table.hand_slots[a].get_center())
	check(gm.table.selected == a, "tap raises a tile")
	await tap(gm.table.hand_slots[a].get_center())
	check(gm.table.selected == -1, "second tap lowers it")
	check(gm.tm.hands[0].has(a), "nothing was discarded")
	await tap(gm.table.hand_slots[a].get_center())
	await tap(gm.table.hand_slots[b].get_center())
	check(gm.table.selected == b, "tapping another tile moves the selection")
	var btn := gm.ui.hud._actions.get_node("DiscardButton") as Button
	await tap(center(btn))
	check(not gm.tm.hands[0].has(b), "Discard confirms")
	check(gm.tm.discards[0][-1]["tile"] == b, "tile reached the river")
	check(await until(settled), "play continues")


func _save_and_resume() -> void:
	gm.notification(NOTIFICATION_APPLICATION_PAUSED)
	var before := var_to_str(gm.tm.to_dict())
	gm.notification(NOTIFICATION_APPLICATION_RESUMED)
	gm.leave()
	await frames(5)
	check(gm.ui._screen is MenuScreen, "leaving returns to the menu")
	check(SaveManager.has_match(), "match saved")
	gm.resume()
	check(var_to_str(gm.tm.to_dict()) == before, "resume restores the exact position")
	await until(settled)
	await frames(30)
	check(_tiles_match_layout(), "tiles match after resuming")


func _rigged(pred: Callable) -> bool:
	for sd in range(1, 500):
		var tm := TurnManager.new()
		tm.start_match(sd, 16)
		var ais: Array = []
		for s in 4:
			ais.append(AIPlayer.new(AIPlayer.Level.NORMAL, s))
		while tm.phase != TurnManager.Phase.HAND_OVER and not pred.call(tm):
			for s in 4:
				var v := tm.view_for(s)
				if not v["actions"].is_empty():
					tm.submit(s, ais[s].decide(v))
					break
		if pred.call(tm):
			SaveManager.save_match({"tm": tm.to_dict(), "level": 1})
			gm.resume()
			return await until(settled)
	return false


func _pass_button() -> Button:
	return gm.ui.hud._actions.get_node_or_null("PassButton") as Button


func _language() -> void:
	var before := var_to_str(gm.tm.to_dict())
	var original := SettingsManager.language
	await tap(center(gm.ui.hud._menu))
	gm.ui.open_sheet("settings")
	await frames(14)
	for locale: String in ["zh_TW", "zh_CN", "en"]:
		var button := gm.ui._sheet.find_child("Language_" + locale, true, false) as Button
		await tap(center(button))
		await frames(3)
		var caption: String = {"zh_TW": "設定", "zh_CN": "设置", "en": "Settings"}[locale]
		check(button.button_pressed and tr("Settings") == caption, "settings translated in " + locale)
		check(gm.ui.hud._round.text.contains("Round" if locale == "en" else "圈"), "round translated in " + locale)
		var saved := ConfigFile.new()
		check(saved.load(SettingsManager.PATH) == OK and saved.get_value("prefs", "language") == locale, "language saved for " + locale)
	SettingsManager.set_language(original)
	gm.ui._sheet.close()
	await frames(4)
	gm.ui._sheet.close()
	await frames(4)
	check(not get_tree().paused and before == var_to_str(gm.tm.to_dict()), "switching language preserves a live hand")


func _claim_safety() -> void:
	# A discard, measured, then the claim prompt that follows it.
	var win := func(t: TurnManager) -> bool:
		return t.phase == TurnManager.Phase.CLAIMS and t.options[0].any(func(a: Dictionary) -> bool: return a["type"] == "hu") and t.options[1].is_empty() and t.options[2].is_empty() and t.options[3].is_empty()
	check(await _rigged(win), "found a win on a discard")
	check(gm.state == GameManager.State.HUMAN and _pass_button() != null, "win is offered")
	await frames(1)
	await tap(center(_pass_button()))
	check(gm.state == GameManager.State.HUMAN and _pass_button().text == "Pass", "a tap right after the prompt appears is ignored")
	await frames(35)
	await tap(center(_pass_button()))
	check(gm.state == GameManager.State.HUMAN and _pass_button().text == "Skip win?", "passing a win asks first")
	await tap(center(_pass_button()))
	check(gm.state == GameManager.State.HUMAN, "a double tap does not skip the win")
	await frames(35)
	await tap(center(_pass_button()))
	check(gm.tm.last_result.get("winner", -1) != 0 and gm.tm.claim_tile < 0, "a deliberate second tap passes")
	gm.leave()
	# With room to spare, ordinary prompts stay clear of the Discard button.
	var hud := gm.ui.hud
	hud.show()
	var tile: int = 4
	hud.show_discard(tile, [])
	await frames(2)
	var spot := (hud._actions.get_node("DiscardButton") as Control).get_global_rect()
	for list: Array in [[{"type": "pong"}, {"type": "pass"}], [{"type": "chi", "tiles": [0, 4]}, {"type": "pass"}], [{"type": "hu"}, {"type": "pong"}, {"type": "pass"}]]:
		hud.show_actions(list, 8)
		await frames(2)
		check(not hud._actions.get_global_rect().intersects(spot), "%d-button prompt avoids the Discard spot" % list.size())
	hud.clear_actions()
	hud.hide()


func _result_card() -> void:
	SettingsManager.music = 0.5
	SettingsManager.store()
	check(await _rigged(func(t: TurnManager) -> bool: return t.phase == TurnManager.Phase.HAND_OVER and t.last_result["winner"] > 0), "found an opponent's win")
	await frames(40)
	var w: int = gm.tm.last_result["winner"]
	var open := true
	for id: int in gm.tm.hands[w]:
		open = open and is_equal_approx(gm.table.tiles[id].get_instance_shader_parameter("face"), id >> 2)
	check(open, "resuming at a result lays the winning hand open")
	var win: int = gm.tm.last_result["tile"]
	var isolated := true
	for id: int in gm.tm.hands[w]:
		if id != win:
			var distance := gm.table.tiles[win].position.distance_to(gm.table.tiles[id].position)
			isolated = isolated and distance > TableView.TILE_W + 0.1
	check(isolated, "the winning tile has its own space after resume")
	var card := gm.ui._screen as ResultPanel
	await tap(center(card.find_child("ViewTable", true, false)))
	check(card._table_bar.visible, "View table clears the card")
	await tap(center(gm.ui.hud._menu))
	check(gm.ui.sheet_open() and get_tree().paused, "game menu opens while viewing the table")
	check(AudioManager._music.playing and not AudioManager._music.stream_paused, "music plays under the pause menu")
	gm.notification(NOTIFICATION_APPLICATION_PAUSED)
	check(AudioManager._music.stream_paused, "music stops in the background")
	gm.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(not AudioManager._music.stream_paused, "music returns in the foreground")
	gm.ui._sheet.close()
	await frames(3)
	await tap(center(card.find_child("ShowResult", true, false)))
	check(not card._table_bar.visible, "the card comes back")
	await frames(2)
	await tap(center(card.find_child("MenuButton", true, false)))
	check(gm.ui.sheet_open(), "menu opens from the card")
	await tap(center(gm.ui._sheet.find_child("SaveAndLeave", true, false)))
	await frames(4)
	check(gm.state == GameManager.State.MENU and not get_tree().paused, "can leave from a result")
	SaveManager.clear_match()
	SaveManager.reset_stats()
	SettingsManager.music = 0.0
	SettingsManager.store()


func _animation_checks() -> void:
	# The added tile can be any physical copy. Sorting must not replace it on top.
	for cap in range(16, 20):
		var tm := TurnManager.new()
		tm.start_match(42, 4)
		var pong: Array[int] = [16, 17, 18, 19]
		pong.erase(cap)
		tm.melds[0].append(Meld.make(Meld.Kind.PONG, pong, pong[0], 2))
		tm.hands[0].assign([cap])
		tm._complete_added_kong(0, cap)
		var saved := tm.to_dict()
		tm.from_dict(saved)
		check(tm.melds[0][0].tiles == pong + [cap], "keep pong and top tile %d through save/resume" % cap)
	gm.start_match(1, 4, 4242)
	check(await until(func() -> bool: return gm.table.dice_focus > 0.45, 300), "roll can be interrupted")
	gm.anim.skipping = true
	await frames(4)
	check(is_zero_approx(gm.table.dice_focus) and not gm.table.dice[0].visible, "skip cancels zoom and dice")
	gm.leave()
	await frames(3)
	SettingsManager.reduced_motion = true
	gm.start_match(1, 4, 4242)
	await frames(8)
	check(is_zero_approx(gm.table.dice_focus) and not gm.table.dice[0].visible and not gm.table.hand_slots.is_empty(), "reduced motion places the hand directly")
	gm.leave()
	SettingsManager.reduced_motion = false
	await frames(3)


## Plays to the end with an AI choosing for seat 0 through the human interface.
func _full_match() -> void:
	SettingsManager.fast = true
	gm.start_match(0, 4, 99)
	var bot := AIPlayer.new(AIPlayer.Level.NORMAL, 1)
	var results := 0
	var mismatches := 0
	var scores_match := true
	for i in 4000:
		if not await until(settled):
			break
		if gm.state == GameManager.State.MATCH_END:
			break
		if gm.state == GameManager.State.RESULT:
			results += 1
			await frames(3)
			for s in 4:
				scores_match = scores_match and gm.ui.hud.plaques[s]._shown == gm.tm.scores[s]
			scores_match = scores_match and gm.ui.hud._payment.is_empty()
			(gm.ui._screen.find_child("NextButton", true, false) as Button).pressed.emit()
			await frames(2)
			continue
		if i % 5 == 0:
			await frames(45)
			if not _tiles_match_layout():
				mismatches += 1
		gm._submit_human(bot.decide(gm.tm.view_for(0)))
		await frames(1)
	check(gm.state == GameManager.State.MATCH_END, "match reached final standings")
	check(scores_match, "score transfers finish on the correct totals before results")
	check(results == 4, "four results shown (%d)" % results)
	check(mismatches == 0, "animation never drifts from the rules (%d mismatches)" % mismatches)
	check(SaveManager.stats["hands"] == 4 and SaveManager.stats["matches"] == 1, "statistics recorded once per hand")
	check(SaveManager.stats["history"].size() == 1, "history recorded")
	check(not SaveManager.has_match(), "finished match is not resumable")


func _singapore() -> void:
	var sg := SingaporeRules.new()
	var match_state := TurnManager.new()
	match_state.rules = sg
	var valid := true
	var multiple := false
	for i in 80:
		match_state.start_match(8100 + i, 4, i % 4)
		var pile := match_state.wall
		var all := pile.tiles.slice(pile.head, pile.tail)
		for s in 4:
			var hand: Array = match_state.hands[s]
			var bonuses: Array = match_state.bonuses[s]
			valid = valid and hand.size() == (14 if s == match_state.dealer else 13)
			valid = valid and hand.max() < 136 and (bonuses.is_empty() or bonuses.min() >= 136)
			multiple = multiple or bonuses.size() >= 2
			all.append_array(hand)
			all.append_array(bonuses)
		all.sort()
		valid = valid and all == range(148) and pile.dead_wall == 15
	check(valid and multiple, "Singapore opening deals preserve every tile and replace all bonuses")
	var ids := TileManager.types_to_ids(TileManager.parse_types("111234m456p789s55z"))
	var ctx := {"concealed": ids, "melds": [], "win_tile": ids[-1], "seat_wind": 2, "self_draw": false}
	check(sg.evaluate(ctx)["points"] == 0 and sg.minimum_points() == 1, "zero tai cannot win")
	ctx["bonuses"] = [136, 140]
	check(sg.evaluate(ctx)["points"] == 0, "unmatched flowers have no value")
	ctx["bonuses"] = [138, 142, 145]
	check(sg.evaluate(ctx)["points"] == 3, "West scores chrysanthemum, autumn and mouse")
	ctx["bonuses"] = [136, 137, 138, 139, 140, 141, 142, 143]
	check(sg.evaluate(ctx)["points"] == 4, "two complete sets include two seat bonuses")
	ctx["bonuses"] = [144, 145, 146, 147]
	check(sg.evaluate(ctx)["points"] == 5, "four animals score the limit")
	ctx["flower_draw"] = true
	check(sg.evaluate(ctx)["points"] == 5 and sg.evaluate(ctx)["raw"] == 6, "tai capped at five")
	check(sg.settle(3, 1, 0) == [-8, 16, -4, -4] and sg.settle(2, 1, -1) == [-4, 12, -4, -4], "Singapore chip settlement")
	# Deliberately stack a short wall to test a bonus replacing another bonus.
	match_state.bonuses = [[], [], [], []]
	var wall := match_state.wall
	wall.tiles.assign(range(18))
	wall.tiles[0] = 139
	wall.tiles[17] = 144
	wall.head = 0
	wall.tail = 18
	match_state._begin_turn(0, false)
	check(match_state.bonuses[0] == [139, 144] and match_state.drawn == 16 and match_state.flower_draw and wall.remaining() == 0, "chain replaces from tail")
	wall.head = 0
	wall.tail = 16
	match_state._begin_turn(1, false)
	check(match_state.phase == TurnManager.Phase.HAND_OVER and match_state.last_result["winner"] == -1, "last bonus exhausts wall safely")

	SaveManager.clear_match("singapore")
	gm.start_match(1, 4, 22)
	gm.anim.skipping = true
	await until(settled)
	gm.leave()
	await frames(6)
	var old := var_to_str(SaveManager.load_match())
	var menu := gm.ui._screen as MenuScreen
	menu._show_setup(true)
	await frames(22)
	await tap(center(menu.find_child("Mode_zung_jung", true, false)))
	check(menu._mode == "zung_jung", "classic rules selectable")
	await tap(center(menu.find_child("Mode_singapore", true, false)))
	check(menu._mode == "singapore", "Singapore rules selectable")
	gm.start_match(1, 4, 12, "singapore")
	await until(settled)
	await frames(40)
	check(gm.tm.bonuses != [[], [], [], []] and _tiles_match_layout(), "bonus flights reach four racks")
	var saved := var_to_str(gm.tm.to_dict())
	gm.leave()
	await frames(5)
	check(SaveManager.has_match("singapore") and old == var_to_str(SaveManager.load_match()), "independent save slots")
	gm.resume("singapore")
	await frames(8)
	check(saved == var_to_str(gm.tm.to_dict()) and _tiles_match_layout(), "Singapore resume restores wall, flowers and hands")
	var bot := AIPlayer.new(AIPlayer.Level.NORMAL, 5)
	var results := 0
	var balanced := true
	for i in 1600:
		if not await until(settled) or gm.state == GameManager.State.MATCH_END:
			break
		if gm.state == GameManager.State.RESULT:
			results += 1
			var outcome := gm.tm.last_result
			if outcome["winner"] >= 0:
				balanced = balanced and outcome["score"]["points"] in range(1, 6)
			balanced = balanced and gm.tm.scores.reduce(func(a: int, b: int) -> int: return a + b) == 0
			gm._next_hand()
		else:
			gm._submit_human(bot.decide(gm.tm.view_for(0)))
		await frames(1)
	check(gm.state == GameManager.State.MATCH_END and results >= 4 and balanced, "complete Singapore match stays balanced")
	check(SaveManager.stats["singapore"]["hands"] == results and SaveManager.stats["hands"] == 4, "statistics kept separate")
	check(not SaveManager.has_match("singapore") and old == var_to_str(SaveManager.load_match()), "finishing Singapore preserves classic save")
	SaveManager.clear_match()


func _corrupt_save() -> void:
	SaveManager.save_match({"tm": {}, "level": 1})
	var f := FileAccess.open(SaveManager.match_path, FileAccess.READ_WRITE)
	if f == null:
		check(false, "could not create the corrupt-save fixture")
		return
	f.seek(14)
	f.store_8(255)
	f.close()
	check(not SaveManager.has_match(), "damaged save is ignored, not loaded")


const DUO := [
	["Duo cover left", 678, 466, [84, 0, 0, 34]],
	["Duo cover right", 678, 466, [0, 0, 84, 34]],
	["Duo inner", 951, 669, [0, 0, 84, 34]],
	["Duo inner tall", 669, 951, [0, 82, 0, 34]],
	["Duo inner top bar", 951, 669, [0, 82, 0, 34]],
]


func _device(dev: Array) -> void:
	SettingsManager._pts_override = Vector2(dev[1], dev[2])
	SettingsManager._safe_override = PackedFloat32Array(dev[3])
	get_tree().root.size = Vector2i(dev[1], dev[2]) * (3 if dev[0].begins_with("Duo") else 1)
	SettingsManager._fit()
	await frames(6)


func _safe_rect(dev: Array) -> Rect2:
	var k := gm.ui.hud.size / Vector2(dev[1], dev[2])
	var s: Array = dev[3]
	return Rect2(Vector2(s[0], s[1]) * k, Vector2(dev[1] - s[0] - s[2], dev[2] - s[1] - s[3]) * k).grow(0.5)


func _duo_transition() -> void:
	await _device(DUO[0])
	gm.start_match(1, 16, 4242)
	await frames(2)
	await _device(DUO[2])
	check(await until(settled), "Duo opens while dealing")
	while gm.tm.phase == TurnManager.Phase.CLAIMS:
		gm._submit_human({"type": "pass"})
		await until(settled)
	await frames(20)
	check(_tiles_match_layout(), "Duo deal ends in the new layout")
	var before := var_to_str(gm.tm.to_dict())
	var id: int = gm.table.hand_slots.keys()[9]
	await tap(gm.table.hand_slots[id].get_center())
	for index in [0, 1, 2, 3, 4, 0]:
		var dev: Array = DUO[index]
		await _device(dev)
		check(gm.table.selected == id and var_to_str(gm.tm.to_dict()) == before, "%s: selection and match preserved" % dev[0])
		check(_tiles_match_layout(), "%s: tile transforms after resize" % dev[0])
		check(gm.table.split_hand == (index < 2), "%s: hand row count" % dev[0])
		var k := Vector2(dev[1], dev[2]) / gm.ui.hud.size
		var safe := _safe_rect(dev)
		var slots := gm.table.hand_slots
		var valid := slots.size() == 14
		for tile: int in slots:
			var rect: Rect2 = slots[tile]
			var touch := rect.size * k
			valid = valid and touch.x >= 44 and touch.y >= 44 and safe.encloses(rect.grow(-0.01)) and gm.table.own_tile_at(rect.get_center()) == tile
		check(valid, "%s: 14 distinct touch targets of at least 44 pt" % dev[0])
		check(safe.encloses(gm.ui.hud._actions.get_rect()), "%s: discard inside safe area" % dev[0])
		var other: int = slots.keys()[1]
		await tap(slots[other].get_center())
		check(gm.table.selected == other, "%s: select a different tile" % dev[0])
		await tap(slots[id].get_center())
		check(gm.table.selected == id, "%s: reselect after resize" % dev[0])
	gm.ui.open_sheet("pause")
	gm.ui.open_sheet("rules")
	for index in [2, 1, 0]:
		var dev: Array = DUO[index]
		await _device(dev)
		var close := gm.ui._sheet._head.get_child(1) as Control
		check(get_tree().paused and _safe_rect(dev).encloses(close.get_global_rect()), "%s: rules remain closable while paused" % dev[0])
	await tap(center(gm.ui._sheet._head.get_child(1)))
	await tap(center(gm.ui._sheet._head.get_child(1)))
	check(not get_tree().paused and var_to_str(gm.tm.to_dict()) == before, "Duo resumes the same hand")
	await tap(center(gm.ui.hud._actions.get_node("DiscardButton")))
	check(not gm.tm.hands[0].has(id), "Duo discard confirms the selected tile")
	await until(settled)
	gm.leave()


## Plaques, buttons and the action bar must stay on screen and apart on every device.
func _layouts() -> void:
	var devices := [["iPhone SE", 667, 375, [0, 0, 0, 0]], ["iPhone 13 mini", 812, 375, [50, 0, 50, 21]], ["iPhone 14 Pro Max", 932, 430, [59, 0, 59, 21]], ["iPhone 16 Pro", 874, 402, [62, 0, 62, 21]], ["iPad 11", 746, 520, [0, 15, 0, 12]]]
	for dev: Array in devices + DUO:
		await _device(dev)
		gm.start_match(1, 4, 5)
		gm.anim.skipping = true
		await until(settled)
		gm.ui.hud.relayout()
		await frames(4)
		var hud := gm.ui.hud
		hud.plaques[2].update(-1040, 2)
		await frames(42)
		hud.show_actions([{"type": "hu"}, {"type": "chi", "tiles": [0, 4]}, {"type": "chi", "tiles": [4, 12]}, {"type": "chi", "tiles": [12, 16]}, {"type": "pass"}], 8)
		await frames(3)
		hud._place_actions()
		var safe := _safe_rect(dev)
		var rects := {"menu": hud._menu.get_rect(), "round": hud._round_box.get_rect(), "actions": hud._actions.get_rect()}
		for s in 4:
			rects["plaque %d" % s] = hud.plaques[s].get_rect()
		var keys: Array = rects.keys()
		for i in keys.size():
			check(safe.encloses(rects[keys[i]]), "%s: %s inside safe area %s %s" % [dev[0], keys[i], rects[keys[i]], safe])
			for j in range(i + 1, keys.size()):
				check(not (rects[keys[i]] as Rect2).intersects(rects[keys[j]]), "%s: %s clear of %s" % [dev[0], keys[i], keys[j]])
		hud.show_actions([{"type": "hu"}, {"type": "kong"}, {"type": "pong"}, {"type": "chi", "tiles": [0, 4]}, {"type": "chi", "tiles": [4, 12]}, {"type": "chi", "tiles": [12, 16]}, {"type": "pass"}], 8)
		await frames(3)
		hud._place_actions()
		check(safe.encloses(hud._actions.get_rect()), "%s: all seven claim choices fit" % dev[0])
		check(not hud._actions.get_rect().intersects(hud.plaques[0].get_rect()), "%s: claims clear of own score" % dev[0])
		check(hud._actions.get_child(3).accessibility_name != hud._actions.get_child(4).accessibility_name, "%s: Chi options have distinct names" % dev[0])
		check(hud.table.hand_area.end.y <= safe.end.y, "%s: hand above the home indicator" % dev[0])


func _memory() -> void:
	gm.leave()
	await frames(10)
	var base := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 6:
		gm.start_match(1, 4, 10 + i)
		gm.anim.skipping = true
		await until(settled)
		gm.leave()
		await frames(10)
	var grown := Performance.get_monitor(Performance.OBJECT_COUNT) - base
	check(grown < 120, "objects do not accumulate across matches (+%d)" % grown)
	print("     static memory %.1f MB, objects %d, nodes %d" % [OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
