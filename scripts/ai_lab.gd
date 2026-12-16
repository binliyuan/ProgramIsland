extends ColorRect

## 通过验证后，只有点击「应用模型」才向关卡提交分数。关闭窗口不影响已保存的模型。
signal trained(accuracy: int)

const Training = preload("res://scripts/ai/training.gd")
const Canvas = preload("res://scripts/ai/sample_canvas.gd")
const DESIGN := Vector2(1040, 656)
const INK := Color("173d49")
const MUTED := Color("536e78")
const MINT := Color("e9f5f2")
const TEAL := Color("146f61")
const AMBER := Color("ffca67")
const STAGES := ["样本标注", "参数调优", "训练验证"]

var config: Dictionary
var annotations: Array
var rate: int
var batch: int
var result: Dictionary
var canvas: Canvas
var _sheet: Panel
var _stage_panel: Panel
var _heading: Label
var _page: Label
var _prev: Button
var _next: Button
var _undo: Button
var _reset: Button
var _guide: Button
var _tabs: Array[Label] = []
var _categories: Array[Button] = []
var _footer: Label
var _back: Button
var _advance: Button
var _step := 0
var _training := false
var _model: String

func setup(level: Dictionary) -> void:
	config = level.ai_config
	annotations = config.initial.duplicate(true)
	rate = config.rate
	batch = config.batch
	_model = level.model_name
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("082238cb")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet = _panel(self, Rect2(Vector2.ZERO, DESIGN), INK, 24)
	_text(_sheet, Rect2(26, 12, 300, 35), "AI 实验室", 24, Color.WHITE)
	_text(_sheet, Rect2(27, 45, 312, 25), "%s   /   %s" % [level.name, _model], 15, Color("bde2df"))
	for i in STAGES.size():
		var tab := _text(_sheet, Rect2(345 + 174 * i, 19, 160, 44), "%02d   %s" % [i + 1, STAGES[i]], 16, Color.WHITE)
		tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tabs.append(tab)
	var close := _button(_sheet, Rect2(924, 20, 92, 42), "关闭", queue_free, Color("315660"), Color.WHITE)
	close.tooltip_text = "退出本次训练（Esc）"
	var card := _panel(_sheet, Rect2(22, 84, 610, 462), Color.WHITE, 17)
	_heading = _text(card, Rect2(17, 10, 299, 36), "", 18)
	_prev = _button(card, Rect2(335, 11, 80, 34), "上一张", _show_page.bind(-1))
	_page = _text(card, Rect2(416, 11, 96, 34), "", 16)
	_page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = _button(card, Rect2(513, 11, 80, 34), "下一张", _show_page.bind(1))
	canvas = Canvas.new()
	card.add_child(canvas)
	canvas.position = Vector2(17, 57)
	canvas.setup(config, annotations)
	canvas.changed.connect(_refresh_counts)
	_guide = _button(card, Rect2(17, 399, 154, 42), "", _toggle_guide)
	_undo = _button(card, Rect2(370, 399, 102, 42), "撤销一框", canvas.undo)
	_reset = _button(card, Rect2(481, 399, 112, 42), "重置本图", canvas.reset_page)
	_stage_panel = _panel(_sheet, Rect2(648, 84, 370, 462), Color.WHITE, 17)
	_text(_sheet, Rect2(28, 557, 586, 30), "本地教学模拟    /    验证准确率达到 %d%% 即可应用" % Training.THRESHOLD, 15, Color("a4d8cb"))
	_footer = _text(_sheet, Rect2(28, 583, 604, 53), "", 17, Color.WHITE)
	_back = _button(_sheet, Rect2(648, 575, 161, 52), "", _go_back, Color("315965"), Color.WHITE)
	_advance = _button(_sheet, Rect2(821, 575, 197, 52), "", _go_next, AMBER)
	resized.connect(_fit)
	_fit()
	_render_stage(0)
	_advance.grab_focus()

func _fit() -> void:
	var zoom := minf(1.2, minf((size.x - 22) / DESIGN.x, (size.y - 22) / DESIGN.y))
	_sheet.scale = Vector2.ONE * maxf(zoom, 0.01)
	_sheet.position = ((size - DESIGN * _sheet.scale) / 2.0).round()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func _render_stage(step: int) -> void:
	_step = step
	_categories.clear()
	for item in _stage_panel.get_children():
		_stage_panel.remove_child(item)
		item.queue_free()
	for i in _tabs.size():
		var tab := _tabs[i]
		tab.add_theme_color_override("font_color", INK if step == i else Color("c3dedf"))
		tab.add_theme_stylebox_override("normal", _style(AMBER if step == i else Color("294e5c"), 11))
	canvas.editable = step == 0 and config.annotate
	canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS if canvas.editable else Control.CURSOR_ARROW
	canvas.show_page(canvas.page)
	_undo.visible = canvas.editable
	_reset.visible = canvas.editable
	_guide.visible = canvas.editable
	_back.visible = step > 0
	_back.disabled = false
	_advance.disabled = false
	match step:
		0:
			_annotation_stage()
		1:
			_parameter_stage()
		2:
			_training_stage()
	_refresh_counts()

