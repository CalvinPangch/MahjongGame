extends Control
## The title and the load run together. A tap can skip the presentation,
## but only a successful load can open the menu.

const MAIN := "res://scenes/main.tscn"
# TableView creates these at runtime, so loading main.tscn alone misses them.
const RESOURCES := [
	MAIN, UiKit.PARLOUR, "res://assets/env/studio.png",
	"res://assets/models/table.glb", "res://assets/art/walnut.webp",
	"res://assets/art/felt.webp", "res://assets/models/accessories.glb",
	"res://assets/models/die.glb", "res://assets/models/tile.glb",
	"res://assets/shaders/tile.gdshader", "res://assets/tiles/tile_faces.png",
	"res://assets/tiles/tile_normal.png",
]
const INTRO := 1.55
const DISSOLVE := 0.42

var _layer := CanvasLayer.new()
var _cover := Control.new()
var _splash := Control.new()
var _loading := Control.new()
var _fan: Array[TileIcon] = []
var _title := UiKit.title("Jade Table", 62)
var _winds := UiKit.hbox(14)
var _status := UiKit.label("Preparing the table", 16)
var _percent := UiKit.label("", 16, UiKit.GOLD, 650)
var _track := ProgressBar.new()
var _retry: Button
var _elapsed := 0.0
var _skip := false
var _failed := false
var _ready_assets: Array[Resource] = []
var _target := 0.0


# Brass key pattern at the ends of the sign and along the screen edge.
class Inlay extends Control:
	func _draw() -> void:
		var gold := Color(UiKit.GOLD, 0.79)
		for x in [-1, 1]:
			for y in [-1, 1]:
				var start := Vector2(0 if x == 1 else size.x, 0 if y == 1 else size.y)
				var dir := Vector2(x, y)
				var line := PackedVector2Array()
				for p in [Vector2(0, 42), Vector2.ZERO, Vector2(68, 0)]:
					line.append(start + p * dir)
				draw_polyline(line, gold, 1.2, true)
				line.clear()
				for p in [Vector2(5, 26), Vector2(5, 12), Vector2(12, 12), Vector2(12, 5), Vector2(36, 5)]:
					line.append(start + p * dir)
				draw_polyline(line, gold, 1.0, true)
				draw_circle(start + Vector2(6, 6) * dir, 1.8, gold)


func _ready() -> void:
	theme = UiKit.theme()
	_layer.layer = 100
	add_child(_layer)
	_layer.add_child(UiKit.full(_cover))
	_cover.theme = theme
	_cover.add_child(UiKit.full(_splash))
	_splash.add_child(UiKit.art("res://assets/art/menu_background.webp"))
	_splash.add_child(UiKit.shade(Color("031c1745"), Color("031712b8"), true))
	var safe := UiKit.safe_margin(24)
	_splash.add_child(safe)
	var center := CenterContainer.new()
	safe.add_child(center)
	var logo := UiKit.vbox(4)
	center.add_child(logo)
	var fan := Control.new()
	fan.custom_minimum_size = Vector2(180, 98)
	fan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.add_child(fan)
	for t in [18, 9, 32]:
		var tile := TileIcon.make(t, 55 if t == 32 else 49)
		tile.tooltip_text = ""
		tile.reset_size()
		tile.pivot_offset = tile.size * 0.5
		fan.add_child(tile)
		_fan.append(tile)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_shadow_color", Color("031512"))
	_title.add_theme_constant_override("shadow_offset_y", 3)
	logo.add_child(_title)
	_winds.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_child(_winds)
	for glyph: String in ["", "東", "南", "西", "北", ""]:
		if glyph.is_empty():
			var rule := ColorRect.new()
			rule.color = Color(UiKit.GOLD, 0.76)
			rule.custom_minimum_size = Vector2(49, 1)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_winds.add_child(rule)
		else:
			_winds.add_child(UiKit.title(glyph, 19, UiKit.GOLD))
	_build_loading()
	var border := UiKit.safe_margin(16)
	_cover.add_child(border)
	var corners := Inlay.new()
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corners.resized.connect(corners.queue_redraw)
	border.add_child(corners)
	_skip = SettingsManager.reduced_motion or SettingsManager.fast
	_present(0.0)
	_request()


