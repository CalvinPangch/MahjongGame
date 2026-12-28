class_name TileIcon
extends Control
## A flat Mahjong tile for panels and buttons, drawn from the same atlas as the 3D set.

static var _atlas: Texture2D
var type := 0
var highlighted := false


static func make(p_type: int, width: float = 26.0, highlight: bool = false) -> TileIcon:
	var t := TileIcon.new()
	t.type = p_type
	t.highlighted = highlight
	t.custom_minimum_size = Vector2(width, width / 0.75 + 3.0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.tooltip_text = TileManager.name_of(p_type)
	return t


func _draw() -> void:
	if _atlas == null:
		_atlas = load("res://assets/tiles/tile_faces.png")
	var w := size.x
	var h := size.y - 3.0
	var r := int(w * 0.13)
	draw_style_box(UiKit.box(Color("0f5a3e"), r, Color.TRANSPARENT, Vector2.ZERO), Rect2(0, 3, w, h))
	draw_style_box(UiKit.box(Color("f4ead5"), r, UiKit.GOLD if highlighted else Color("cdbd9b"), Vector2.ZERO), Rect2(0, 0, w, h))
	draw_texture_rect_region(_atlas, Rect2(w * 0.03, h * 0.03, w * 0.94, h * 0.94), Rect2((type % 8) * 256.0, floorf(type / 8.0) * 2048.0 / 6.0, 256.0, 2048.0 / 6.0))
	if highlighted:
		var s := UiKit.box(Color.TRANSPARENT, r, UiKit.GOLD, Vector2.ZERO)
		s.set_border_width_all(2)
		draw_style_box(s, Rect2(-1, -1, w + 2, h + 2))
