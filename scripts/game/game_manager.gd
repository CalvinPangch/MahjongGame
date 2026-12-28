class_name GameManager
extends Node
## Conducts a match: feeds player and AI choices to TurnManager, and plays the
## resulting events in order through AnimationManager and the UI.

enum State { MENU, BUSY, HUMAN, RESULT, MATCH_END }

@onready var table: TableView = $Table
@onready var anim: AnimationManager = $AnimationManager
@onready var ui: UIManager = $UIManager

var tm: TurnManager
var state: State = State.MENU
var level := 1
var _queue: Array = [] ## [event, snapshot]
var _ais: Array[AIPlayer] = []
var _menu_paused := false
var _backgrounded := false
var _save_failed := false
var _pending_refit := false
var _run := 0 ## bumped whenever a match is abandoned, so old coroutines stop
var _choice: Array = []
var _others: Array = []
var autoplay := false ## tests: let the AI also play seat 0


func _ready() -> void:
	ui.build(table)
	anim.table = table
	anim.beat.connect(ui.hud.call_out)
	ui.new_match.connect(func(lv: int, hands: int, mode: String) -> void: start_match(lv, hands, 0, mode))
	ui.resume_match.connect(resume)
	ui.leave_match.connect(leave)
	ui.pause_changed.connect(_on_pause_changed)
	ui._save_warning.pressed.connect(save)
	ui.next_hand.connect(_next_hand)
	ui.play_again.connect(func() -> void: start_match(level, tm.match_hands, 0, tm.rules.id()))
	ui.hud.action_chosen.connect(_submit_human)
	ui.hud.tile_tapped.connect(_tap_tile)
	ui.hud.discard_pressed.connect(func() -> void:
		if table.selected >= 0:
			_submit_human({"type": "discard", "tile": table.selected}))
	ui.hud.skip_button().pressed.connect(func() -> void: anim.skipping = true)
	SettingsManager.layout_changed.connect(_refit, CONNECT_DEFERRED)
	ui.show_menu()


func _refit() -> void:
	if not tm or state not in [State.BUSY, State.HUMAN, State.RESULT]:
		return
	ui.hud.relayout()
	# Let a deal finish before replacing its transforms and touch targets.
	_pending_refit = state == State.BUSY
	if not _pending_refit:
		if state == State.RESULT:
			anim.place_result(tm.to_dict())
			ui.refit_result()
		else:
			anim.place_all(tm.to_dict())


func _on_pause_changed(active: bool) -> void:
	_menu_paused = active
	_apply_pause()
	if not active:
		ui.set_save_warning(_save_failed)


func _apply_pause() -> void:
	var stopped := _menu_paused or _backgrounded
	get_tree().paused = stopped
	# Music plays on under the pause menu, so its volume slider can be heard.
	AudioManager.set_paused(_backgrounded)


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if what == NOTIFICATION_APPLICATION_PAUSED:
				_backgrounded = true
				_apply_pause()
			save()
		NOTIFICATION_APPLICATION_RESUMED:
			_backgrounded = false
			_apply_pause()


func save() -> bool:
	if not tm or state not in [State.BUSY, State.HUMAN, State.RESULT] or tm.phase == TurnManager.Phase.MATCH_OVER:
		return true
	_save_failed = not SaveManager.save_match({"tm": tm.to_dict(), "level": level})
	ui.set_save_warning(_save_failed and not _menu_paused)
	return not _save_failed


func start_match(p_level: int, hands: int, p_seed: int = 0, mode: String = "zung_jung") -> void:
	level = p_level
	_begin()
	var sd := p_seed if p_seed != 0 else int(Time.get_unix_time_from_system() * 1000.0) ^ randi()
	var r := RandomNumberGenerator.new()
	r.seed = sd
	tm.rules = RuleSet.create(mode)
	ui.mode = tm.rules.id()
	tm.start_match(sd, hands, r.randi_range(0, 3))
	_pump()


func resume(mode: String = "zung_jung") -> void:
	var d := SaveManager.load_match(mode)
	if d.is_empty():
		ui.show_menu()
		return
	level = d["level"]
	_begin()
	tm.from_dict(d["tm"])
	ui.mode = tm.rules.id()
	var snap := tm.to_dict()
	if tm.phase == TurnManager.Phase.HAND_OVER:
		anim.place_result(snap)
	else:
		anim.place_all(snap)
	ui.hud.update(snap)
	_advance()


func leave() -> void:
	if not save():
		ui.report_leave_failure()
		return
	_run += 1
	# Discard bound tweens, delayed cues and any suspended deal in one go.
	# The same table is reused for the next match.
	var old := anim
	old.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(old)
	old.queue_free()
	anim = AnimationManager.new()
	anim.name = "AnimationManager"
	anim.table = table
	add_child(anim)
	anim.beat.connect(ui.hud.call_out)
	ui.hud.skip_button().hide()
	state = State.MENU
	_queue.clear()
	ui.show_menu()


func _begin() -> void:
	_pending_refit = false
	_run += 1
	_save_failed = false
	ui.set_save_warning(false)
	_queue.clear()
	anim.skipping = false
	table.selected = -1
	tm = TurnManager.new()
	tm.event.connect(func(ev: Dictionary) -> void: _queue.append([ev, tm.to_dict()]))
	_ais.clear()
	for s in 4:
		_ais.append(AIPlayer.new(level as AIPlayer.Level, randi()))
	ui.hud.clear_actions()
	ui.hud.show_hint("")
	ui.show_game()
	anim.highlight_discard({"log": []})
	state = State.BUSY


