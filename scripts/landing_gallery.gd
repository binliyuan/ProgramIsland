extends Control

signal chapter_chosen(index: int)
signal preview_changed(opened: bool)

const Catalog := preload("res://scripts/ice_chapter.gd")
const Copy := preload("res://scripts/landing_text.gd")
const UI := preload("res://scripts/sprout_ui.gd")
const Art := preload("res://scripts/journey_art.gd")
const RouteGesture := preload("res://scripts/route_gesture.gd")

var ui: UI
var language := 0
var active_slide := 0
var selected := -1
var auto_enabled := true
var autoplay := Timer.new()
var card: Panel
var preview: Control
var dim := ColorRect.new()
var cover: TextureRect
var large_cover: TextureRect
var previous_cover: TextureRect
var transition: Tween
var caption: Label
var badge: Label
var title: Label
var subject: Label
var detail_heading: Label
var detail_title: Label
var detail_intro: Label
var choose: Button
var open: Button
var pause: Button
var pause_icon: UI.Ornament
var dots: Array[UI.Ornament] = []
var _swipe: RouteGesture
var _close: Button

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	card = ui.card(self, Rect2(80, 570, 432, 188), UI.NAVY)
	cover = make_cover(card, Rect2(3, 3, 426, 182))
	previous_cover = make_cover(card, Rect2(3, 3, 426, 182))
	previous_cover.hide()
	open = ui.button(card, "ChapterPreview", Rect2(4, 4, 424, 138), show_preview, 16, UI.PAPER, Color("#ffffff12"))
	badge = ui.label(card, Rect2(16, 14, 94, 30), 14, UI.PAPER, true)
	badge.add_theme_stylebox_override("normal", ui.style(Color("#153c56db"), 15, Color("#fff2c392")))
	caption = ui.label(card, Rect2(216, 17, 198, 26), 15, UI.GOLD, true, HORIZONTAL_ALIGNMENT_LEFT)
	title = ui.label(card, Rect2(214, 46, 200, 45), 28, Color.WHITE, true, HORIZONTAL_ALIGNMENT_LEFT)
	subject = ui.label(card, Rect2(216, 94, 166, 32), 17, Color("#dbf7f3"), false, HORIZONTAL_ALIGNMENT_LEFT)
	ui.place(card, UI.Ornament.new("right", UI.GOLD), Rect2(383, 91, 32, 40))
	arrow(card, "Previous", Rect2(7, 141, 44, 42), -1)
	for index in Catalog.CHAPTER_COUNT:
		var dot := ui.button(card, "Page%d" % index, Rect2(52 + index * 20, 143, 20, 38),
			select_slide.bind(index), 14, UI.PAPER, Color("#ffffff22"))
		dots.append(ui.ornament(dot, "dot", Color.WHITE))
	arrow(card, "Next", Rect2(335, 141, 44, 42), 1)
	pause = ui.button(card, "Autoplay", Rect2(380, 141, 44, 42), toggle_auto, 16, UI.PAPER, Color("#ffffff22"))
	pause_icon = ui.ornament(pause, "pause", UI.GOLD)
	build_preview()
	set_process_input(OS.has_feature("android"))
	if OS.has_feature("android"):
		_swipe = RouteGesture.new(self, Vector2(-INF, INF), _cover_at)
		_swipe.tapped.connect(func(_target: Button): show_preview())
		_swipe.released.connect(func(step: int):
			if step != 0:
				select_slide(active_slide + step))
	add_child(autoplay)
	autoplay.wait_time = 6.5
	autoplay.timeout.connect(func():
		var busy := _swipe.active() if _swipe else card.get_global_rect().has_point(get_global_mouse_position())
		if not busy:
			select_slide(active_slide + 1))
	select_slide(0, false)
	autoplay.start()

func _cover_at(point: Vector2) -> Button:
	if card.visible and open.get_global_rect().has_point(get_global_transform_with_canvas() * point):
		return open
	return null

func _input(event: InputEvent) -> void:
	# 只有从封面开始的触摸才切换章节，翻页按钮、关闭按钮和语言菜单仍用原生点击。
	if _swipe.active():
		_swipe.handle(event)
	elif event is InputEventScreenTouch and event.pressed:
		if card.visible and open.get_global_rect().has_point(event.position):
			_swipe.handle(event)
		elif preview.visible and large_cover.get_global_rect().has_point(event.position) and not _close.get_global_rect().has_point(event.position):
			_swipe.handle(event)

