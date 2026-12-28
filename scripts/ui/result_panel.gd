class_name ResultPanel
extends Control
## Hand result with the full scoring breakdown.

signal next_pressed
signal menu_pressed

var _table_bar: HBoxContainer


func setup(r: Dictionary, snap: Dictionary, is_last: bool) -> void:
	UiKit.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.015, 0.45)
	add_child(UiKit.full(dim))
	var m := UiKit.safe_margin(12)
	add_child(m)
	var center := CenterContainer.new()
	m.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var col := UiKit.vbox(6)
	card.add_child(col)
	var sg: bool = snap.get("rules") == "singapore"
	var won: bool = r["winner"] >= 0
	var head := UiKit.hbox(12)
	col.add_child(head)
	var who := UiKit.vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	if won:
		var w: int = r["winner"]
		who.add_child(UiKit.title("You win" if w == 0 else Hud.NAMES[w] + " wins", 28, UiKit.GOLD if w == 0 else UiKit.IVORY))
		var how := "Self-draw"
		if not r["self_draw"]:
			how = "On %s discard" % ("your" if r["from"] == 0 else Hud.NAMES[r["from"]] + "’s")
			if r["score"]["patterns"].any(func(p: Dictionary) -> bool: return p["id"] in ["robbing_kong", "sg_rob"]):
				how = "Robbed %s kong" % ("your" if r["from"] == 0 else Hud.NAMES[r["from"]] + "’s")
		who.add_child(UiKit.label(how, 13, UiKit.MUTED))
		var pts := UiKit.vbox(0)
		head.add_child(pts)
		var n := UiKit.label(str(r["score"]["points"]), 34, UiKit.GOLD, 650)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.add_child(n)
		if not SettingsManager.reduced_motion:
			n.custom_minimum_size.x = n.get_combined_minimum_size().x
			create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_method(func(v: float) -> void: n.text = str(roundi(v)), 0.0, float(r["score"]["points"]), 0.45)
		var unit := "limit hand" if r["score"]["limit"] else "hand value"
		if sg:
			unit = "tai (limit)" if r["score"]["limit"] else "tai"
		var u := UiKit.label(unit, 12, UiKit.MUTED)
		u.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.add_child(u)
		col.add_child(_tiles(w, r["tile"], snap))
	else:
		who.add_child(UiKit.title("No winner this hand", 28))
		who.add_child(UiKit.label("The wall ran out, so no points change hands.", 13, UiKit.MUTED))
	var body := UiKit.hbox(26)
	col.add_child(body)
	if won:
		var list := UiKit.vbox(3)
		list.custom_minimum_size.x = 330
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rows: Array = r["score"]["patterns"]
		for p: Dictionary in rows:
			var line := UiKit.hbox(8)
			line.tooltip_text = p["desc"]
			line.add_child(UiKit.label(p["name"], 14))
			if p["count"] > 1:
				line.add_child(UiKit.label("×%d" % p["count"], 14))
			line.add_child(UiKit.label(p["chinese"], 13, UiKit.MUTED, 500, true))
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(gap)
			line.add_child(UiKit.label(str(p["points"]), 14, UiKit.GOLD, 650))
			list.add_child(line)
		if rows.size() > 5:
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(340, 118)
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.add_child(list)
			body.add_child(sc)
		else:
			body.add_child(list)
	var pay := UiKit.vbox(3)
	pay.custom_minimum_size.x = 210
	body.add_child(pay)
	var headings := UiKit.hbox(8)
	pay.add_child(headings)
	var player := UiKit.label("Player", 12, UiKit.MUTED)
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headings.add_child(player)
	for caption: String in ["Change", "Total"]:
		var heading := UiKit.label(caption, 12, UiKit.MUTED)
		heading.custom_minimum_size.x = 52 if caption == "Change" else 56
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		headings.add_child(heading)
	for s in 4:
		var line := UiKit.hbox(8)
		var nm := UiKit.label(Hud.NAMES[s], 14, UiKit.IVORY if s == r["winner"] else UiKit.MUTED)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(nm)
		var d: int = r["delta"][s]
		var dl := UiKit.label(UiKit.signed(d) if d != 0 else "0", 14, UiKit.GOLD if d > 0 else (UiKit.DEFICIT if d < 0 else UiKit.MUTED), 650)
		dl.custom_minimum_size.x = 52
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(dl)
		var tot := UiKit.label(str(r["scores"][s]).replace("-", "−"), 14, UiKit.IVORY)
		tot.custom_minimum_size.x = 56
		tot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(tot)
		pay.add_child(line)
	if won and sg:
		var payment := "Self-draw · Everyone pays double." if r["self_draw"] else "The discarder pays double. Others pay the base."
		col.add_child(UiKit.label(payment, 12, UiKit.MUTED))
	elif won and not r["self_draw"]:
		var note := ""
		if r["score"]["points"] <= 25:
			note = "25 points or less: everyone pays equally."
		elif r["responsible"] < 0:
			note = "Same-turn immunity: nobody is singled out."
		elif r["responsible"] != r["from"]:
			note = "%s released this tile first this turn and pays the balance." % Hud.NAMES[r["responsible"]]
		else:
			note = "%s the balance above the shared 25." % ("You pay" if r["responsible"] == 0 else Hud.NAMES[r["responsible"]] + " pays")
		col.add_child(UiKit.label(note, 12, UiKit.MUTED))
	var foot := UiKit.hbox(10)
	var menu := GlyphButton.make("menu", "Game menu")
	menu.name = "MenuButton"
	menu.pressed.connect(menu_pressed.emit)
	foot.add_child(menu)
	var look := UiKit.button("View table", "quiet", Vector2(116, 46))
	look.name = "ViewTable"
	foot.add_child(look)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(push)
	col.add_child(foot)
	var next := UiKit.button("Final standings" if is_last else "Next hand", "primary", Vector2(150, 46))
	next.name = "NextButton"
	next.pressed.connect(next_pressed.emit)
	foot.add_child(next)
	# Looking at the table: the card steps aside and the game menu works as usual.
	_table_bar = UiKit.hbox(10)
	_table_bar.visible = false
	add_child(_table_bar)
	var back := UiKit.button("Show result", "primary", Vector2(130, 50))
	back.name = "ShowResult"
	_table_bar.add_child(back)
	var show := func(on_table: bool) -> void:
		dim.visible = not on_table
		m.visible = not on_table
		_table_bar.visible = on_table
	look.pressed.connect(show.bind(true))
	back.pressed.connect(show.bind(false))
	if SettingsManager.reduced_motion:
		return
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.25)


