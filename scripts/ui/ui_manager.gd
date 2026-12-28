class_name UIManager
extends CanvasLayer
## Owns every screen. Emits intent; GameManager decides what happens.

signal new_match(level: int, hands: int, mode: String)
signal resume_match(mode: String)
signal leave_match
signal pause_changed(active: bool)
signal next_hand
signal play_again

var mode := "zung_jung"
var hud: Hud
var _root: Control
var _screen: Control
var _sheet: Sheet
var _in_pause := false
var _save_warning: Button


func build(table: TableView) -> void:
	_root = Control.new()
	_root.theme = UiKit.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full(_root))
	hud = Hud.new()
	hud.table = table
	_root.add_child(UiKit.full(hud))
	hud.visible = false
	hud.menu_pressed.connect(open_sheet.bind("pause"))
	_save_warning = UiKit.button("Match not saved. Tap to retry", "quiet", Vector2(250, 44))
	_save_warning.name = "SaveWarning"
	_save_warning.accessibility_name = "Match not saved. Retry saving"
	_save_warning.add_theme_color_override("font_color", Color("ffcfb1"))
	_save_warning.hide()
	_root.add_child(_save_warning)
	_root.resized.connect(_place_warning)
	SettingsManager.layout_changed.connect(_place_warning)
	_place_warning()


func _place_warning() -> void:
	var s := SettingsManager.safe_insets()
	_save_warning.reset_size()
	_save_warning.position = Vector2((s.x + _root.size.x - s.z - _save_warning.size.x) * 0.5, maxf(8.0, s.y))


func set_save_warning(failed: bool) -> void:
	_save_warning.visible = failed
	if failed:
		_save_warning.move_to_front()


func _swap(s: Control) -> void:
	if _screen:
		_screen.queue_free()
	_screen = s
	if s:
		_root.add_child(UiKit.full(s))


func show_menu() -> void:
	dismiss_pause()
	set_save_warning(false)
	var m := MenuScreen.new()
	m.start_match.connect(new_match.emit)
	m.resume_match.connect(resume_match.emit)
	m.open_panel.connect(open_sheet)
	hud.visible = false
	_swap(m)


func show_game() -> void:
	hud.visible = true
	hud.relayout()
	_swap(null)


func show_result(r: Dictionary, snap: Dictionary, is_last: bool) -> void:
	var p := ResultPanel.new()
	_swap(p)
	p.setup(r, snap, is_last)
	p.place_table_bar(hud.table.hand_area)
	p.menu_pressed.connect(open_sheet.bind("pause"))
	if _save_warning.visible:
		_save_warning.move_to_front()
	p.next_pressed.connect(func() -> void:
		_swap(null)
		next_hand.emit())


func refit_result() -> void:
	if _screen is ResultPanel:
		(_screen as ResultPanel).place_table_bar(hud.table.hand_area)


func show_match_end(scores: Array, place: int) -> void:
	set_save_warning(false)
	var e := MatchEndScreen.new()
	hud.visible = false
	_swap(e)
	e.setup(scores, place)
	e.play_again.connect(play_again.emit)
	e.to_menu.connect(show_menu)


func open_sheet(which: String) -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	match which:
		"settings":
			_sheet = Sheet.settings()
		"statistics":
			_sheet = Sheet.statistics()
		"rules":
			_sheet = Sheet.rules(mode if _in_pause else "both")
		"pause":
			_in_pause = true
			pause_changed.emit(true)
			_sheet = Sheet.pause()
	_sheet.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_sheet)
	_sheet.closed.connect(func() -> void:
		if _in_pause and which != "pause":
			open_sheet("pause")
		elif _in_pause:
			dismiss_pause())
	_sheet.chosen.connect(func(what: String) -> void:
		if what == "leave":
			# Keep the game paused until the save has actually succeeded.
			leave_match.emit()
		else:
			open_sheet(what))


func dismiss_pause() -> void:
	if not _in_pause:
		return
	_in_pause = false
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	pause_changed.emit(false)


func report_leave_failure() -> void:
	if not _in_pause:
		open_sheet("pause")
	var retry := _sheet.find_child("SaveAndLeave", true, false) as Button
	if retry:
		retry.text = "Save failed. Retry and leave"
		retry.accessibility_name = retry.text
		retry.add_theme_color_override("font_color", Color("ffcfb1"))
	_save_warning.hide()


func sheet_open() -> bool:
	return is_instance_valid(_sheet) and not _sheet.is_queued_for_deletion()
