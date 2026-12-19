extends Panel

## 每页有自己的讲解卡和播放器。跨页只保留开关，不把引导写进课程存档。
const UI := preload("res://scripts/sprout_ui.gd")
const Copy := preload("res://scripts/landing_text.gd")
const Lines := preload("res://scripts/guide_lines.gd")
const SIZE := Vector2(552, 120)
const INK := Color("#10324cf7")
const GOLD := Color("#ffdc91")

class Preferences:
	var active := true
	var voice := true
	var mix_audio := AudioServer.get_driver_name() != "Dummy" or OS.has_feature("movie")
	var path: String

	func setup(guest_path: String) -> void:
		path = guest_path + ".guide.cfg"
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK:
			active = cfg.get_value("guide", "active", true)
			voice = cfg.get_value("guide", "voice", true)
		else:
			active = not (FileAccess.file_exists(guest_path) or FileAccess.file_exists(guest_path + ".profiles.cfg"))

	func save() -> void:
		var cfg := ConfigFile.new()
		cfg.set_value("guide", "active", active)
		cfg.set_value("guide", "voice", voice)
		if cfg.save(path) != OK:
			push_warning("引导偏好保存失败，本次设置仍然有效。")

var ui := UI.new()
var prefs: Preferences
var player := AudioStreamPlayer.new()
var launcher: Button
var current := ""
var _steps: Array[String] = []
var _targets: Array[Control] = []
var _index := 0
var _language := 0
var _title: Label
var _body: Label
var _previous: Button
var _next: Button
var _voice: Button
var _replay: Button
var _skip: Button
var _halo := Panel.new()
var _frame: StyleBoxFlat
var _elapsed := 0.0
var _anchor: Control
var _on_route := false

func _init(settings: Preferences) -> void:
	prefs = settings
	name = "SpiritGuide"
	size = SIZE
	hide()
	var box := ui.style(INK, 21, Color("#ffdf9cd9"), 2)
	box.shadow_size = 10
	box.shadow_color = Color("#08213e65")
	box.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("panel", box)
	_frame = ui.style(Color.TRANSPARENT, 18, GOLD, 3)
	_frame.draw_center = false
	_frame.shadow_size = 5
	_frame.shadow_color = Color("#ffba4050")
	_halo.mouse_filter = MOUSE_FILTER_IGNORE
	_halo.add_theme_stylebox_override("panel", _frame)
	_halo.show_behind_parent = true
	add_child(_halo)
	_title = ui.label(self, Rect2(65, 8, 210, 38), 16, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT)
	_body = ui.label(self, Rect2(21, 49, 510, 59), 19, UI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_previous = _action("GuidePrevious", 259, 34, func(): go_to(_index - 1))
	ui.ornament(_previous, "left", GOLD)
	_previous.accessibility_name = "上一步"
	_next = _action("GuideNext", 297, 73, func(): go_to(_index + 1))
	_next.text = "下一步"
	_next.add_theme_stylebox_override("normal", ui.style(Color("#18786f"), 17, Color("#82d6bb")))
	_replay = _action("GuideReplay", 374, 48, replay)
	_voice = _action("GuideVoice", 423, 64, _toggle_voice)
	_skip = _action("GuideSkip", 488, 49, dismiss)
	add_child(player)
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.volume_db = 2.0
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			player.stop())

func _action(id: String, x: int, width: int, action: Callable) -> Button:
	var item := ui.button(self, id, Rect2(x, 9, width, 36), action, 15, UI.PAPER, Color("#ffffff26"))
	item.add_theme_stylebox_override("pressed", ui.style(Color("#26857b"), 15))
	return item

func add_launcher(parent: Control, at := Vector2.ZERO) -> void:
	launcher = ui.button(parent, "GuideToggle", Rect2(at, Vector2(112, 46)), _toggle, 16, UI.PAPER)
	launcher.custom_minimum_size = Vector2(104, 38)
	launcher.size_flags_vertical = SIZE_SHRINK_CENTER
	launcher.add_theme_stylebox_override("normal", ui.style(Color("#113e59e6"), 23, Color("#fff3cac9")))
	launcher.add_theme_stylebox_override("hover", ui.style(Color("#176d73"), 23, GOLD))
	launcher.add_theme_stylebox_override("pressed", ui.style(UI.NAVY, 23, GOLD))
	_refresh()

func configure(steps: Array[String], targets: Array[Control], language := 0) -> void:
	_steps = steps
	_targets = targets
	_language = language
	go_to(0)

func fit_in_lesson(slot: Control) -> void:
	_anchor = slot
	_anchor.custom_minimum_size.y = SIZE.y
	_anchor.visible = visible
	visibility_changed.connect(func():
		if is_instance_valid(_anchor):
			_anchor.visible = visible)

func fit_on_route() -> void:
	# 航线的章名和底部工具之间只留有一行空隙。
	_on_route = true
	position = Vector2(288, 630)
	size = Vector2(880, 72)
	_title.text = "种子精灵"
	_title.position.y = 17
	_body.position = Vector2(148, 6)
	_body.size = Vector2(531, 60)
	_body.add_theme_font_size_override("font_size", 18)
	_replay.position = Vector2(698, 18)
	_voice.position = Vector2(748, 18)
	_skip.position = Vector2(814, 18)

