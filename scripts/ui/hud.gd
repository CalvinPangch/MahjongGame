class_name Hud
extends Control
## In-game overlay: plaques, action bar, hand input and call-outs.

signal action_chosen(action: Dictionary)
signal tile_tapped(tile: int)
signal discard_pressed
signal menu_pressed

const NAMES := preload("res://scripts/game/game_text.gd").PLAYERS
const CALLS := {"chi": ["吃", "Chi"], "pong": ["碰", "Pong"], "kong": ["槓", "Kong"], "hu": ["和", "Hu"], "draw": ["流局", "No winner"]}

var table: TableView
var plaques: Array[SeatPlaque] = []
var _round: Label
var _actions: HBoxContainer
var _hint_box: PanelContainer
var _hint_row: HBoxContainer
var _menu: GlyphButton
var _input: Control
var _skip: Button
var _round_box: PanelContainer
var _compact := false
var _round_args: Array = []
## Claim prompts ignore taps briefly, so a stray second tap on Discard does nothing.
const CLAIM_GUARD := 0.45
const DISCARD_ZONE := 142.0 ## width of the Discard button plus a margin
var _guard := 0.0
var _claiming := false
var _pass_armed := false

const PAYMENT_TIME := 1.24
var _payment_tween: Tween
var _payment: Dictionary = {}
var _progress := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_clear_payments)
	for s in 4:
		var p := SeatPlaque.make(NAMES[s], s)
		add_child(p)
		plaques.append(p)
		p.resized.connect(_align_plaques)
	_menu = GlyphButton.make("menu", "Game menu")
	_menu.pressed.connect(menu_pressed.emit)
	add_child(_menu)
	_round_box = PanelContainer.new()
	_round_box.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.LACQUER, 0.94), 5, Color(UiKit.GOLD, 0.6), Vector2(14, 0)))
	_round_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_round = UiKit.label("", 13, UiKit.IVORY, 550)
	_round.custom_minimum_size.y = 44
	_round.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_round_box.add_child(_round)
	add_child(_round_box)
	_input = Control.new()
	_input.mouse_filter = Control.MOUSE_FILTER_STOP
	_input.gui_input.connect(_on_hand_input)
	_input.accessibility_name = "Your hand"
	add_child(_input)
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.LACQUER, 0.93), 5, Color(UiKit.GOLD, 0.52), Vector2(12, 6)))
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_row = UiKit.hbox(6)
	_hint_box.add_child(_hint_row)
	_hint_box.visible = false
	add_child(_hint_box)
	_actions = UiKit.hbox(6)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	add_child(_actions)
	_actions.resized.connect(_place_actions)
	_hint_box.resized.connect(_place_actions)
	_skip = UiKit.button("Skip", "quiet", Vector2(76, 44))
	_skip.visible = false
	add_child(_skip)
	SettingsManager.language_changed.connect(relayout, CONNECT_DEFERRED)
	resized.connect(relayout)
	relayout()


func skip_button() -> Button:
	return _skip


func _process(delta: float) -> void:
	if _guard <= 0.0:
		return
	_guard -= delta
	if _guard <= 0.0:
		_set_guarded(false)


func _set_guarded(on: bool) -> void:
	_guard = CLAIM_GUARD if on else 0.0
	for c in _actions.get_children():
		if c is Button:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP


## Passing up a win takes a second, deliberate tap.
func _on_pass(action: Dictionary, can_win: bool, b: Button) -> void:
	if can_win and not _pass_armed:
		_pass_armed = true
		b.text = "Skip win?"
		b.accessibility_name = "Skip the win? Tap again to confirm"
		b.add_theme_color_override("font_color", UiKit.DEFICIT)
		b.add_theme_color_override("font_hover_color", UiKit.DEFICIT)
		_set_guarded(true)
		_place_actions()
		return
	action_chosen.emit(action)


