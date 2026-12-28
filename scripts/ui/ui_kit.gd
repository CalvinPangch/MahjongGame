class_name UiKit
extends RefCounted
## Shared look: Kowloon 1976. Rosewood, red lacquer, brass and bone.

const IVORY := Color("fff1cf")
const MUTED := Color("e5c69b")
const GOLD := Color("f1c274")
const LACQUER := Color("231511")
const JADE := Color("16574a")
const RED := Color("a52b20")
const DEFICIT := Color("ff9980")

const PARLOUR := "res://assets/art/kowloon.tres"
const PORTRAITS := [Rect2(), Rect2(745, 220, 270, 270), Rect2(1230, 223, 256, 256), Rect2(1575, 211, 279, 279)]


static func portrait(seat: int) -> Texture2D:
	var crop := AtlasTexture.new()
	crop.atlas = load(PARLOUR)
	crop.region = PORTRAITS[seat]
	crop.filter_clip = true
	return crop


# Keep the neon and the players in frame. On tall windows the controls
# sit below the painting instead of covering the faces.
class ParlourBackdrop extends Control:
	var painting: Texture2D
	var shade_left := false
	var setup := false

	func _draw() -> void:
		var tall := size.y > size.x
		var area := Vector2(size.x, size.y * 0.68 if tall else size.y)
		var zoom := maxf(area.x / painting.get_width(), area.y / painting.get_height())
		var crop := area / zoom
		var origin := (painting.get_size() - crop) * Vector2(0.93, 0.45)
		draw_rect(Rect2(Vector2.ZERO, size), Color("1b0f0a"))
		draw_texture_rect_region(painting, Rect2(Vector2.ZERO, area), Rect2(origin, crop))
		var dark := Color("1b0f0a")
		var clear := Color(dark, 0.0)
		if tall:
			var y := area.y * (0.42 if setup else 0.55)
			draw_polygon(PackedVector2Array([Vector2(0,y), Vector2(size.x,y), area, Vector2(0,area.y)]), PackedColorArray([clear, clear, dark, dark]))
		elif shade_left:
			var edge := minf(size.x, (510.0 if setup else 398.0) + SettingsManager.safe_insets().x)
			var deep := Color(dark, 0.95 if setup else 0.68)
			draw_rect(Rect2(0, 0, edge * 0.65, size.y), deep)
			draw_polygon(PackedVector2Array([Vector2(edge * 0.65,0), Vector2(edge,0), Vector2(edge,size.y), Vector2(edge * 0.65,size.y)]), PackedColorArray([deep, clear, clear, deep]))


static func parlour(shade_left: bool = false) -> ParlourBackdrop:
	var view := ParlourBackdrop.new()
	view.painting = load(PARLOUR)
	view.shade_left = shade_left
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.resized.connect(view.queue_redraw)
	full(view)
	return view


# A thin brass return at each end of a painted wooden sign.
class SignTrim extends Control:
	func _draw() -> void:
		for side: int in [-1,1]:
			var x := 7.0 if side == 1 else size.x - 7.0
			var a := Color("eabc74")
			draw_line(Vector2(x, 8), Vector2(x, size.y - 8), a, 1.0, true)
			for y in [8.0, size.y - 8.0]:
				draw_line(Vector2(x, y), Vector2(x + 9 * side, y), a, 1.0, true)
			draw_circle(Vector2(x + 6 * side, size.y / 2), 1.7, a, true, -1, true)


static func trim(sign: Control) -> void:
	var brass := SignTrim.new()
	brass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(full(brass))


static var _theme: Theme
static var _display: FontVariation
static var _body: Dictionary = {}
static var _kai: Font
static var _chinese: SystemFont


# The bundled calligraphy subset covers the tile art. Use a complete CJK
# family for paragraphs and labels on Windows, iOS and Android.
static func chinese_font() -> Font:
	if _chinese == null:
		_chinese = SystemFont.new()
		_chinese.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "PingFang TC", "Microsoft JhengHei"])
	return _chinese


# Hide the duplicate caption on bilingual rows in either Chinese locale.
class EnglishDetail extends Label:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_TRANSLATION_CHANGED:
			visible = TranslationServer.get_locale().begins_with("en")


static func kai() -> Font:
	if _kai == null:
		_kai = load("res://assets/fonts/wenkai_subset.ttf")
	return _kai


static func display_font() -> Font:
	if _display == null:
		_display = FontVariation.new()
		_display.base_font = load("res://assets/fonts/Marcellus-Regular.ttf")
		_display.fallbacks = [kai(), chinese_font()] as Array[Font]
	return _display