func prompt(key: String) -> void:
	if current != key:
		go_to(_steps.find(key))

func sync_visibility() -> void:
	visible = prefs.active
	_refresh()

func _place() -> void:
	if is_instance_valid(_anchor):
		var area := _anchor.get_global_rect()
		scale = Vector2.ONE * clampf(area.size.x / SIZE.x, 0.5, 1.0)
		global_position = (area.get_center() - SIZE * scale * 0.5).round()
	var target := _targets[_index]
	_halo.visible = is_instance_valid(target) and target.is_visible_in_tree()
	if _halo.visible:
		var bounds := get_global_transform().affine_inverse() * target.get_global_rect()
		_halo.position = bounds.position - Vector2(4, 4)
		_halo.size = bounds.size + Vector2(8, 8)
		_frame.set_corner_radius_all(12 if bounds.size.y > 80 else 22)

func go_to(index: int) -> void:
	if index < 0 or index >= _steps.size():
		return
	_index = index
	current = _steps[index]
	visible = prefs.active
	_refresh()
	if visible:
		_place()
		replay()

func _refresh() -> void:
	if launcher:
		launcher.text = Copy.word("收起引导" if visible else "新手引导", _language)
	if current.is_empty():
		return
	var line: Array = Lines.LINES[current]
	var stage := "  %d/%d" % [_index + 1, _steps.size()] if _steps.size() > 1 else ""
	_title.text = Copy.word("种子精灵", _language) + "  ·  " + Copy.word(line[0], _language) + stage
	_body.text = Copy.word(line[1], _language)
	_body.add_theme_font_size_override("font_size", 16 if _language == 2 else 19)
	_previous.visible = _index > 0
	_next.visible = _index < _steps.size() - 1
	_voice.text = Copy.word("语音开" if prefs.voice else "语音关", _language)
	_voice.tooltip_text = Copy.word("关闭旁白" if prefs.voice else "开启旁白", _language) + " · AI"
	_replay.text = Copy.word("重听", _language)
	_replay.disabled = not prefs.voice
	_replay.modulate.a = 1.0 if prefs.voice else 0.48
	_skip.text = Copy.word("完成" if current == "win" else "跳过", _language)
	_replay.position.x = 329 if _language == 2 else 374
	_replay.size.x = 75 if _language == 2 else 48
	_voice.position.x = 404 if _language == 2 else 423
	_voice.size.x = 84 if _language == 2 else 64
	if _on_route:
		fit_on_route()

func _toggle() -> void:
	if visible:
		dismiss()
	else:
		prefs.active = true
		prefs.save()
		go_to(0)

func dismiss() -> void:
	prefs.active = false
	prefs.save()
	hide()
	_refresh()

func _toggle_voice() -> void:
	prefs.voice = not prefs.voice
	prefs.save()
	_refresh()
	replay()

func replay() -> void:
	player.stop()
	if not prefs.voice or not prefs.mix_audio or not is_visible_in_tree():
		return
	var path := "res://assets/voice/guide/%s.mp3" % current
	if ResourceLoader.exists(path):
		player.stream = load(path)
		player.play()

func _exit_tree() -> void:
	player.stop()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	_place()
	_halo.modulate.a = 0.82 + sin(_elapsed * 4.0) * 0.18
	queue_redraw()

func _draw() -> void:
	# 用和航线精灵一样的金色翅膀、绿芽和弯眼标出说话者。
	if _on_route:
		draw_line(Vector2(686, 13), Vector2(686, 59), Color("#ffe4a744"), 1.0)
	else:
		draw_line(Vector2(20, 49), Vector2(532, 49), Color("#ffe4a744"), 1.0)
	var center := Vector2(36, (36 if _on_route else 29) + sin(_elapsed * 3.0) * 1.5)
	for side in [-1, 1]:
		var wing := center + Vector2(side * 13, -1)
		for i in 3:
			var tip := wing + Vector2(side * (11 - i * 2), -8 + i * 5 + sin(_elapsed * 9) * 2)
			draw_line(wing + Vector2(0, 3), tip, GOLD, 4.5, true)
		draw_line(center + Vector2(0, -11), center + Vector2(side * 7, -16), Color("#9ce27e"), 5, true)
	draw_circle(center, 13, GOLD, true, -1, true)
	draw_circle(center - Vector2(0, 1), 12, UI.PAPER, true, -1, true)
	for side in [-1, 1]:
		draw_arc(center + Vector2(side * 5, 0), 2.2, PI, TAU, 10, UI.NAVY, 1.7, true)
		draw_circle(center + Vector2(side * 8, 3), 2, Color("#ffb088"), true, -1, true)
	if player.playing:
		draw_circle(center + Vector2(0, 3), 1.7 + sin(_elapsed * 17.0) * 0.8, Color("#c26a49"), true, -1, true)
