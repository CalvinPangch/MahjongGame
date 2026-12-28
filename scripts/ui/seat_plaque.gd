class_name SeatPlaque
extends PanelContainer
## Portrait, name, seat wind and score for one player.

var _score: Label
var _wind: Label
var _name: Label
var _shown := 0


static func make(p_name: String, seat: int) -> SeatPlaque:
	var p := SeatPlaque.new()
	p._build(p_name, seat)
	return p


func _build(p_name: String, seat: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_active(false)
	var row := UiKit.hbox(9)
	add_child(row)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(44, 44)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.add_theme_stylebox_override("panel", UiKit.box(UiKit.RED, 3))
	row.add_child(frame)
	if seat != 0:
		var picture := TextureRect.new()
		picture.texture = UiKit.portrait(seat)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.add_child(UiKit.full(picture))
	else:
		var seal := UiKit.title("玉", 25, UiKit.GOLD)
		seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(UiKit.full(seal))
	var rim := Panel.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.add_theme_stylebox_override("panel", UiKit.box(Color.TRANSPARENT, 3, Color(UiKit.GOLD, 0.5), Vector2.ZERO))
	frame.add_child(UiKit.full(rim))
	var col := UiKit.vbox(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var top := UiKit.hbox(6)
	col.add_child(top)
	_wind = UiKit.label("", 15, UiKit.GOLD)
	_name = UiKit.label(p_name, 13, UiKit.MUTED, 500)
	top.add_child(_wind)
	top.add_child(_name)
	_score = UiKit.label("0", 18, UiKit.IVORY, 650)
	_score.add_theme_font_size_override("font_size", 18)
	col.add_child(_score)


func set_active(on: bool) -> void:
	add_theme_stylebox_override("panel", UiKit.box(Color("77291b") if on else Color(UiKit.LACQUER, 0.94), 6, UiKit.GOLD if on else Color(UiKit.GOLD, 0.54), Vector2(8, 6)))


func set_compact(on: bool) -> void:
	_name.visible = not on


func update(score: int, wind: int) -> void:
	_wind.text = TileManager.WIND_GLYPHS[wind]
	_wind.add_theme_color_override("font_color", UiKit.DEFICIT if wind == 0 else UiKit.GOLD)
	show_total(score)


func show_total(v: int) -> void:
	if v == _shown:
		return
	_shown = v
	_score.text = str(v).replace("-", "−")
	_score.add_theme_color_override("font_color", UiKit.DEFICIT if v < 0 else UiKit.IVORY)