static func body_font(weight: int = 500) -> Font:
	if not _body.has(weight):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Figtree.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		f.fallbacks = [chinese_font(), kai()] as Array[Font]
		_body[weight] = f
	return _body[weight]


static func box(bg: Color, radius: int = 12, border: Color = Color.TRANSPARENT, pad: Vector2 = Vector2(14, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body_font(500)
	t.default_font_size = 14
	t.set_color("font_color", "Label", IVORY)
	for st: Array in [["normal", 0.0], ["hover", 0.05], ["pressed", -0.08], ["disabled", 0.0]]:
		var b := box(Color("522a1d").lightened(maxf(0.0, st[1])).darkened(maxf(0.0, -st[1] * 2.0)), 11, Color(GOLD, 0.32))
		if st[0] == "disabled":
			b.bg_color.a = 0.4
		t.set_stylebox(st[0], "Button", b)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", IVORY)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.5))
	t.set_font("font", "Button", body_font(600))
	t.set_font_size("font_size", "Button", 15)
	t.set_stylebox("panel", "PanelContainer", box(Color(LACQUER, 0.98), 7, Color(GOLD, 0.7), Vector2(18, 14)))
	var track := box(Color(1, 1, 1, 0.14), 3, Color.TRANSPARENT, Vector2(0, 3))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(GOLD, 3, Color.TRANSPARENT, Vector2(0, 3)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, 3, Color.TRANSPARENT, Vector2(0, 3)))
	var knob := _dot(22, IVORY)
	for k: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(k, "HSlider", knob)
	var bar := box(Color(1, 1, 1, 0.0), 2, Color.TRANSPARENT, Vector2(2, 2))
	t.set_stylebox("scroll", "VScrollBar", bar)
	for k: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", box(Color(GOLD, 0.45), 2, Color.TRANSPARENT, Vector2(2, 2)))
	_theme = t
	return t


static func _dot(size: int, color: Color) -> Texture2D:
	var k := 3
	var img := Image.create(size * k, size * k, false, Image.FORMAT_RGBA8)
	var c := size * k / 2.0
	for y in size * k:
		for x in size * k:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			img.set_pixel(x, y, Color(color, clampf(c - 1.0 - d, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(size, size))
	return tex


static func label(text: String, size: int = 14, color: Color = IVORY, weight: int = 500, english_detail: bool = false) -> Label:
	var l := EnglishDetail.new() if english_detail else Label.new()
	l.text = text
	l.add_theme_font_override("font", body_font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size: int = 26, color: Color = IVORY) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", display_font())
	return l


## kind: "primary" (red lacquer), "jade", "quiet", "danger"
static func button(text: String, kind: String = "jade", min_size: Vector2 = Vector2(96, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	var bg: Color = {"primary": RED, "jade": JADE, "quiet": Color(LACQUER, 0.94), "danger": Color("7a2a20")}[kind]
	var edge: Color = Color("f5d48e") if kind == "primary" else Color(GOLD, 0.55)
	b.add_theme_stylebox_override("normal", box(bg, 5, edge))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.09), 5, edge))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.18), 5, edge))
	if kind == "primary":
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, IVORY)
	b.pressed.connect(func() -> void:
		AudioManager.play("button")
		SettingsManager.haptic(8))
	return b


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func art(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return full(t)


## Horizontal or vertical darkening so text stays legible over artwork.
static func shade(from: Color, to: Color, vertical: bool = false) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	gt.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return full(t)


static func signed(n: int) -> String:
	return "+%d" % n if n > 0 else str(n).replace("-", "−")


static func safe_margin(extra: float = 14.0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var apply := func() -> void:
		var s := SettingsManager.safe_insets()
		m.add_theme_constant_override("margin_left", int(maxf(s.x, extra)))
		m.add_theme_constant_override("margin_top", int(maxf(s.y, extra)))
		m.add_theme_constant_override("margin_right", int(maxf(s.z, extra)))
		m.add_theme_constant_override("margin_bottom", int(maxf(s.w, extra)))
	apply.call()
	m.resized.connect(apply)
	# A loading overlay can leave and re-enter the tree during a scene swap.
	m.tree_entered.connect(func() -> void:
		SettingsManager.layout_changed.connect(apply)
		apply.call())
	m.tree_exiting.connect(func() -> void: SettingsManager.layout_changed.disconnect(apply))
	full(m)
	return m


static func appear(c: Control, from: Vector2 = Vector2(0, 14)) -> void:
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, 0.22)
	if not SettingsManager.reduced_motion and not (c.get_parent() is Container):
		var home := c.position
		c.position = home + from
		tw.tween_property(c, "position", home, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