func _annotation_stage() -> void:
	var title := "选择物体类别" if config.annotate else "查看已标注的样本"
	_text(_stage_panel, Rect2(20, 13, 332, 39), title, 21)
	_text(_stage_panel, Rect2(20, 54, 332, 56), config.lesson, 16, MUTED)
	for i in config.labels.size():
		var box := Rect2(19, 120 + i * 53, 332, 44)
		var category := _button(_stage_panel, box, "", _select.bind(i))
		category.alignment = HORIZONTAL_ALIGNMENT_LEFT
		category.disabled = not config.annotate
		_categories.append(category)
		var dot := _panel(category, Rect2(10, 7, 30, 30), Canvas.COLORS[i], 8)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := _text(dot, Rect2(0, 0, 30, 30), str(i + 1), 16, INK)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_select(canvas.selected)
	_advance.text = "配置参数"
	_footer.text = "拖动框选，每个物体标一次。单击已有的框即可删除。" if config.annotate else "框上的编号对应右边的类别。看完样本后配置参数。"

func _select(index: int) -> void:
	canvas.selected = index
	for i in _categories.size():
		var active: bool = config.annotate and i == index
		var category := _categories[i]
		var fill := TEAL if active else MINT
		_skin(category, fill, Color.WHITE if active else INK)
		category.add_theme_color_override("font_disabled_color", MUTED)
	canvas.queue_redraw()

func _show_page(delta: int) -> void:
	canvas.show_page(canvas.page + delta)
	_refresh_counts()

func _toggle_guide() -> void:
	canvas.guide = not canvas.guide
	canvas.queue_redraw()
	_refresh_counts()

func _refresh_counts() -> void:
	var index := canvas.page
	var marks: Array = annotations[index]
	_heading.text = "%s样本    ·    已标 %d / %d" % [config.scene, marks.size(), config.frames[index].size()]
	_page.text = "%d / %d" % [index + 1, annotations.size()]
	_prev.disabled = index == 0
	_next.disabled = index + 1 >= annotations.size()
	_undo.disabled = marks.is_empty()
	_guide.text = "隐藏轮廓提示" if canvas.guide else "显示轮廓提示"
	for i in _categories.size():
		var name_of_kind: String = config.labels[i]
		var count := 0
		for mark: Dictionary in marks:
			if mark.kind == name_of_kind:
				count += 1
		_categories[i].text = "　　   %s      ·      %d 个框" % [name_of_kind, count]

func _parameter_stage() -> void:
	_text(_stage_panel, Rect2(20, 13, 332, 39), "调整训练参数", 21)
	_slider(64, true)
	_slider(217, false)
	var help := _text(_stage_panel, Rect2(20, 372, 330, 70), "", 16, TEAL)
	if config.rate_active or config.batch_active:
		var hint := _button(_stage_panel, Rect2(20, 382, 332, 44), "查看本次实验的参考值", func():
			help.text = "可以从学习率 %s、批次大小 %d 开始，
再比较不同组合的结果。" % [str(Training.RATES[config.best_rate]), Training.BATCHES[config.best_batch]]
			help.visible = true
		)
		help.visible = false
		hint.pressed.connect(hint.hide)
		_footer.text = "拖动滑块改变数值。训练后可返回这里再试。"
	else:
		help.text = "本关已预设两项参数。
点击「开始训练」查看验证结果。"
		_footer.text = "这一阶段重点练习识别物体，参数保持预设值。"
	_back.text = "返回标注"
	_advance.text = "开始训练"

func _slider(y: int, learning_rate: bool) -> void:
	var active: bool = config.rate_active if learning_rate else config.batch_active
	var choices: Array = Training.RATES if learning_rate else Training.BATCHES
	var field := "学习率" if learning_rate else "批次大小"
	var note := "每次更新的步幅。太小会学得慢，太大可能反复震荡。" if learning_rate else "一次更新使用的样本数。较大的批次能平滑波动，也会占用更多内存。"
	var title := _text(_stage_panel, Rect2(20, y, 221, 34), field, 18)
	if not active:
		title.text += "    ·    已预设"
	var value := _text(_stage_panel, Rect2(230, y, 116, 34), "", 19, TEAL)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	_stage_panel.add_child(slider)
	slider.name = "LearningRate" if learning_rate else "BatchSize"
	slider.position = Vector2(20, y + 38)
	slider.size = Vector2(329, 31)
	slider.min_value = 0
	slider.max_value = choices.size() - 1
	slider.step = 1
	slider.tick_count = choices.size()
	slider.ticks_on_borders = true
	slider.editable = active
	slider.value = rate if learning_rate else batch
	slider.add_theme_stylebox_override("slider", _style(Color("c9d9dc"), 4, 4))
	slider.add_theme_stylebox_override("grabber_area", _style(TEAL if active else MUTED, 4, 4))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(TEAL, 4, 4))
	value.text = str(choices[int(slider.value)])
	slider.value_changed.connect(func(raw: float):
		var index := int(raw)
		value.text = str(choices[index])
		if learning_rate:
			rate = index
		else:
			batch = index
	)
	_text(_stage_panel, Rect2(20, y + 72, 331, 60), note, 15, MUTED)

