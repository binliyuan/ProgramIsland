extends Control

signal adventure_requested(destination: int)

const BRAND := "小芽编程岛"
const BACKGROUND := preload("res://assets/sprout/sky-garden.png")
const LOGO := preload("res://assets/sprout/wordmark.png")
const Profiles := preload("res://scripts/player_profiles.gd")
const Gallery := preload("res://scripts/landing_gallery.gd")
const Copy := preload("res://scripts/landing_text.gd")
const UI := preload("res://scripts/sprout_ui.gd")
const MusicButton := preload("res://scripts/music_button.gd")
const SpiritGuide := preload("res://scripts/spirit_guide.gd")
const LANGUAGES := ["简体中文", "繁體中文", "English"]

var profiles: Profiles
var ui := UI.new()
var content := Control.new()
var logo := TextureRect.new()
var form: Panel
var nickname: LineEdit
var pin: LineEdit
var reveal: Button
var eye: UI.Ornament
var heading: Label
var hint: Label
var selection: Button
var submit: Button
var switch_mode: Button
var adventure: Button
var gallery := Gallery.new()
var locale_menu := MenuButton.new()
var music_button: MusicButton
var companion: SpiritGuide
var language := 0
var creating := false
var error := ""
var previous_aspect: Window.ContentScaleAspect
var _form_top := 0.0

func _ready() -> void:
	set_process(OS.has_feature("android") and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD))
	set_process_input(OS.has_feature("android"))
	# 首页铺满宽屏。进入课程时恢复项目原有的棋盘视口。
	previous_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var sky := TextureRect.new()
	sky.texture = BACKGROUND
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(sky)
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ui.ornament(self, "pollen")
	ui.place(self, content, Rect2(0, 0, 1280, 800))
	logo.texture = LOGO
	logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	ui.place(content, logo, Rect2(80, 19, 432, 150))
	build_form()
	build_language_menu()
	if music_button:
		content.add_child(music_button)
	gallery.ui = ui
	gallery.preview_changed.connect(func(opened: bool):
		if opened and OS.has_feature("android"):
			_close_keyboard()
		form.visible = not opened
		locale_menu.visible = not opened
		if music_button:
			music_button.visible = not opened
		if companion:
			companion.launcher.visible = not opened
			companion.visible = not opened and companion.prefs.active)
	gallery.chapter_chosen.connect(func(_index: int): refresh_hint())
	ui.place(content, gallery, Rect2(0, 0, 1280, 800))
	if companion:
		companion.add_launcher(content)
		ui.place(content, companion, Rect2(Vector2(632, 604), SpiritGuide.SIZE))
	select_language(language)
	resized.connect(layout)
	layout()

func _exit_tree() -> void:
	get_window().content_scale_aspect = previous_aspect

func layout() -> void:
	var ratio := minf(size.x / 1280, size.y / 800)
	if ratio <= 0:
		return
	content.scale = Vector2.ONE * ratio
	content.position = (size - content.size * ratio) * 0.5
	var area := Rect2(-content.position / ratio, size / ratio)
	locale_menu.position = Vector2(area.end.x - 187, area.position.y + 32)
	if music_button:
		music_button.position = locale_menu.position - Vector2(music_button.size.x + 10, 0)
	if companion:
		companion.launcher.position = locale_menu.position - Vector2(178, 0)
	gallery.dim.position = area.position
	gallery.dim.size = area.size
	if OS.has_feature("android"):
		_layout_android(area)