func relayout() -> void:
	var s := SettingsManager.safe_insets()
	var l := maxf(s.x, 14.0)
	var r := size.x - maxf(s.z, 14.0)
	var t := maxf(s.y, 10.0)
	var b := size.y - maxf(s.w, 8.0)
	if r - l < 100.0:
		return
	for button in _actions.get_children():
		if button.has_meta("action_caption"):
			_describe_action(button)
	_compact = r - l < 780.0
	_update_round()
	_round_box.reset_size()
	table.side_reserve = 110.0 if _compact else 150.0
	table.top_reserve = t
	table.split_hand = (r - l) * SettingsManager.points_per_unit < 628.5 and (b - t) * SettingsManager.points_per_unit > 400.0
	# Tiles sit above the home indicator; at least 44 pt wide whenever 14 fit.
	var hand_h := clampf(size.y * 0.185, 64.0, 92.0)
	if table.split_hand:
		hand_h = 146.0 / SettingsManager.points_per_unit
	table.hand_area = Rect2(l, b - hand_h, r - l, hand_h)
	table.frame_camera()
	_input.position = Vector2(l, b - hand_h - 26.0)
	_input.size = Vector2(r - l, hand_h + 26.0)
	_menu.position = Vector2(l, t)
	var target := maxf(44.0, ceilf(44.0 / SettingsManager.points_per_unit))
	_menu.size = Vector2(target, target)
	_round_box.position = Vector2(l + target + 8.0, t)
	_skip.custom_minimum_size.y = target
	for p in plaques:
		p.set_compact(_compact)
		p.reset_size()
	var mid := (t + b - hand_h) * 0.5
	plaques[0].position = Vector2(l, b - hand_h - plaques[0].size.y - 12.0)
	plaques[1].position = Vector2(r - plaques[1].size.x, mid - plaques[1].size.y * 0.72)
	plaques[2].position = Vector2(minf(size.x * 0.5 + size.y * 0.52, r - plaques[2].size.x), t)
	plaques[3].position = Vector2(l, mid - plaques[3].size.y * 0.72)
	_skip.position = Vector2(r - 76, table.hand_area.position.y - target - 12.0)
	_place_actions()


# A score change can widen a plaque without resizing the viewport.
func _align_plaques() -> void:
	if plaques.size() < 4 or not is_node_ready():
		return
	var right := table.hand_area.end.x
	plaques[1].position.x = right - plaques[1].size.x
	plaques[2].position.x = minf(size.x * 0.5 + size.y * 0.52, right - plaques[2].size.x)
	_place_actions()


func _place_actions() -> void:
	var s := SettingsManager.safe_insets()
	var r := size.x - maxf(s.z, 14.0)
	var y := table.hand_area.position.y - (8.0 if table.split_hand else 12.0)
	_actions.reset_size()
	_actions.position = Vector2(r - _actions.size.x, y - _actions.size.y)
	if _claiming:
		# Keep claims off the spot where Discard was, whenever there is room.
		var from := plaques[0].position.x + plaques[0].size.x + 12.0
		var to := r - DISCARD_ZONE - _actions.size.x
		if to >= from:
			_actions.position.x = clampf((size.x - _actions.size.x) * 0.5, from, to)
	# On narrow phones a full action bar would cover the player's own plaque: lift it.
	var own := plaques[0]
	var crowded := _actions.visible and _actions.position.x < own.position.x + own.size.x + 6.0
	own.position.y = (_actions.position.y - 8.0 if crowded else y) - own.size.y
	for seat in 4:
		var plaque := plaques[seat]
		var top := plaque.position.y - 35.0 if seat in [0, 3] else plaque.position.y + plaque.size.y + 5.0
		table.bonus_rects[seat] = Rect2(plaque.position.x, top, maxf(plaque.size.x, 90.0), 30.0)
	_hint_box.reset_size()
	var left := plaques[0].position.x + plaques[0].size.x + 12.0
	var right := _actions.position.x - 8.0 if _actions.visible else r
	_hint_box.position = Vector2(maxf(left, (left + right - _hint_box.size.x) * 0.5), y - _hint_box.size.y)
	# Never let the hint slide under the action buttons on narrow phones.
	if _actions.visible and _hint_box.position.x + _hint_box.size.x > _actions.position.x - 8.0:
		_hint_box.position.y = _actions.position.y - _hint_box.size.y - 8.0
		_hint_box.position.x = r - _hint_box.size.x