## Plays queued events one after another, then works out whose move it is.
func _pump() -> void:
	var run := _run
	state = State.BUSY
	ui.hud.clear_actions()
	ui.hud.show_hint("")
	while not _queue.is_empty():
		var item: Array = _queue.pop_front()
		var ev: Dictionary = item[0]
		var snap: Dictionary = item[1]
		var opening: bool = ev["type"] == "hand_started" or ev.get("opening", false) or ev["type"] == "refill"
		if ev["type"] != "hand_over":
			ui.hud.update(snap)
		ui.hud.skip_button().visible = opening and not SettingsManager.reduced_motion
		await anim.play(ev, snap)
		if run != _run:
			return
		if ev["type"] == "hand_over" and ev["result"]["winner"] >= 0 and not anim.reduced():
			ui.hud.show_payments(snap)
			await anim.wait(Hud.PAYMENT_TIME)
			if run != _run:
				return
		if opening and (_queue.is_empty() or _queue[0][0]["type"] not in ["bonus", "refill"]):
			anim.skipping = false
			ui.hud.skip_button().visible = false
	_advance()


func _advance() -> void:
	var run := _run
	save()
	if tm.phase == TurnManager.Phase.HAND_OVER:
		_show_result()
		return
	# Opponents answer first, so the player is only asked when the choice is real.
	for k in range(4):
		var s := (tm.current + k) % 4
		if s == 0 and not autoplay:
			continue
		if tm.legal_actions(s).is_empty():
			continue
		var claiming := tm.phase == TurnManager.Phase.CLAIMS
		var action: Dictionary = await _think(s, 0.0 if claiming else randf_range(0.35, 0.75))
		# A worker may finish during pause, including a zero-delay claim.
		while run == _run and get_tree().paused:
			await get_tree().process_frame
		if run != _run:
			return
		tm.submit(s, action)
		if not _queue.is_empty():
			_pump()
			return
	if not tm.legal_actions(0).is_empty():
		_ask_human()
	else:
		push_error("No player can act in phase %d" % tm.phase)


## Decisions run on a worker thread from a redacted view, never the live game.
func _think(seat: int, pause: float) -> Dictionary:
	var run := _run
	var view := tm.view_for(seat)
	var box := {}
	var ai := _ais[seat]
	var task := WorkerThreadPool.add_task(func() -> void: box["a"] = ai.decide(view))
	var started := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if run != _run:
		return {}
	await anim.wait(pause - (Time.get_ticks_msec() - started) / 1000.0)
	return box["a"]


func _ask_human() -> void:
	state = State.HUMAN
	if _pending_refit:
		_refit()
	_choice = tm.legal_actions(0)
	_others = _choice.filter(func(a: Dictionary) -> bool: return a["type"] != "discard")
	ui.hud.show_actions(_others, tm.claim_tile)
	if tm.phase == TurnManager.Phase.CLAIMS:
		AudioManager.play("your_turn")
		SettingsManager.haptic(14)
	elif level == 0 and SettingsManager.hints:
		_show_hint()


func _show_hint() -> void:
	var run := _run
	var view := tm.view_for(0)
	var box := {}
	var task := WorkerThreadPool.add_task(func() -> void: box["h"] = AIPlayer.hint(view))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	while run == _run and get_tree().paused:
		await get_tree().process_frame
	if run != _run or state != State.HUMAN or tm.phase != TurnManager.Phase.DISCARD:
		return
	var h: Dictionary = box["h"]
	table.tiles[h["tile"]].set_instance_shader_parameter("glow", 0.32)
	var name := TileManager.name_of(h["tile"] >> 2)
	if h["shanten"] <= 0 and not h["useful"].is_empty():
		ui.hud.show_hint("Discard %s and wait for" % name, h["useful"])
	elif h["shanten"] == 1:
		ui.hud.show_hint("Discard %s. One away from ready, looking for" % name, h["useful"])
	else:
		ui.hud.show_hint("Suggested discard: %s" % name)


func _tap_tile(id: int) -> void:
	if state != State.HUMAN or get_tree().paused or tm.phase != TurnManager.Phase.DISCARD or ui.sheet_open():
		return
	table.selected = -1 if table.selected == id else id
	AudioManager.play("select")
	SettingsManager.haptic(6)
	anim.settle(tm.to_dict(), 0.13)
	ui.hud.show_discard(table.selected, _others)


func _submit_human(action: Dictionary) -> void:
	if state != State.HUMAN or get_tree().paused or ui.sheet_open():
		return
	state = State.BUSY
	ui.hud.clear_actions()
	ui.hud.show_hint("")
	for t in table.tiles:
		t.set_instance_shader_parameter("glow", 0.0)
	table.selected = -1
	if not tm.submit(0, action):
		push_error("Rejected action %s" % action)
		_ask_human()
		return
	if _queue.is_empty():
		_advance()
	else:
		_pump()


func _show_result() -> void:
	state = State.RESULT
	if _pending_refit:
		_refit()
	var r := tm.last_result
	var snap := tm.to_dict()
	ui.hud.update(snap)
	if not r.has("recorded"):
		tm.last_result["recorded"] = true
		SaveManager.record_hand(r, tm.rules.id())
		save()
	if r["winner"] > 0 and r.get("responsible", -1) == 0:
		AudioManager.play("lose")
	var repeat: bool = tm.rules.dealer_repeats_on_win() and r["winner"] == tm.dealer
	ui.show_result(r, snap, not repeat and tm.hand_index + 1 >= tm.match_hands)


func _next_hand() -> void:
	if tm.next_hand():
		_pump()
		return
	state = State.MATCH_END
	_queue.clear()
	SaveManager.clear_match(tm.rules.id())
	var place := SaveManager.record_match(tm.scores, level, tm.match_hands, tm.rules.id())
	AudioManager.play("win" if place == 1 else "lose")
	ui.show_match_end(tm.scores, place)
