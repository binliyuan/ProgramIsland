extends ColorRect

signal edit_requested
signal next_requested
signal guide_requested
signal answer_requested
signal video_requested

const PORTRAIT = preload("res://assets/characters/blue-fin-explorer.webp")
const STRIP_SHADER = preload("res://scripts/result_banner.gdshader")
var layout: Control
var knowledge_panel: PanelContainer
var knowledge_toggle: Button
var primary_action: Button

func show_result(success: bool, detail: String, metrics: Array[String], topic: String, next_caption: String, stars := 0, score := "", has_video := false) -> void:
	color = Color("#060915b8")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout = Control.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	resized.connect(place_layout)
	place_layout()

	var strip := ColorRect.new()
	layout.add_child(strip)
	strip.position = Vector2(0, 177)
	strip.size = Vector2(1280, 336)
	var treatment := ShaderMaterial.new()
	treatment.shader = STRIP_SHADER
	treatment.set_shader_parameter("win", success)
	strip.material = treatment

	var title := text_at("成功" if success else "失败", Rect2(0, 93, 1280, 80), 56, Color("#fff7e3"))
	title.add_theme_color_override("font_outline_color", Color("#c07024") if success else Color("#325dba"))
	title.add_theme_constant_override("outline_size", 13)

	if not success:
		var portrait_frame := Panel.new()
		portrait_frame.add_theme_stylebox_override("panel", title_style(Color("#375a8b"), Color("#ffd3b4"), 20))
		layout.add_child(portrait_frame)
		portrait_frame.position = Vector2(229, 225)
		portrait_frame.size = Vector2(207, 245)
	var art := TextureRect.new()
	art.texture = PORTRAIT
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(art)
	art.position = Vector2(231, 212)
	art.size = Vector2(220, 253)
	if not success:
		art.modulate = Color("#cad9ff")
		art.position = Vector2(236, 232)
		art.size = Vector2(192, 230)
		var reason := text_at(detail, Rect2(174, 466, 312, 34), 15, Color("#ffe2d9"), Color("#973b40"))
		reason.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		reason.tooltip_text = detail

	var meter_x := 544
	for index in 3:
		if OS.has_feature("web"):
			var bolt_shape := Polygon2D.new()
			bolt_shape.polygon = PackedVector2Array([
				Vector2(25, 0), Vector2(3, 39), Vector2(20, 39),
				Vector2(12, 68), Vector2(44, 29), Vector2(26, 29), Vector2(36, 0)
			])
			bolt_shape.position = Vector2(meter_x + index * 83 + 9, 263)
			bolt_shape.color = Color("#ffd16c") if success and index < stars else Color("#8492c8")
			layout.add_child(bolt_shape)
			continue
		var bolt := text_at("ϟ", Rect2(meter_x + index * 83, 248, 65, 101), 77,
			Color("#ffd16c") if success and index < stars else Color("#3c4676"))
		bolt.add_theme_constant_override("outline_size", 7)
		bolt.add_theme_color_override("font_outline_color", Color("#cd7330") if success and index < stars else Color("#8492c8"))
	for index in metrics.size():
		var fill := Color("#258e81") if success else Color("#bd5054")
		text_at(metrics[index], Rect2(510 + index * 107, 367, 99, 35), 15, Color.WHITE, fill)
	if not success:
		text_at("失败了不要气馁，可以再尝试尝试，或者寻求他人帮助哦～",
			Rect2(423, 440, 533, 39), 17, Color.WHITE)
	else:
		# 三星评价：达成 1/2/3 星
		for index in 3:
			var lit := index < stars
			var icon := text_at("★" if lit else "☆",
				Rect2(546 + index * 62, 438, 58, 48), 40,
				Color("#ffd96b") if lit else Color("#6b7ba8"))
			icon.add_theme_constant_override("outline_size", 5)
			icon.add_theme_color_override("font_outline_color",
				Color("#b47714") if lit else Color("#3a4468"))
		text_at(score, Rect2(526, 482, 257, 26), 17, Color("#ffe69d"))
	primary_action = result_button("修改我的答案", Rect2(459 if success else 555, 548, 170, 54), Color("#4285e9"), edit_requested.emit)
	if success:
		primary_action = result_button(next_caption, Rect2(675, 548, 145, 54), Color("#e49a42"), next_requested.emit)
	build_knowledge(topic, has_video)

func place_layout() -> void:
	var ratio := minf(size.x / 1280.0, size.y / 720.0)
	layout.scale = Vector2.ONE * ratio
	layout.position = (size - Vector2(1280, 720) * ratio) * 0.5

func title_style(fill: Color, border := Color.TRANSPARENT, radius := 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(2 if border.a > 0.0 else 0)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 7)
	return style

func text_at(caption: String, bounds: Rect2, font_size: int, color: Color, fill := Color.TRANSPARENT) -> Label:
	var item := Label.new()
	item.text = caption
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", font_size)
	if fill.a > 0.0:
		item.add_theme_stylebox_override("normal", title_style(fill))
	layout.add_child(item)
	item.position = bounds.position
	item.size = bounds.size
	return item

func result_button(caption: String, bounds: Rect2, fill: Color, handler: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "pressed", "hover", "focus"]:
		var shade := fill.lightened(0.12) if state == "hover" else fill
		item.add_theme_stylebox_override(state, title_style(shade, Color("#fff0dd"), 22))
	layout.add_child(item)
	item.position = bounds.position
	item.size = bounds.size
	item.pressed.connect(handler)
	return item

func build_knowledge(topic: String, has_video: bool) -> void:
	knowledge_panel = PanelContainer.new()
	knowledge_panel.add_theme_stylebox_override("panel", title_style(Color("#fff4d4"), Color("#dba449")))
	layout.add_child(knowledge_panel)
	knowledge_panel.position = Vector2(979, 154)
	knowledge_panel.size = Vector2(294, 372)
	knowledge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading := text_at("知识拓展", Rect2(994, 161, 130, 42), 23, Color("#78481f"))
	var topic_label := text_at("本关知识点", Rect2(999, 311, 139, 31), 17, Color("#563c28"))
	var video := result_button("教学视频" if has_video else "本关提示", Rect2(995, 227, 130, 68), Color("#4c8cc7"), video_requested.emit)
	var answer := result_button("参考答案", Rect2(1129, 227, 130, 68), Color("#4c8cc7"), answer_requested.emit)
	var guide := result_button(topic, Rect2(998, 349, 256, 43), Color("#8b7660"), guide_requested.emit)
	guide.clip_text = true
	guide.tooltip_text = topic
	var entries: Array[Control] = [knowledge_panel, heading, topic_label, video, answer, guide]
	knowledge_toggle = result_button("收起 ›", Rect2(1164, 160, 99, 44), Color("#b67339"), func():
		var expanded := not knowledge_panel.visible
		for entry in entries:
			entry.visible = expanded
		knowledge_toggle.text = "收起 ›" if expanded else "‹ 知识拓展"
	)