func _update_round() -> void:
	if _round_args.is_empty():
		return
	var format := tr("%s  %d/%d") if _compact else tr("%s Round   Hand %d of %d")
	_round.text = format % [tr(_round_args[0]), _round_args[1], _round_args[2]]


func update(snap: Dictionary) -> void:
	var winds: Array = []
	for s in 4:
		var w: int = (s - snap["dealer"] + 4) % 4
		winds.append(w)
		plaques[s].update(snap["scores"][s], w)
		plaques[s].set_active(snap["current"] == s and snap["phase"] != TurnManager.Phase.HAND_OVER)
	_round_args = [TileManager.WIND_NAMES[(snap["hand_index"] / 4) % 4], mini(snap["hand_index"] + 1, snap["match_hands"]), snap["match_hands"]]
	_update_round()
	var wl: Dictionary = snap["wall"]
	table.set_center(wl["tail"] - wl["head"] - wl["dead"], winds, -1 if snap["phase"] == TurnManager.Phase.HAND_OVER else snap["current"])
	for p in plaques:
		p.reset_size()
	_round_box.reset_size()
	_align_plaques()


func _on_hand_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := table.own_tile_at(_input.position + e.position)
		if id >= 0:
			tile_tapped.emit(id)


func clear_actions() -> void:
	for c in _actions.get_children():
		_actions.remove_child(c)
		c.queue_free()
	_actions.visible = false


## Claim and turn options. Discarding is offered separately once a tile is raised.
func show_actions(list: Array, claim_tile: int) -> void:
	clear_actions()
	_claiming = claim_tile >= 0
	_pass_armed = false
	var can_win := list.any(func(x: Dictionary) -> bool: return x["type"] == "hu")
	var chis := list.filter(func(x: Dictionary) -> bool: return x["type"] == "chi").size()
	var crowded := list.size() >= 5
	for a: Dictionary in list:
		var b: Button
		match a["type"]:
			"discard":
				continue
			"hu":
				b = UiKit.button("Hu" if crowded else "和  Hu", "primary", Vector2(72 if crowded else 112, 50))
				b.add_theme_font_size_override("font_size", 19)
			"pass":
				b = UiKit.button("Pass", "quiet", Vector2(68 if crowded else 84, 50))
			"chi":
				b = _tile_button("Chi" if chis < 2 else "", a["tiles"] + [claim_tile], claim_tile)
			"pong":
				b = UiKit.button("Pong" if crowded else "碰  Pong", "jade", Vector2(74 if crowded else 104, 50))
			"kong":
				b = UiKit.button("Kong" if crowded else "槓  Kong", "jade", Vector2(74 if crowded else 104, 50))
			_:
				b = _tile_button("Kong", [a["tile"]], -1)
		if a["type"] == "pass":
			b.name = "PassButton"
			b.pressed.connect(_on_pass.bind(a, can_win, b))
		else:
			b.pressed.connect(func() -> void: action_chosen.emit(a))
		_actions.add_child(b)
	_actions.visible = _actions.get_child_count() > 0
	if _actions.visible:
		_place_actions()
		_actions.modulate.a = 0.0
		create_tween().tween_property(_actions, "modulate:a", 1.0, CLAIM_GUARD if _claiming else 0.15)
		_set_guarded(_claiming)


func show_discard(tile: int, others: Array) -> void:
	show_actions(others, -1)
	if tile < 0:
		return
	var b := _tile_button("Discard", [tile], -1, "primary")
	b.name = "DiscardButton"
	b.pressed.connect(discard_pressed.emit)
	_actions.add_child(b)
	_actions.visible = true
	_actions.modulate.a = 1.0
	_place_actions()


