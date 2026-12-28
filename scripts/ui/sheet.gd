class_name Sheet
extends Control
## Modal sheet used for settings, statistics, rules and the pause menu.

signal closed
signal chosen(what: String)

var _body: VBoxContainer
var _head: HBoxContainer


static func make(title: String, width: float = 560.0, scroll: bool = true) -> Sheet:
	var s := Sheet.new()
	s._frame(title, width, scroll)
	return s


func _frame(title: String, width: float, scroll: bool) -> void:
	UiKit.full(self)
	var dim := ColorRect.new()
	dim.color = Color(0, 0.02, 0.015, 0.62)
	add_child(UiKit.full(dim))
	var m := UiKit.safe_margin(12)
	add_child(m)
	var center := CenterContainer.new()
	m.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var col := UiKit.vbox(8)
	col.custom_minimum_size.x = width
	card.add_child(col)
	_head = UiKit.hbox(8)
	col.add_child(_head)
	var t := UiKit.title(title, 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(t)
	var x := GlyphButton.make("close", "Close")
	x.pressed.connect(close)
	_head.add_child(x)
	_body = UiKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scroll:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.y = 268
		col.add_child(sc)
		sc.add_child(_body)
	else:
		col.add_child(_body)
	modulate.a = 0.0
	ready.connect(func() -> void: create_tween().tween_property(self, "modulate:a", 1.0, 0.18))


func close() -> void:
	closed.emit()
	queue_free()


func _row(label: String, control: Control, note: String = "") -> void:
	var r := UiKit.hbox(12)
	r.custom_minimum_size.y = 46
	var l := UiKit.vbox(0)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(UiKit.label(label, 15))
	if note != "":
		l.add_child(UiKit.label(note, 12, UiKit.MUTED))
	r.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(control)
	_body.add_child(r)


static func settings() -> Sheet:
	var s := make("Settings", 480)
	var languages := UiKit.hbox(5)
	var group := ButtonGroup.new()
	for i in SettingsManager.GameText.LOCALES.size():
		var locale: String = SettingsManager.GameText.LOCALES[i]
		var b := UiKit.button(SettingsManager.GameText.LANGUAGES[i], "quiet", Vector2(100, 44))
		b.name = "Language_" + locale
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = SettingsManager.language == locale
		b.add_theme_stylebox_override("pressed", UiKit.box(UiKit.JADE, 5, UiKit.GOLD))
		b.add_theme_stylebox_override("hover_pressed", UiKit.box(UiKit.JADE.lightened(0.08), 5, UiKit.GOLD))
		b.pressed.connect(SettingsManager.set_language.bind(locale))
		languages.add_child(b)
	s._row("Language", languages)
	for o: Array in [["sfx", "Sound effects"], ["music", "Music"]]:
		var sl := HSlider.new()
		sl.custom_minimum_size = Vector2(200, 44)
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = SettingsManager.get(o[0])
		sl.accessibility_name = o[1]
		sl.value_changed.connect(func(v: float) -> void:
			SettingsManager.set(o[0], v)
			SettingsManager.store())
		if o[0] == "sfx":
			sl.drag_ended.connect(func(_c: bool) -> void: AudioManager.play("discard_0"))
		s._row(o[1], sl)
	for o: Array in [["haptics", "Haptics", ""], ["fast", "Faster play", "Shortens animations and thinking time"], ["reduced_motion", "Reduce motion", "Removes the shuffle, arcs and pulsing"], ["hints", "Discard suggestions", "Shown on Easy"]]:
		var b := UiKit.button("", "quiet", Vector2(76, 44))
		var show := func() -> void:
			var on: bool = SettingsManager.get(o[0])
			b.text = "On" if on else "Off"
			b.add_theme_stylebox_override("normal", UiKit.box(UiKit.JADE if on else Color(UiKit.LACQUER, 0.92), 5, UiKit.GOLD if on else Color(UiKit.GOLD, 0.25)))
		show.call()
		b.pressed.connect(func() -> void:
			SettingsManager.set(o[0], not SettingsManager.get(o[0]))
			SettingsManager.store()
			show.call())
		s._row(o[1], b, o[2])
	return s


static func pause() -> Sheet:
	var s := make("Paused", 300, false)
	for o: Array in [["Resume", "close", "primary"], ["Rules", "rules", "jade"], ["Settings", "settings", "jade"], ["Save and leave", "leave", "quiet"]]:
		var b := UiKit.button(o[0], o[2], Vector2(0, 48))
		if o[1] == "leave":
			b.name = "SaveAndLeave"
		b.pressed.connect(func() -> void:
			if o[1] == "close":
				s.close()
			else:
				s.chosen.emit(o[1]))
		s._body.add_child(b)
	return s


static func statistics() -> Sheet:
	var s := make("Statistics", 600)
	var records := SaveManager.stats
	if records.has("singapore"):
		s._body.add_child(UiKit.title("Singapore Mahjong", 20, UiKit.GOLD))
		_add_records(s, records["singapore"], true)
	if records["hands"] > 0 or records["matches"] > 0:
		s._body.add_child(UiKit.title("Zung Jung Mahjong", 20, UiKit.GOLD))
		_add_records(s, records, false)
	elif not records.has("singapore"):
		s._body.add_child(UiKit.label("Finish a hand and your record starts here.", 15, UiKit.MUTED))
	return s


static func _add_records(s: Sheet, st: Dictionary, sg: bool) -> void:
	var hands: int = st["hands"]
	var pct := func(n: int, d: int) -> String: return "%d%%" % roundi(100.0 * n / maxi(d, 1))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	s._body.add_child(grid)
	for o: Array in [
		["Hands played", str(hands)], ["Hands won", pct.call(st["wins"], hands)],
		["Average win", str(roundi(float(st["points"]) / maxi(st["wins"], 1)))], ["Wins by self-draw", pct.call(st["self_draws"], st["wins"])],
		["Matches", str(st["matches"])], ["First places", str(st["first"])],
		["Paid for a win", pct.call(st["responsible"], hands)], ["Best hand", str(st["best"])],
	]:
		var c := UiKit.vbox(0)
		c.custom_minimum_size = Vector2(132, 50)
		c.add_child(UiKit.label(o[1], 22, UiKit.IVORY, 650))
		c.add_child(UiKit.label(o[0], 12, UiKit.MUTED))
		grid.add_child(c)
	if st["best"] > 0:
		s._body.add_child(UiKit.label(String(TranslationServer.translate("Best hand · %s, %d tai" if sg else "Best hand: %s, %d points")) % [TranslationServer.translate(st["best_name"]), st["best"]], 13, UiKit.GOLD))
	var h: Array = st["history"]
	if not h.is_empty():
		s._body.add_child(UiKit.title("Match history", 20))
		for e: Dictionary in h:
			var row := UiKit.hbox(14)
			for t: Array in [[e["date"], 96, UiKit.MUTED], [MenuScreen.LEVELS[e["level"]][0], 64, UiKit.IVORY], [String(TranslationServer.translate("%d hands")) % e["hands"], 70, UiKit.MUTED], [["1st", "2nd", "3rd", "4th"][e["place"] - 1], 40, UiKit.GOLD if e["place"] == 1 else UiKit.IVORY], [UiKit.signed(e["scores"][0]), 60, UiKit.IVORY]]:
				var l := UiKit.label(t[0], 14, t[2])
				l.custom_minimum_size.x = t[1]
				row.add_child(l)
			s._body.add_child(row)


static func rules(mode: String = "both") -> Sheet:
	var s := make("How to play", 600)
	var text := func(t: String) -> void:
		var l := UiKit.label(t, 14, UiKit.IVORY)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 570
		s._body.add_child(l)
	text.call("Complete four sets and a pair. A set is a run of three in one suit, a triplet, or a kong of four. Seven Pairs and Thirteen Orphans also win.")
	text.call("Claim a discard with Chi (run, only from the player on your left), Pong (triplet), Kong or Hu. Hu outranks Pong and Kong, which outrank Chi. If two players can win, the one nearest after the discarder takes it.")
	if mode != "zung_jung":
		s._body.add_child(UiKit.title("Singapore Mahjong", 20, UiKit.GOLD))
		text.call("148 tiles. Expose flowers, seasons and animals beside your seat and draw from the back until you get a playable tile. The last 15 tiles stay in the wall.")
		text.call("East 1 · Plum / Spring     South 2 · Orchid / Summer     West 3 · Chrysanthemum / Autumn     North 4 · Bamboo / Winter")
		text.call("Your matching flower and season earn 1 tai each. Cat, mouse, rooster and centipede earn 1 each. Collect all four in any group for 1 extra tai. Bonuses count only when you win.")
		text.call("House rules · 1 tai to win, capped at 5. Base payment starts at 1 and doubles per extra tai. The discarder pays double, others pay the base. On self-draw everyone pays double. A winning dealer stays on.")
		text.call("All runs with a non-scoring pair require a multiple wait or self-draw. With no bonuses this earns 4 tai, otherwise 1. Seat and round winds can both score. A win on a replacement earns 1 tai.")
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 12)
		s._body.add_child(grid)
		for p: Array in SingaporeRules.PATTERNS.values():
			var name := UiKit.label(p[0], 13)
			name.custom_minimum_size.x = 222
			grid.add_child(name)
			var value := UiKit.label(str(p[3]), 14, UiKit.GOLD)
			value.custom_minimum_size.x = 32
			grid.add_child(value)
		if mode == "singapore":
			return s
	s._body.add_child(UiKit.title("Zung Jung Mahjong", 20, UiKit.GOLD))
	text.call("Points from different patterns add up, to a limit of 320. A single pattern worth 320 or more scores alone. Any complete hand may win: with no pattern it is worth 1.")
	text.call("On a self-draw everyone pays the hand’s value. On a discard, each player pays the value up to 25, and the player responsible pays the rest. A tile someone already released since the winner’s last discard is safe to follow.")
	s._body.add_child(UiKit.title("Scoring patterns", 20))
	for id: String in ScoringEngine.PATTERNS:
		var p: Array = ScoringEngine.PATTERNS[id]
		var row := UiKit.hbox(10)
		var a := UiKit.label(p[1], 14)
		a.custom_minimum_size.x = 218 if SettingsManager.language == "en" else 130
		row.add_child(a)
		var z := UiKit.label(p[2], 14, UiKit.GOLD)
		z.custom_minimum_size.x = 76
		z.visible = SettingsManager.language == "en"
		row.add_child(z)
		var d := UiKit.label(p[3], 12, UiKit.MUTED)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(d)
		var n := UiKit.label(str(p[0]), 14, UiKit.IVORY, 650)
		n.custom_minimum_size.x = 40
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(n)
		s._body.add_child(row)
	return s
