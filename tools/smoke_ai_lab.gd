extends SceneTree

## 覆盖 900×620 和 1280×800 下的真实鼠标命中、跨页标注、调参、失败重试、应用和关闭。
const Content = preload("res://scripts/ai_content.gd")
const Lab = preload("res://scripts/ai_lab.gd")
var failures := 0
var published: Array[int] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		printerr("训练界面测试失败 ", why)
		failures += 1

func mouse(p: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.global_position = p
	event.pressed = pressed
	root.push_input(event, true)

func click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	mouse(point, true)
	mouse(point, false)

func new_lab(chapter: int, number: int) -> Lab:
	var lab := Lab.new()
	root.add_child(lab)
	lab.trained.connect(func(value: int): published.append(value))
	lab.setup(Content.build(chapter, number))
	return lab

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 620)
	var intro := new_lab(11, 1)
	await process_frame
	check(Rect2(Vector2.ZERO, root.size).encloses(intro._sheet.get_global_rect()), "小窗口超界")
	check(not intro.canvas.editable, "第一关应预先标注")
	click(intro._advance)
	check(intro._step == 1, "配置参数按钮未命中")
	check(not intro._stage_panel.get_node("LearningRate").editable, "标注章节应锁定学习率")
	click(intro._advance)
	await create_timer(1.1).timeout
	check(not intro._training and intro.result.passed, "第一关训练应该达标")
	click(intro._advance)
	await process_frame
	check(not is_instance_valid(intro) and published == [100], "首次应用未写入满分或未关闭")
	var example := new_lab(12, 6)
	await process_frame
	click(example._advance)
	var batch_slider: HSlider = example._stage_panel.get_node("BatchSize")
	check(batch_slider.editable and not example._stage_panel.get_node("LearningRate").editable, "第二小节只调批次")
	example.queue_free()
	await process_frame
	check(published == [100], "关闭不应覆盖已有的模型")
	var lab := new_lab(13, 20)
	await process_frame
	check(lab.annotations.size() == 3 and lab._categories.size() == 6, "多页、多类别")
	click(lab._guide)
	check(lab.canvas.guide, "轮廓提示")
	for page in lab.config.frames.size():
		check(lab.canvas.page == page, "图片切换")
		var transform := lab.canvas.get_global_transform()
		for target: Dictionary in lab.config.frames[page]:
			var index: int = lab.config.labels.find(target.kind)
			click(lab._categories[index])
			var rect: Rect2 = target.rect
			# 故意从右下向左上拖动，验证缩放和反向拖动。
			mouse(transform * rect.end, true)
			mouse(transform * rect.position, false)
		check(lab.annotations[page].size() == lab.config.frames[page].size(), "框选数量")
		if page + 1 < lab.annotations.size():
			click(lab._next)
	click(lab._advance)
	click(lab._advance)
	await create_timer(1.1).timeout
	check(not lab.result.passed and lab.result.labels == 100, "初始参数应不合格，但标注满分")
	check(published == [100], "不合格的分数不应提交")
	click(lab._back)
	check(lab._step == 1, "失败后调整参数")
	lab._stage_panel.get_node("LearningRate").value = lab.config.best_rate
	lab._stage_panel.get_node("BatchSize").value = lab.config.best_batch
	root.size = Vector2i(1280, 800)
	await process_frame
	check(Rect2(Vector2.ZERO, root.size).encloses(lab._sheet.get_global_rect()), "放大窗口超界")
	click(lab._advance)
	await create_timer(1.1).timeout
	check(lab.result.passed and lab.result.accuracy == 100, "保留标注并重试")
	click(lab._advance)
	await process_frame
	check(not is_instance_valid(lab) and published == [100, 100], "完整训练未提交或窗口未关闭")
	print("训练室界面交互，失败 %d" % failures)
	quit(1 if failures > 0 else 0)