func _tile_button(text: String, ids: Array, mark: int, kind: String = "jade") -> Button:
	var b := UiKit.button("", kind, Vector2(0, 50))
	b.set_meta("action_caption", text if text != "" else "Chi")
	b.set_meta("action_tiles", ids)
	var row := UiKit.hbox(3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UiKit.label(text, 15, UiKit.IVORY, 600)
	l.visible = text != ""
	row.add_child(l)
	var gap := Control.new()
	# With two Chinese characters the spacer sits at the center of the tap target.
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.visible = text != ""
	gap.custom_minimum_size.x = 4
	row.add_child(gap)
	var sorted: Array = ids.duplicate()
	sorted.sort()
	for id: int in sorted:
		var ic := TileIcon.make(id >> 2, 24 if text == "" else 26, id == mark)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
	_describe_action(b)
	b.add_child(UiKit.full(row))
	b.custom_minimum_size.x = 26 + (l.get_combined_minimum_size().x + 10 if text != "" else 0.0) + 29 * sorted.size()
	if text == "":
		b.custom_minimum_size.x = 94
	return b


func _describe_action(b: Button) -> void:
	var parts := PackedStringArray([tr(b.get_meta("action_caption"))])
	for id: int in b.get_meta("action_tiles"):
		parts.append(tr(TileManager.name_of(id >> 2)))
	b.accessibility_name = (", " if SettingsManager.language == "en" else "，").join(parts)


func show_hint(text: String, types: Array = []) -> void:
	for c in _hint_row.get_children():
		_hint_row.remove_child(c)
		c.queue_free()
	_hint_box.visible = text != ""
	if text == "":
		return
	_hint_row.add_child(UiKit.label(text, 13, UiKit.MUTED))
	for i in mini(types.size(), 6):
		_hint_row.add_child(TileIcon.make(types[i], 19))
	if types.size() > 6:
		_hint_row.add_child(UiKit.label("+%d" % (types.size() - 6), 13, UiKit.MUTED))
	_place_actions()


## A brief spoken-call card beside the player who made it.
func call_out(kind: String, seat: int) -> void:
	if kind.begins_with("bonus_"):
		_bonus_caption(kind.trim_prefix("bonus_").to_int(), seat)
		return
	var words: Array = CALLS[kind]
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.RED if kind == "hu" else UiKit.JADE, 5, UiKit.GOLD, Vector2(18, 6)))
	var row := UiKit.hbox(10)
	card.add_child(row)
	row.add_child(UiKit.title(words[0], 38, UiKit.GOLD))
	var en := UiKit.label(words[1], 21, UiKit.IVORY, 500, true)
	en.add_theme_font_override("font", UiKit.display_font())
	en.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(en)
	add_child(card)
	card.reset_size()
	var c := Vector2(size.x * 0.5, table.hand_area.position.y * 0.5)
	var at: Vector2 = [Vector2(c.x, table.hand_area.position.y - 58), Vector2(size.x * 0.5 + size.y * 0.42, c.y), Vector2(c.x, 78), Vector2(size.x * 0.5 - size.y * 0.42, c.y)][seat] if seat >= 0 else c
	card.position = at - card.size / 2.0
	card.pivot_offset = card.size / 2.0
	card.modulate.a = 0.0
	if not SettingsManager.reduced_motion:
		card.scale = Vector2.ONE * 0.82
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_property(card, "modulate:a", 0.0, 0.2)
	tw.tween_callback(card.queue_free)


func _bonus_caption(id: int, seat: int) -> void:
	var card := PanelContainer.new()
	card.name = "BonusCaption"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.JADE, 5, UiKit.GOLD, Vector2(12, 5)))
	var row := UiKit.hbox(8)
	card.add_child(row)
	row.add_child(UiKit.label(NAMES[seat], 14))
	row.add_child(UiKit.label("Replace", 14, UiKit.MUTED))
	row.add_child(UiKit.label(TileManager.BONUS_NAMES[id - TileManager.TILE_COUNT], 16, UiKit.GOLD, 600))
	add_child(card)
	card.reset_size()
	card.position = Vector2((size.x - card.size.x) * 0.5, table.hand_area.position.y * 0.47 + 48)
	var tw := create_tween()
	tw.tween_interval(0.52 / SettingsManager.game_speed())
	tw.tween_property(card, "modulate:a", 0.0, 0.12 / SettingsManager.game_speed())
	tw.tween_callback(card.queue_free)


