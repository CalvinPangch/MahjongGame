class_name MatchEndScreen
extends Control
## Final standings over the victory or defeat artwork.

signal play_again
signal to_menu


func setup(scores: Array, place: int) -> void:
	UiKit.full(self)
	add_child(UiKit.parlour())
	var c := ColorRect.new()
	c.color = Color(0.08, 0.02, 0.01, 0.61 if place == 1 else 0.76)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full(c))
	var m := UiKit.safe_margin(16)
	add_child(m)
	var center := CenterContainer.new()
	m.add_child(center)
	var col := UiKit.vbox(10)
	col.custom_minimum_size.x = 380
	center.add_child(col)
	var place_name := UiKit.label("K O W L O O N    •    1 9 7 6", 12, UiKit.GOLD)
	place_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(place_name)
	var t := UiKit.title(["You take the table", "Second place", "Third place", "Fourth place"][place - 1], 38, UiKit.GOLD if place == 1 else UiKit.IVORY)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var card := PanelContainer.new()
	col.add_child(card)
	var list := UiKit.vbox(6)
	card.add_child(list)
	var order: Array = [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b] or (scores[a] == scores[b] and a < b))
	for i in 4:
		var s: int = order[i]
		var row := UiKit.hbox(12)
		row.add_child(UiKit.label(str(i + 1), 16, UiKit.MUTED))
		var n := UiKit.label(Hud.NAMES[s], 17, UiKit.IVORY if s == 0 else UiKit.MUTED, 650 if s == 0 else 500)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(UiKit.label(UiKit.signed(scores[s]), 17, UiKit.GOLD if scores[s] > 0 else UiKit.DEFICIT, 650))
		list.add_child(row)
	var foot := UiKit.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	var menu := UiKit.button("Main menu", "quiet", Vector2(140, 50))
	menu.pressed.connect(to_menu.emit)
	foot.add_child(menu)
	var again := UiKit.button("Play again", "primary", Vector2(160, 50))
	again.pressed.connect(play_again.emit)
	foot.add_child(again)
