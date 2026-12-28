class_name GlyphButton
extends Button
## 44 pt round button with a drawn line icon.

var glyph := "menu"


static func make(p_glyph: String, label: String) -> GlyphButton:
	var b := GlyphButton.new()
	b.glyph = p_glyph
	b.tooltip_text = label
	b.accessibility_name = label
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UiKit.box(Color(UiKit.LACQUER, 0.72), 22, Color(UiKit.GOLD, 0.3)))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(UiKit.LACQUER, 0.8), 22, Color(UiKit.GOLD, 0.3)))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("17513c"), 22, UiKit.GOLD))
	b.pressed.connect(func() -> void: AudioManager.play("button"))
	return b


func _draw() -> void:
	var c := size / 2.0
	var col := UiKit.IVORY
	match glyph:
		"menu":
			for y: float in [-5.5, 0.0, 5.5]:
				draw_line(c + Vector2(-8, y), c + Vector2(8, y), col, 1.8, true)
		"close":
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), col, 1.8, true)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), col, 1.8, true)
		"back":
			draw_polyline(PackedVector2Array([c + Vector2(3, -7), c + Vector2(-4, 0), c + Vector2(3, 7)]), col, 1.8, true)