## Use only the settled deltas. No points change hands in the presentation layer.
func show_payments(snap: Dictionary) -> void:
	_clear_payments()
	_payment = snap["result"]
	update(snap)
	_set_payment_progress(0.0)
	_payment_tween = create_tween()
	_payment_tween.tween_method(_set_payment_progress, 0.0, 1.0, PAYMENT_TIME / SettingsManager.game_speed())
	_payment_tween.tween_callback(_clear_payments)


func _set_payment_progress(t: float) -> void:
	_progress = t
	# Match every visible debit with an equal credit, including rounding.
	var winner: int = _payment["winner"]
	var incoming := 0
	var payer := 0
	for seat in 4:
		var change: int = _payment["delta"][seat]
		if change >= 0:
			continue
		var fraction := smoothstep(0.25, 0.66, t - payer * 0.055)
		var sent := roundi(-change * fraction)
		plaques[seat].show_total(_payment["scores"][seat] - change - sent)
		incoming += sent
		payer += 1
	plaques[winner].show_total(_payment["scores"][winner] - _payment["delta"][winner] + incoming)
	queue_redraw()


func _clear_payments() -> void:
	if _payment_tween and _payment_tween.is_valid():
		_payment_tween.kill()
	_payment = {}
	queue_redraw()


func _draw() -> void:
	if _payment.is_empty() or SettingsManager.reduced_motion:
		return
	var w: int = _payment["winner"]
	var to := plaques[w].get_rect().get_center()
	var payer := 0
	for seat in 4:
		if _payment["delta"][seat] >= 0:
			continue
		var from := plaques[seat].get_rect().get_center()
		var bend := clampf(from.distance_to(to) * 0.13, 22.0, 68.0)
		# Send a short train of brass coins behind the plaques, inside the safe area.
		for i in 3:
			var t := (_progress - 0.08 - payer * 0.055 - i * 0.05) / 0.48
			if t <= 0.0 or t >= 1.0:
				continue
			var u := smoothstep(0.0, 1.0, t)
			var p := from.lerp(to, u)
			p.y -= minf(bend, p.y - table.top_reserve - 12.0) * sin(u * PI)
			_coin(p, 7.0 + 2.0 * sin(t * PI))
		payer += 1
	for seat in 4:
		var amount: int = _payment["delta"][seat]
		if amount != 0:
			_payment_tag(seat, amount)


func _coin(p: Vector2, radius: float) -> void:
	draw_circle(p + Vector2(0, 2), radius, Color("683910"), true, -1, true)
	draw_circle(p, radius, UiKit.GOLD, true, -1, true)
	draw_circle(p, radius - 2.0, Color("a56b26"), false, 1.0, true)
	draw_rect(Rect2(p - Vector2.ONE * 2.0, Vector2.ONE * 4.0), UiKit.LACQUER)


func _payment_tag(seat: int, amount: int) -> void:
	var rect := plaques[seat].get_rect()
	var win := amount > 0
	var t := smoothstep(0.49 if win else 0.0, 0.64 if win else 0.14, _progress)
	var alpha := t * (1.0 - smoothstep(0.83, 1.0, _progress))
	if alpha <= 0.0:
		return
	var font := UiKit.body_font(700)
	var caption := UiKit.signed(amount)
	var width := maxf(50.0, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 18)
	var p := rect.get_center()
	if seat == 2:
		p.y = rect.end.y + 21.0
	elif seat == 1:
		p.x = rect.position.x - width * 0.5 - 7.0
	else:
		p.x = rect.end.x + width * 0.5 + 7.0
	p.y += (1.0 - t) * 8.0
	var box := Rect2(p - Vector2(width * 0.5, 14.0), Vector2(width, 28.0))
	var ink := UiKit.GOLD if win else UiKit.DEFICIT
	draw_rect(box, Color(UiKit.LACQUER, alpha * 0.97))
	draw_rect(box, Color(ink, alpha), false, 1.0)
	draw_string(font, box.position + Vector2(0, 20), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 18, Color(ink, alpha))
