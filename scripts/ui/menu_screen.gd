class_name MenuScreen
extends Control
## Title screen and new-match setup.

signal start_match(level: int, hands: int, mode: String)
signal resume_match(mode: String)
signal open_panel(name: String)

const LEVELS: Array = [
	["Easy", "Relaxed opponents, with discard suggestions"],
	["Normal", "Builds efficiently and plays safe when threatened"],
	["Expert", "Weighs odds, hand value and your discards"],
]
var _backdrop: UiKit.ParlourBackdrop
var _home: VBoxContainer
var _setup: VBoxContainer
var _mode := "singapore"
var _modes: Array[Button] = []
var _warning: Label
var _level := 1
var _hands := 16
var _level_buttons: Array[Button] = []
var _length_buttons: Array[Button] = []
var _level_note: Label


func _ready() -> void:
	_backdrop = UiKit.parlour(true)
	add_child(_backdrop)
	var m := UiKit.safe_margin(28)
	add_child(m)
	var holder := UiKit.vbox(0)
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	m.add_child(holder)
	var arrange := func() -> void:
		var tall := size.y > size.x
		holder.alignment = BoxContainer.ALIGNMENT_END if tall else BoxContainer.ALIGNMENT_CENTER
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if tall else Control.SIZE_SHRINK_BEGIN
		_backdrop.queue_redraw()
	resized.connect(arrange)
	arrange.call()
	_home = UiKit.vbox(10)
	_home.custom_minimum_size.x = 290
	holder.add_child(_home)
	_setup = UiKit.vbox(5)
	_setup.custom_minimum_size.x = 380
	_setup.visible = false
	holder.add_child(_setup)
	_build_home()
	_build_setup()


func _build_home() -> void:
	var district := UiKit.label("K O W L O O N    •    1 9 7 6", 12, UiKit.GOLD, 650)
	district.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home.add_child(district)
	var name_row := UiKit.hbox(12)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UiKit.title("Jade Table", 48)
	title.add_theme_color_override("font_shadow_color", Color("7e271a"))
	title.add_theme_constant_override("shadow_offset_y", 2)
	name_row.add_child(title)
	var seal := PanelContainer.new()
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.add_theme_stylebox_override("panel", UiKit.box(UiKit.RED, 3, UiKit.GOLD, Vector2(3, 2)))
	var stamp := UiKit.title("玉\n桌", 17)
	stamp.add_theme_constant_override("line_spacing", -2)
	seal.add_child(stamp)
	name_row.add_child(seal)
	_home.add_child(name_row)
	var sub := UiKit.hbox(10)
	for i in 3:
		if i == 1:
			sub.add_child(UiKit.title("Singapore · Zung Jung", 16, UiKit.GOLD))
		else:
			var line := ColorRect.new()
			line.color = Color(UiKit.GOLD, 0.72)
			line.custom_minimum_size.y = 1
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sub.add_child(line)
	_home.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	_home.add_child(gap)
	var saved := false
	for mode: String in ["singapore", "zung_jung"]:
		if not SaveManager.has_match(mode):
			continue
		saved = true
		var label := "Continue Singapore" if mode == "singapore" else "Continue Zung Jung"
		var c := UiKit.button(label, "primary", Vector2(250, 46))
		c.pressed.connect(resume_match.emit.bind(mode))
		UiKit.trim(c)
		_home.add_child(c)
	var n := UiKit.button("New match", "jade" if saved else "primary", Vector2(250, 50))
	n.pressed.connect(_show_setup.bind(true))
	UiKit.trim(n)
	_home.add_child(n)
	var row := UiKit.hbox(8)
	_home.add_child(row)
	for p: String in ["Rules", "Statistics", "Settings"]:
		var b := UiKit.button(p, "quiet", Vector2(0, 46))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func() -> void: open_panel.emit(p.to_lower()))
		row.add_child(b)


func _build_setup() -> void:
	var head := UiKit.hbox(10)
	var back := GlyphButton.make("back", "Back")
	back.pressed.connect(_show_setup.bind(false))
	head.add_child(back)
	head.add_child(UiKit.title("New match", 30))
	_setup.add_child(head)
	var modes := UiKit.hbox(8)
	_setup.add_child(modes)
	for mode: String in ["singapore", "zung_jung"]:
		var sg := mode == "singapore"
		var option := UiKit.button("Singapore Mahjong" if sg else "Zung Jung Mahjong", "quiet", Vector2(181, 46))
		option.name = "Mode_" + mode
		option.pressed.connect(func() -> void:
			_mode = mode
			_refresh())
		option.set_meta("mode", mode)
		_modes.append(option)
		modes.add_child(option)
	_setup.add_child(UiKit.label("Opponents", 13, UiKit.MUTED))
	var lv := UiKit.hbox(8)
	_setup.add_child(lv)
	for i in 3:
		var b := UiKit.button(LEVELS[i][0], "quiet", Vector2(118, 48))
		b.pressed.connect(func() -> void:
			_level = i
			_refresh())
		lv.add_child(b)
		_level_buttons.append(b)
	_level_note = UiKit.label("", 13, UiKit.IVORY)
	_setup.add_child(_level_note)
	_setup.add_child(UiKit.label("Length", 13, UiKit.MUTED))
	var ln := UiKit.hbox(8)
	_setup.add_child(ln)
	for o: Array in [[4, "One round, 4 hands"], [16, "Full match, 16 hands"]]:
		var b := UiKit.button(o[1], "quiet", Vector2(181, 48))
		b.set_meta("n", o[0])
		b.pressed.connect(func() -> void:
			_hands = o[0]
			_refresh())
		ln.add_child(b)
		_length_buttons.append(b)
	var go := UiKit.button("Sit down", "primary", Vector2(250, 50))
	go.pressed.connect(func() -> void: start_match.emit(_level, _hands, _mode))
	UiKit.trim(go)
	_setup.add_child(go)
	_warning = UiKit.label("", 12, UiKit.MUTED)
	_setup.add_child(_warning)
	_refresh()


func _refresh() -> void:
	for b in _modes:
		_mark(b, b.get_meta("mode") == _mode)
	_warning.text = "148 tiles · Flowers, seasons and animals" if _mode == "singapore" else "136 tiles · No flowers"
	if SaveManager.has_match(_mode):
		_warning.text = "Replaces only this mode’s saved match."
	for i in 3:
		_mark(_level_buttons[i], i == _level)
	for b in _length_buttons:
		_mark(b, b.get_meta("n") == _hands)
	_level_note.text = LEVELS[_level][1]


func _mark(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", UiKit.box(UiKit.JADE if on else Color(UiKit.LACQUER, 0.93), 5, UiKit.GOLD if on else Color(UiKit.GOLD, 0.25)))


func _show_setup(on: bool) -> void:
	_backdrop.setup = on
	_backdrop.queue_redraw()
	_setup.visible = on
	_home.visible = not on
	UiKit.appear(_setup if on else _home)