func _layout_android(area: Rect2) -> void:
	# 为键盘保留同一条输入轴，表单和轮播统一靠左，不挤占画面中央的小芽。
	var gutter := clampf(area.size.x * 0.045, 32.0, 100.0)
	var column_scale := minf((area.size.x * 0.41 - gutter) / form.size.x,
		minf((area.size.y - 164.0) / (form.size.y + gallery.card.size.y), 1.3))
	var left := area.position.x + gutter
	var stack_height := (form.size.y + gallery.card.size.y) * column_scale + 18.0
	_form_top = area.position.y + (area.size.y - stack_height + 102.0) * 0.5
	logo.size = Vector2(form.size.x * column_scale, minf(142, _form_top - area.position.y - 20))
	logo.position = Vector2(left, _form_top - logo.size.y - 8)
	form.scale = Vector2.ONE * column_scale
	form.position = Vector2(left, _form_top)
	gallery.card.scale = form.scale
	gallery.card.position = Vector2(left, _form_top + form.size.y * column_scale + 18)
	var toolbar_scale := 1.24
	locale_menu.scale = Vector2.ONE * toolbar_scale
	locale_menu.position = area.position + Vector2(area.size.x - 32.0 - locale_menu.size.x * toolbar_scale, 28)
	if music_button:
		music_button.scale = locale_menu.scale
		music_button.position = locale_menu.position - Vector2((music_button.size.x + 10) * toolbar_scale, 0)
	if companion:
		companion.launcher.scale = locale_menu.scale
		companion.launcher.position = locale_menu.position - Vector2(178 * toolbar_scale, 0)
		companion.scale = Vector2.ONE * minf(1.25, (area.size.x - gutter * 2 - logo.size.x - 28) / SpiritGuide.SIZE.x)
		companion.position = area.end - Vector2(gutter, 32) - SpiritGuide.SIZE * companion.scale

func _process(_delta: float) -> void:
	# Android 在键盘动画期间报告物理像素。直接换算到表单父节点，包含屏幕缩放和安全区。
	var edit := get_viewport().gui_get_focus_owner()
	if edit != nickname and edit != pin:
		# 按钮按下到松开之间保持热区，避免收键盘时漏掉本次点击。
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			form.position.y = _form_top
		return
	var height := DisplayServer.virtual_keyboard_get_height()
	if height <= 0:
		form.position.y = _form_top
		return
	var edge := Vector2(0, DisplayServer.window_get_size().y - height)
	var to_screen := get_viewport().get_screen_transform() * content.get_global_transform_with_canvas()
	var bottom := (to_screen.affine_inverse() * edge).y
	var field_end := (edit.position.y + edit.size.y + 15) * form.scale.y
	form.position.y = minf(_form_top, bottom - field_end)

func _close_keyboard() -> void:
	if nickname.has_focus() or pin.has_focus():
		get_viewport().gui_release_focus()
		DisplayServer.virtual_keyboard_hide()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not form.get_global_rect().has_point(event.position):
		_close_keyboard()

func build_form() -> void:
	form = ui.card(content, Rect2(80, 190, 432, 354))
	ui.ornament(form, "frame")
	heading = ui.label(form, Rect2(36, 18, 360, 46), 26, UI.INK, true)
	nickname = field("Nickname", 81, "person")
	nickname.max_length = 12
	nickname.text = profiles.last_nickname()
	nickname.text_submitted.connect(func(_value: String):
		pin.grab_focus()
		if OS.has_feature("android"):
			pin.edit.call_deferred())
	pin = field("Pin", 145, "lock")
	pin.max_length = 4
	pin.secret = true
	pin.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	pin.text_submitted.connect(func(_value: String): authenticate())
	reveal = ui.button(form, "RevealPin", Rect2(345, 148, 46, 44), toggle_pin)
	eye = ui.ornament(reveal, "hidden")
	hint = ui.label(form, Rect2(22, 198, 388, 33), 15, UI.MUTED)
	selection = ui.button(form, "ClearChapter", Rect2(32, 198, 368, 33), clear_chapter, 15)
	submit = ui.primary(form, "SignIn", Rect2(38, 237, 356, 56), authenticate)
	switch_mode = ui.button(form, "ChangeMode", Rect2(40, 298, 168, 36), toggle_mode)
	adventure = ui.button(form, "Guest", Rect2(224, 298, 168, 36), enter_guest, 17, UI.MUTED)
	if OS.has_feature("android"):
		for edit in [nickname, pin]:
			edit.add_theme_font_size_override("font_size", 22)
		for action in [switch_mode, adventure]:
			action.size.y = 44
			action.add_theme_font_size_override("font_size", 20)
		reveal.position = Vector2(335, 145)
		reveal.size = Vector2(58, 50)
		hint.add_theme_font_size_override("font_size", 18)

