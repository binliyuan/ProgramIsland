extends Node

## 软键盘打开时只给同一个 CodeEdit 腾出空间，保留撤销历史、光标和选区。
signal editing_finished

var expanded := false
var _editor: CodeEdit
var _strip: HBoxContainer
var _rest: Array[Control] = []
var _spacer: Control
var _keyboard := 0
var _guide: Control
var _had_guide := false
var _margins: MarginContainer
var _normal_margin: int

static func fit_toolbar(bar: HBoxContainer) -> void:
	bar.add_theme_constant_override("separation", 4)
	for item in bar.get_children():
		if item is Button:
			item.text = {"⊕": "A+", "⊖": "A-", "◎": "复位"}.get(item.text, item.text)
			item.custom_minimum_size = Vector2(48, 50)
			item.add_theme_font_size_override("font_size", 18)

func setup(box: VBoxContainer, editor: CodeEdit, tools: HBoxContainer,
		rest: Array[Control], guide: Control, cpp: bool) -> void:
	_editor = editor
	_rest = rest
	_guide = guide
	_margins = box.get_parent()
	_normal_margin = _margins.get_theme_constant("margin_left")
	_spacer = Control.new()
	_spacer.hide()
	box.add_child(_spacer)
	_strip = HBoxContainer.new()
	_strip.name = "TypingTools"
	_strip.hide()
	var panel := editor.get_parent()
	panel.add_child(_strip)
	panel.move_child(_strip, 0)
	_key(tools, "全屏编写", expand_editor, false).name = "ExpandEditor"
	for symbol in (["(", ")", "{", "}", ";", "=", ","] if cpp else ["(", ")", "[", "]", ":", "=", ","]):
		_key(_strip, symbol, _insert.bind(symbol))
	_key(_strip, "缩进", _insert.bind("    "))
	_key(_strip, "换行", _insert.bind("\n"))
	_key(_strip, "完成", collapse, false).name = "FinishEditing"
	_editor.virtual_keyboard_enabled = true
	_editor.resized.connect(_follow_caret)
	set_process(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD))
	if is_processing():
		get_window().size_changed.connect(_resize_keyboard)

func _resize_keyboard() -> void:
	if expanded:
		fit_keyboard.call_deferred(DisplayServer.virtual_keyboard_get_height())

func _key(parent: HBoxContainer, text: String, callback: Callable, fill := true) -> Button:
	var key := Button.new()
	key.text = text
	key.focus_mode = Control.FOCUS_NONE
	key.custom_minimum_size = Vector2(56, 54)
	if fill:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.add_theme_font_size_override("font_size", 23 if fill else 20)
	key.add_theme_color_override("font_color", Color("#fff9eb") if fill else Color("#0b314d"))
	for state in ["normal", "hover", "pressed"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#31516e") if fill else Color("#ffdb83")
		if state == "pressed":
			bg.bg_color = bg.bg_color.lightened(0.2)
		bg.set_corner_radius_all(12)
		bg.content_margin_left = 14
		bg.content_margin_right = 14
		key.add_theme_stylebox_override(state, bg)
	parent.add_child(key)
	key.pressed.connect(callback)
	return key

func _insert(text: String) -> void:
	if _editor.editable:
		_editor.grab_focus()
		_editor.insert_text_at_caret(text)

func expand_editor() -> void:
	if expanded or not _editor.editable or not _editor.is_visible_in_tree():
		return
	expanded = true
	_had_guide = _guide.visible
	_guide.hide()
	for item in _rest:
		item.hide()
	_strip.show()
	_editor.grab_focus()
	_follow_caret()

func collapse() -> void:
	if not expanded:
		return
	expanded = false
	_editor.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	_strip.hide()
	_spacer.hide()
	_margins.add_theme_constant_override("margin_left", _normal_margin)
	_margins.add_theme_constant_override("margin_right", _normal_margin)
	for item in _rest:
		item.show()
	_guide.visible = _had_guide
	_keyboard = 0
	editing_finished.emit()

func _follow_caret() -> void:
	if expanded:
		_editor.call_deferred("adjust_viewport_to_caret")

func _process(_delta: float) -> void:
	var height := DisplayServer.virtual_keyboard_get_height()
	if height != _keyboard:
		fit_keyboard(height)

func fit_keyboard(physical_height: int) -> void:
	var height := maxi(0, physical_height)
	if height == 0:
		if _keyboard > 0:
			collapse()
		_keyboard = 0
		return
	if not _editor.has_focus():
		return
	expand_editor()
	if not expanded:
		return
	_keyboard = height
	var screen := get_window().get_screen_transform()
	# 输入法会唤起横屏三键导航栏，左右翻转时按钮也必须可点。
	var side := ceili(48.0 * DisplayServer.screen_get_dpi() / (160 * screen.get_scale().x))
	side = clampi(side, _normal_margin, int(get_viewport().get_visible_rect().size.x * 0.12))
	_margins.add_theme_constant_override("margin_left", side)
	_margins.add_theme_constant_override("margin_right", side)
	var area := (get_parent() as Control).get_global_rect()
	var edge := (screen.affine_inverse() * Vector2(0, get_window().size.y - height)).y
	_spacer.custom_minimum_size.y = clampf(area.end.y - edge, 0, maxf(0, area.size.y - 200))
	_spacer.show()
	_follow_caret()