func make_cover(parent: Control, bounds: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ui.place(parent, image, bounds)
	return image

func arrow(parent: Control, id: String, bounds: Rect2, direction: int) -> void:
	var item := ui.button(parent, id, bounds, func(): select_slide(active_slide + direction),
		16, Color.WHITE, Color("#ffffff22"))
	ui.ornament(item, "left" if direction < 0 else "right", Color.WHITE)

func build_preview() -> void:
	preview = Control.new()
	preview.name = "Preview"
	ui.place(self, preview, Rect2(0, 0, 1280, 800))
	preview.hide()
	dim.color = Color("#092b47a6")
	preview.add_child(dim)
	dim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			close_preview())
	var sheet := ui.card(preview, Rect2(328, 76, 624, 648))
	large_cover = make_cover(sheet, Rect2(16, 16, 592, 333))
	var close_rect := Rect2(536, 26, 60, 60) if OS.has_feature("android") else Rect2(550, 30, 44, 44)
	_close = ui.button(sheet, "ClosePreview", close_rect, close_preview)
	_close.add_theme_stylebox_override("normal", ui.style(Color("#112e4cbd"), 22))
	_close.add_theme_stylebox_override("hover", ui.style(UI.NAVY, 22))
	ui.ornament(_close, "close", UI.PAPER)
	arrow(preview, "Previous", Rect2(244, 370, 60, 60), -1)
	arrow(preview, "Next", Rect2(976, 370, 60, 60), 1)
	detail_heading = ui.label(sheet, Rect2(22, 366, 580, 32), 17, UI.TEAL, true)
	detail_title = ui.label(sheet, Rect2(22, 405, 580, 50), 31, UI.INK, true)
	detail_intro = ui.label(sheet, Rect2(58, 462, 508, 78), 19, UI.MUTED)
	detail_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choose = ui.primary(sheet, "ChooseChapter", Rect2(132, 560, 360, 56), choose_chapter)

func show_preview() -> void:
	preview.show()
	card.hide()
	autoplay.paused = true
	preview_changed.emit(true)
	choose.grab_focus()

func close_preview() -> void:
	preview.hide()
	card.show()
	preview_changed.emit(false)
	autoplay.paused = not auto_enabled
	autoplay.start()
	open.grab_focus()

func choose_chapter() -> void:
	set_selected(-1 if selected == active_slide else active_slide)
	close_preview()

func set_selected(index: int) -> void:
	selected = index
	auto_enabled = selected < 0
	autoplay.paused = preview.visible or not auto_enabled
	autoplay.start()
	refresh()
	chapter_chosen.emit(selected)

func toggle_auto() -> void:
	auto_enabled = not auto_enabled
	autoplay.paused = not auto_enabled
	autoplay.start()
	refresh()

func select_slide(index: int, animated := true) -> void:
	active_slide = posmod(index, Catalog.CHAPTER_COUNT)
	if transition:
		transition.kill()
		previous_cover.hide()
	if animated and card.visible:
		previous_cover.texture = cover.texture
		previous_cover.material = cover.material.duplicate()
		previous_cover.modulate.a = 1.0
		previous_cover.show()
		transition = create_tween()
		transition.tween_property(previous_cover, "modulate:a", 0.0, 0.35)
		transition.tween_callback(previous_cover.hide)
	Art.illustrate(cover, active_slide, true)
	Art.illustrate(large_cover, active_slide)
	if not autoplay.is_stopped():
		autoplay.start()
	refresh()

func refresh() -> void:
	var count := Catalog.main_level_count(active_slide)
	var heading := "%s   ·   %s" % [words("第 %02d 章") % (active_slide + 1), words("共 %d 关") % count]
	caption.text = heading
	badge.text = words("关卡介绍")
	title.text = Copy.title(active_slide, language)
	subject.text = Copy.subject(active_slide, language)
	title.add_theme_font_size_override("font_size", 19 if language == 2 else 28)
	subject.add_theme_font_size_override("font_size", 14 if language == 2 else 17)
	detail_heading.text = heading + "   ·   " + subject.text
	detail_title.text = title.text
	detail_intro.text = Copy.intro(active_slide, language)
	detail_intro.add_theme_font_size_override("font_size", 17 if language == 2 else 19)
	choose.text = words("取消选择" if selected == active_slide else "选择本章")
	open.tooltip_text = words("查看介绍")
	pause.tooltip_text = words("暂停轮播" if auto_enabled else "自动轮播")
	pause_icon.motif = "pause" if auto_enabled else "play"
	pause_icon.queue_redraw()
	for parent in [card, preview]:
		parent.get_node("Previous").tooltip_text = words("上一章")
		parent.get_node("Next").tooltip_text = words("下一章")
	for index in dots.size():
		var item := dots[index]
		item.get_parent().tooltip_text = Copy.title(index, language)
		item.motif = "active" if index == active_slide else "dot"
		item.tint = UI.GOLD if index == active_slide else Color("#dceaf1ad")
		item.queue_redraw()

func words(key: String) -> String:
	return Copy.word(key, language)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	match event.keycode:
		KEY_LEFT, KEY_RIGHT:
			select_slide(active_slide + (1 if event.keycode == KEY_RIGHT else -1))
		KEY_ESCAPE:
			if not preview.visible:
				return
			close_preview()
		_:
			return
	get_viewport().set_input_as_handled()