func field(id: String, y: int, icon: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.name = id
	edit.add_theme_font_override("font", ui.regular)
	edit.add_theme_font_size_override("font_size", 18)
	edit.add_theme_color_override("font_color", UI.INK)
	edit.add_theme_color_override("font_placeholder_color", Color("#607d7e"))
	edit.add_theme_color_override("caret_color", UI.TEAL)
	edit.add_theme_color_override("selection_color", Color("#6cb7ac"))
	for state in ["normal", "focus"]:
		var box := ui.style(Color("#f3f4ea") if state == "normal" else Color.WHITE, 12,
			Color("#ced8c9") if state == "normal" else UI.TEAL, 1 if state == "normal" else 2)
		box.content_margin_left = 51
		box.content_margin_right = 51 if id == "Pin" else 12
		edit.add_theme_stylebox_override(state, box)
	ui.place(form, edit, Rect2(38, y, 356, 50))
	ui.place(form, UI.Ornament.new(icon), Rect2(42, y, 44, 50))
	edit.text_changed.connect(func(_value: String):
		error = ""
		refresh_hint())
	return edit

func toggle_pin() -> void:
	pin.secret = not pin.secret
	eye.motif = "hidden" if pin.secret else "eye"
	eye.queue_redraw()
	reveal.tooltip_text = words("显示口令" if pin.secret else "隐藏口令")

func toggle_mode() -> void:
	creating = not creating
	error = ""
	if not pin.secret:
		toggle_pin()
	pin.clear()
	if creating and nickname.text == profiles.last_nickname():
		nickname.clear()
	elif not creating and nickname.text.is_empty():
		nickname.text = profiles.last_nickname()
	refresh_form()
	nickname.grab_focus()

func authenticate() -> void:
	error = profiles.register(nickname.text, pin.text) if creating else profiles.login(nickname.text, pin.text)
	if not error.is_empty():
		refresh_hint()
		return
	pin.clear()
	adventure_requested.emit(gallery.selected)

func enter_guest() -> void:
	pin.clear()
	adventure_requested.emit(gallery.selected)

func clear_chapter() -> void:
	gallery.set_selected(-1)

func refresh_hint() -> void:
	var chosen := gallery.selected
	selection.visible = chosen >= 0 and error.is_empty()
	hint.visible = not selection.visible
	if selection.visible:
		selection.text = "%s  ·  %s    ×" % [words("已选"), Copy.title(chosen, language)]
		selection.tooltip_text = words("取消选择")
	hint.text = words(error if not error.is_empty() else ("想一个昵称，不用真实姓名" if creating else "进度保存在本机"))
	hint.add_theme_color_override("font_color", UI.MUTED if error.is_empty() else Color("#ad3d2e"))

func refresh_form() -> void:
	heading.text = words("创建档案" if creating else "本机登录")
	heading.add_theme_font_size_override("font_size", 23 if language == 2 else 26)
	nickname.placeholder_text = words("冒险家昵称")
	pin.placeholder_text = words("4 位数字口令")
	reveal.tooltip_text = words("显示口令" if pin.secret else "隐藏口令")
	submit.text = words("创建并出发" if creating else "开始冒险")
	switch_mode.text = words("已有档案" if creating else "创建档案")
	adventure.text = words("游客进入")
	if companion:
		companion.configure(["profile" if creating else "welcome"], [nickname if creating else adventure], language)
	refresh_hint()

func build_language_menu() -> void:
	locale_menu.name = "Language"
	locale_menu.flat = false
	locale_menu.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	locale_menu.add_theme_font_override("font", ui.regular)
	locale_menu.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed"]:
		locale_menu.add_theme_stylebox_override(state, ui.style(
			Color("#113e59c4") if state == "normal" else UI.NAVY, 23, Color("#fff3cac9")))
	locale_menu.add_theme_color_override("font_color", Color.WHITE)
	ui.place(content, locale_menu, Rect2(1093, 32, 150, 45))
	if OS.has_feature("android"):
		locale_menu.get_popup().add_theme_font_size_override("font_size", 22)
		locale_menu.get_popup().add_theme_constant_override("v_separation", 20)
	ui.place(locale_menu, UI.Ornament.new("globe", UI.PAPER), Rect2(9, 2, 30, 40))
	ui.place(locale_menu, UI.Ornament.new("down", UI.PAPER), Rect2(113, 2, 30, 40))
	for caption in LANGUAGES:
		locale_menu.get_popup().add_item(caption)
	locale_menu.get_popup().id_pressed.connect(select_language)

func select_language(index: int) -> void:
	language = index
	locale_menu.text = LANGUAGES[index]
	if music_button:
		music_button.locale_index = index
	gallery.language = index
	gallery.refresh()
	refresh_form()

func words(key: String) -> String:
	return Copy.word(key, language)