func _training_stage() -> void:
	_training = true
	_back.disabled = true
	_advance.disabled = true
	_back.text = "调整参数"
	_advance.text = "验证中"
	_footer.text = "正在对照目标框、类别与训练参数。"
	result = Training.evaluate(config, annotations, rate, batch)
	var title := _text(_stage_panel, Rect2(20, 16, 332, 36), "正在验证   ·   " + _model, 20)
	var score := _text(_stage_panel, Rect2(20, 58, 332, 78), "0%", 51, TEAL)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := _panel(_stage_panel, Rect2(20, 151, 330, 13), MINT, 6)
	var meter := _panel(bar, Rect2(0, 0, 0, 13), TEAL, 6)
	var labels := _text(_stage_panel, Rect2(20, 189, 331, 35), "标注质量", 17)
	var tuning := _text(_stage_panel, Rect2(20, 228, 331, 35), "参数匹配", 17)
	_text(_stage_panel, Rect2(20, 265, 331, 44), "模拟准确率由这两项得分相乘得到。", 15, MUTED)
	var feedback := _panel(_stage_panel, Rect2(18, 318, 334, 122), MINT, 12)
	var message := _text(feedback, Rect2(14, 7, 306, 106), "正在处理 %d 张样本…" % annotations.size(), 16, TEAL)
	var animation := create_tween()
	animation.tween_method(func(fraction: float):
		var percent := roundi(fraction * result.accuracy)
		meter.size.x = 3.3 * percent
		score.text = "%d%%" % percent
		labels.text = "标注质量     %d%%" % roundi(fraction * result.labels)
		tuning.text = "参数匹配     %d%%" % roundi(fraction * result.parameters)
	, 0.0, 1.0, 0.85)
	animation.tween_callback(func():
		_training = false
		_back.disabled = false
		_advance.disabled = false
		_advance.text = "应用模型" if result.passed else "返回标注"
		title.text = "验证通过   ·   " + _model if result.passed else "还差一点   ·   " + _model
		message.text = result.suggestion
		_footer.text = "应用后，抵达终点并调用 %s。" % _model if result.passed else "本次未达标。保留当前标注和参数，可以继续尝试。"
		_advance.grab_focus()
	)

func _go_back() -> void:
	if not _training and _step > 0:
		_render_stage(_step - 1)

func _go_next() -> void:
	if _training:
		return
	if _step < 2:
		_render_stage(_step + 1)
	elif result.passed:
		_advance.disabled = true
		trained.emit(result.accuracy)
		queue_free()
	else:
		_render_stage(0)

func _style(fill: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

func _panel(parent: Control, rect: Rect2, fill: Color, radius: int) -> Panel:
	var panel := Panel.new()
	parent.add_child(panel)
	panel.add_theme_stylebox_override("panel", _style(fill, radius))
	panel.position = rect.position
	panel.size = rect.size
	return panel

func _text(parent: Control, rect: Rect2, words: String, points: int, tint := INK) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = rect.position
	label.size = rect.size
	label.text = words
	return label

func _skin(button: Button, fill: Color, tint: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, tint)
	button.add_theme_color_override("font_disabled_color", Color("859ba1"))
	button.add_theme_stylebox_override("normal", _style(fill, 10))
	button.add_theme_stylebox_override("hover", _style(fill.lerp(TEAL if fill == MINT else Color.WHITE, 0.12), 10))
	button.add_theme_stylebox_override("pressed", _style(fill.darkened(0.10), 10))
	button.add_theme_stylebox_override("disabled", _style(Color("edf3f4"), 10))
	var focus := _style(Color.TRANSPARENT, 10)
	focus.set_border_width_all(2)
	focus.border_color = Color("74cfcb")
	button.add_theme_stylebox_override("focus", focus)

func _button(parent: Control, rect: Rect2, words: String, action: Callable, fill := MINT, tint := INK) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 16)
	_skin(button, fill, tint)
	button.position = rect.position
	button.size = rect.size
	button.text = words
	button.pressed.connect(action)
	return button