func _tiles(w: int, win_tile: int, snap: Dictionary) -> Control:
	var row := UiKit.hbox(3)
	var hand: Array = snap["hands"][w].duplicate()
	hand.erase(win_tile)
	hand.sort()
	for id: int in hand:
		row.add_child(TileIcon.make(id >> 2, 27))
	for md: Dictionary in snap["melds"][w]:
		var gap := Control.new()
		gap.custom_minimum_size.x = 5
		row.add_child(gap)
		for id: int in md["tiles"]:
			row.add_child(TileIcon.make(id >> 2, 27))
	var g2 := Control.new()
	g2.custom_minimum_size.x = 8
	row.add_child(g2)
	row.add_child(TileIcon.make(win_tile >> 2, 27, true))
	if not SettingsManager.reduced_motion:
		var reveal := create_tween().set_parallel()
		for tile in row.get_children():
			if tile is TileIcon:
				tile.modulate.a = 0.0
				reveal.tween_property(tile, "modulate:a", 1.0, 0.12).set_delay(tile.get_index() * 0.016)
	return row


## Sits where the action bar goes, above the player's own tiles.
func place_table_bar(hand_area: Rect2) -> void:
	_table_bar.reset_size()
	_table_bar.position = hand_area.position + Vector2(hand_area.size.x - _table_bar.size.x, -_table_bar.size.y - 12.0)