func _build_loading() -> void:
	_cover.add_child(UiKit.full(_loading))
	_loading.add_child(UiKit.art("res://assets/art/loading_screen.webp"))
	_loading.add_child(UiKit.shade(Color("10080100"), Color("051c19fa"), true))
	var safe := UiKit.safe_margin(48)
	_loading.add_child(safe)
	var col := UiKit.vbox(10)
	col.alignment = BoxContainer.ALIGNMENT_END
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.custom_minimum_size.x = 386
	safe.add_child(col)
	var title := UiKit.title("Jade Table", 35)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var row := UiKit.hbox(8)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status)
	row.add_child(_percent)
	col.add_child(row)
	_track.show_percentage = false
	_track.step = 0.0
	_track.custom_minimum_size.y = 5
	_track.add_theme_stylebox_override("background", UiKit.box(Color("fff1cf38"), 2, Color.TRANSPARENT, Vector2.ZERO))
	_track.add_theme_stylebox_override("fill", UiKit.box(UiKit.GOLD, 2, Color.TRANSPARENT, Vector2.ZERO))
	col.add_child(_track)
	_retry = UiKit.button("Try again", "primary", Vector2(178, 46))
	_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry.hide()
	_retry.pressed.connect(_retry_load)
	col.add_child(_retry)


func _input(event: InputEvent) -> void:
	if _failed:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_skip = true
		get_viewport().set_input_as_handled()


func _present(delta: float) -> void:
	_elapsed += delta
	var mix := 1.0 if _skip else smoothstep(INTRO, INTRO + DISSOLVE, _elapsed)
	_loading.modulate.a = mix
	_loading.visible = mix > 0.0
	_splash.visible = mix < 1.0
	if _splash.visible:
		for i in _fan.size():
			var tile := _fan[i]
			var side: float = [-1.0, 1.0, 0.0][i]
			var t := clampf((_elapsed - 0.07 * i) / 0.5, 0.0, 1.0)
			var open := 1.0 - pow(1.0 - t, 3.0)
			var point := Vector2(90 + side * 48 * open, 45 + absf(side) * 9)
			tile.position = point - tile.pivot_offset + Vector2(0, 22 * (1.0 - open) - sin(PI * t) * 4)
			tile.rotation = side * 0.28 * open
			tile.modulate.a = smoothstep(0.0, 0.5, t)
		_title.modulate.a = smoothstep(0.15, 0.68, _elapsed)
		_winds.modulate.a = smoothstep(0.38, 0.83, _elapsed)
	if _failed:
		return
	# Ease towards completed work only. Never predict a percentage or finish
	# early when a slow device is still loading a model.
	var value := _target * 100.0
	_track.value = value if _skip else move_toward(_track.value, value, delta * 105.0 * mix)
	_percent.text = "%d%%" % int(_track.value)


func _request() -> void:
	var path: String = RESOURCES[_ready_assets.size()]
	if ResourceLoader.load_threaded_request(path) != OK:
		_fail(path)


func _process(delta: float) -> void:
	if _ready_assets.size() < RESOURCES.size():
		var path: String = RESOURCES[_ready_assets.size()]
		var progress := []
		var state := ResourceLoader.load_threaded_get_status(path, progress)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var fraction := clampf(progress[0], 0.0, 0.99) if not progress.is_empty() else 0.0
			_target = maxf(_target, (_ready_assets.size() + fraction) / RESOURCES.size())
		else:
			var asset: Resource
			if state != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				asset = ResourceLoader.load_threaded_get(path)
			if asset == null:
				_fail(path)
				return
			_ready_assets.append(asset)
			_target = float(_ready_assets.size()) / RESOURCES.size()
			if _ready_assets.size() < RESOURCES.size():
				_request()
	_present(delta)
	if _track.value >= 100.0 and _ready_assets.size() == RESOURCES.size():
		_open_menu()


func _fail(path: String) -> void:
	push_error("Could not load " + path)
	set_process(false)
	_failed = true
	_skip = true
	_present(0.0)
	_track.hide()
	_percent.hide()
	_retry.show()
	_status.text = "Could not prepare the table."
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _retry_load() -> void:
	_failed = false
	_track.show()
	_percent.show()
	_retry.hide()
	_status.text = "Preparing the table"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	set_process(true)
	_request()


func _open_menu() -> void:
	set_process(false)
	set_process_input(false)
	_status.text = "Table ready"
	var tree := get_tree()
	# Keep the artwork and preloaded resources alive through the scene swap.
	# Fade only once the menu has mounted beneath the cover.
	_layer.set_meta("resources", _ready_assets)
	_layer.reparent(tree.root)
	var error := tree.change_scene_to_packed(_ready_assets[0] as PackedScene)
	if error != OK:
		_layer.reparent(self)
		_layer.remove_meta("resources")
		_ready_assets.clear()
		_target = 0.0
		_track.value = 0
		set_process_input(true)
		_fail(MAIN)
		return
	_reveal(tree, _layer, _cover)


static func _reveal(tree: SceneTree, layer: CanvasLayer, cover: Control) -> void:
	await tree.scene_changed
	if not SettingsManager.reduced_motion:
		var tw := layer.create_tween()
		tw.tween_property(cover, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
		await tw.finished
	layer.queue_free()
