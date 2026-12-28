extends Node
## Autoload. Player preferences, haptics and screen metrics.

signal changed
signal layout_changed
signal language_changed

const GameText := preload("res://scripts/game/game_text.gd")
const PREFS := ["sfx", "music", "haptics", "reduced_motion", "fast", "hints"]
var language := "en"

var _last_area := Rect2i()
var _fitting := false
var points_per_unit := 1.0

const PATH := "user://settings.cfg"
var sfx := 0.9
var music := 0.45
var haptics := true
var reduced_motion := false
var fast := false
var hints := true
var _pts_override := Vector2.ZERO
var _safe_override := PackedFloat32Array()


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in PREFS:
			set(k, c.get_value("prefs", k, get(k)))
		var saved: Variant = c.get_value("prefs", "language", "en")
		if saved is String and saved in GameText.LOCALES:
			language = saved
	GameText.install()
	TranslationServer.set_locale(language)
	# Development aid: --points=932x430 --safe=59,0,59,21 imitates a device.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--points="):
			var p := a.substr(9).split("x")
			_pts_override = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--safe="):
			for v in a.substr(7).split(","):
				_safe_override.append(float(v))
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(OS.has_feature("ios"))
	get_tree().root.size_changed.connect(_fit)
	_fit()


func set_language(locale: String) -> void:
	if locale not in GameText.LOCALES or locale == language:
		return
	language = locale
	TranslationServer.set_locale(language)
	store()
	language_changed.emit()


func store() -> void:
	var c := ConfigFile.new()
	c.set_value("prefs", "language", language)
	for k: String in PREFS:
		c.set_value("prefs", k, get(k))
	c.save(PATH)
	changed.emit()


func game_speed() -> float:
	return (1.7 if fast else 1.0) * (1.25 if reduced_motion else 1.0)


# A side column can switch edges without a window resize.
func _process(_delta: float) -> void:
	if DisplayServer.get_display_safe_area() != _last_area:
		_fit()


func _fit() -> void:
	var root := get_tree().root
	var px := Vector2(root.size)
	if _fitting or px.x < 2 or px.y < 2:
		return
	_fitting = true
	var pts := _pts_override
	if OS.has_feature("ios"):
		_last_area = DisplayServer.get_display_safe_area()
	if pts == Vector2.ZERO:
		if OS.has_feature("ios"):
			pts = px / maxf(1.0, DisplayServer.screen_get_scale())
		else:
			pts = Vector2(px.x / px.y * 430.0, 430.0)
	var insets := _insets_in_points(pts)
	# Constrain both axes. A height-only cap squeezed tall windows and sheets.
	var width := maxf(1.0, pts.x - insets.x - insets.z)
	var height := maxf(1.0, pts.y - insets.y - insets.w)
	points_per_unit = maxf(1.0, pts.y / 520.0)
	points_per_unit = minf(points_per_unit, minf(width / 660.0, height / 374.0))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i((pts / points_per_unit).ceil())
	_fitting = false
	layout_changed.emit()


func _insets_in_points(pts: Vector2) -> Vector4:
	if _safe_override.size() == 4:
		return Vector4(_safe_override[0], _safe_override[1], _safe_override[2], _safe_override[3])
	var win := Vector2(get_tree().root.size)
	var area := _last_area
	if not area.has_area() or area.end.x > win.x or area.end.y > win.y:
		return Vector4.ZERO
	var k := pts / win
	return Vector4(area.position.x * k.x, area.position.y * k.y, (win.x - area.end.x) * k.x, (win.y - area.end.y) * k.y).max(Vector4.ZERO)


## Safe-area insets in UI units, including asymmetric system bars.
func safe_insets() -> Vector4:
	var pts := _pts_override
	if pts == Vector2.ZERO:
		if not OS.has_feature("ios"):
			return Vector4.ZERO
		pts = Vector2(get_tree().root.size) / maxf(1.0, DisplayServer.screen_get_scale())
	return (_insets_in_points(pts) / points_per_unit).ceil()


func haptic(ms: int) -> void:
	if haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, clampf(ms / 45.0, 0.25, 1.0))
