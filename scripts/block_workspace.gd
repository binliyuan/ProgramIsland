extends Control

signal block_reordered(from_index: int, to_index: int)
signal block_inserted(command: String, index: int)
signal item_activated(index: int)
signal movement_selected(index: int, command: String)
signal delete_requested

const GRID := Color("#e3e7f1")
const START := Vector2(28, 48)
const BLOCK_WIDTH := 210.0
const BLOCK_HEIGHT := 40.0

var captions: Array[String] = []
var levels: Array[int] = []
var selected := -1
var zoom := 1.0
var scroll_y := 0.0
var locked := false
var android := OS.has_feature("android")
var _scroll_touch := -1
var _touch_y := 0.0
var _scrolling := false

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	resized.connect(_clamp_scroll)
	visibility_changed.connect(_end_scroll)
	get_window().focus_exited.connect(_end_scroll)

func _end_scroll() -> void:
	_scroll_touch = -1
	_scrolling = false

func _scroll_limit() -> float:
	return maxf(0, START.y + (captions.size() + 1) * BLOCK_HEIGHT * zoom + 24 - size.y)

func _clamp_scroll() -> void:
	scroll_y = clampf(scroll_y, 0, _scroll_limit())
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#f8f9fc"))
	for x in range(0, int(size.x), 24):
		draw_line(Vector2(x, 0), Vector2(x, size.y), GRID)
	for y in range(0, int(size.y), 24):
		draw_line(Vector2(0, y), Vector2(size.x, y), GRID)
	draw_block(Rect2(START - Vector2(0, scroll_y), Vector2(145, BLOCK_HEIGHT) * zoom),
		"当  ▶  被点击", Color("#d78051"), false)
	for index in captions.size():
		var bounds := block_rect(index)
		if bounds.end.y < 0 or bounds.position.y > size.y:
			continue
		var text := captions[index]
		var fill := _color_for(text)
		if levels[index] > 0:
			draw_line(bounds.position - Vector2(6, 0), bounds.position + Vector2(-6, bounds.size.y),
				fill.lightened(0.46), 3)
		if is_movement(text):
			var direction := "前进" if text.contains("前进") else ("左转" if text.contains("左转") else "右转")
			draw_block(bounds, "Coder", fill, index == selected)
			var ratio := bounds.size.x / BLOCK_WIDTH
			var offset := bounds.position + Vector2(0, BLOCK_HEIGHT * (zoom - ratio) * 0.5)
			draw_chip(Rect2(offset + Vector2(61, 7) * ratio, Vector2(62, 26) * ratio),
				direction + (" ▼" if OS.has_feature("web") else " ▾"), fill.darkened(0.12), ratio)
			if direction == "前进":
				var amount := text.get_slice("前进 ", 1).get_slice(" ", 0)
				draw_chip(Rect2(offset + Vector2(133, 7) * ratio, Vector2(33, 26) * ratio),
					amount, fill.darkened(0.34), ratio)
				draw_string(get_theme_default_font(), offset + Vector2(174, 25) * ratio,
					"步", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * ratio), Color.WHITE)
		else:
			draw_block(bounds, text, fill, index == selected)
	var limit := _scroll_limit()
	if limit > 0:
		var thumb := maxf(16, size.y * size.y / (limit + size.y))
		var top := scroll_y / limit * (size.y - thumb)
		draw_rect(Rect2(size.x - 6, top, 4, thumb), Color("#7381ac"))

func _color_for(text: String) -> Color:
	if text.begins_with("待填积木"):
		return Color("#ac5c19")
	if text.begins_with("如果") or text.begins_with("否则") or text.begins_with("当 ") or text.begins_with("重复") or text.begins_with("循环") or text.begins_with("依次"):
		return Color("#7152ae")
	if text.begins_with("定义") or text.begins_with("返回") or text.begins_with("调用"):
		return Color("#a43d82")
	if text.begins_with("将 ") or text.begins_with("向 ") or text.begins_with("移除"):
		return Color("#126988")
	if "雪橇" in text or "企鹅" in text or "晶体" in text or "裂缝" in text:
		return Color("#147b72")
	return Color("#5065e5")

func draw_block(bounds: Rect2, caption: String, fill: Color, highlighted: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(8)
	style.border_color = Color("#ffda68") if highlighted else fill.darkened(0.18)
	style.set_border_width_all(3 if highlighted else 1)
	draw_style_box(style, bounds)
	var notch := Rect2(bounds.position + Vector2(11 * zoom, bounds.size.y - 5 * zoom), Vector2(20, 9) * zoom)
	draw_style_box(style, notch)
	var font := get_theme_default_font()
	var ratio := minf(zoom, bounds.size.x / BLOCK_WIDTH) if caption == "Coder" else zoom
	var text_width := bounds.size.x - 20 * ratio
	var point_size := maxi(9, int(15 * ratio))
	var origin := bounds.position + Vector2(10 * ratio, bounds.size.y * 0.5)
	if font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x <= text_width:
		draw_string(font, origin + Vector2(0, point_size * 0.34), caption,
			HORIZONTAL_ALIGNMENT_LEFT, text_width, point_size, Color.WHITE)
	else:
		# 长表达式换行，完整内容也能悬停查看。
		var small := maxi(9, int(12 * ratio))
		draw_multiline_string(font, origin - Vector2(0, small * 0.36), caption,
			HORIZONTAL_ALIGNMENT_LEFT, text_width, small, 2, Color.WHITE,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)

func draw_chip(bounds: Rect2, caption: String, fill: Color, ratio: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(7)
	draw_style_box(style, bounds)
	draw_string(get_theme_default_font(), bounds.position + Vector2(0, 18) * ratio, caption,
		HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, maxi(9, int(14 * ratio)), Color.WHITE)

func is_movement(caption: String) -> bool:
	return caption.begins_with("Coder   前进") or caption in ["Coder   左转", "Coder   右转"]

func show_movement_picker(index: int) -> void:
	var choices := PopupMenu.new()
	if android:
		choices.add_theme_font_size_override("font_size", 23)
		choices.add_theme_constant_override("v_separation", 20)
		choices.add_theme_constant_override("item_start_padding", 24)
		choices.add_theme_constant_override("item_end_padding", 24)
	for command in ["前进", "左转", "右转"]:
		choices.add_item(command)
	choices.id_pressed.connect(func(choice: int): movement_selected.emit(index, choices.get_item_text(choice)))
	choices.popup_hide.connect(choices.queue_free)
	add_child(choices)
	var bounds := block_rect(index)
	var anchor := bounds.position + Vector2(bounds.size.x * 61 / BLOCK_WIDTH, bounds.size.y)
	choices.popup(Rect2i(Vector2i(get_screen_transform() * anchor), Vector2i.ZERO))

func block_rect(index: int) -> Rect2:
	var indent := minf(START.x + levels[index] * 17 * zoom, maxf(10, size.x - BLOCK_WIDTH - 8))
	var available := maxf(1, size.x - indent - 10)
	var width := BLOCK_WIDTH * zoom
	if not is_movement(captions[index]):
		var text_width := get_theme_default_font().get_string_size(captions[index], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * zoom)).x
		width = maxf(width, text_width + 24 * zoom)
	return Rect2(indent, START.y + (index + 1) * BLOCK_HEIGHT * zoom - scroll_y,
		minf(available, width), BLOCK_HEIGHT * zoom)

func add_item(caption: String, indent: int) -> void:
	captions.append(caption)
	levels.append(indent)
	queue_redraw()

func clear() -> void:
	_end_scroll()
	captions.clear()
	levels.clear()
	selected = -1
	# 主界面刷新时先 clear 再逐项填入，等本轮填充完毕再限制滚动范围。
	_clamp_scroll.call_deferred()
	queue_redraw()

func get_item_text(index: int) -> String:
	return captions[index]

func select(index: int) -> void:
	selected = index if index >= 0 and index < captions.size() else -1
	if selected >= 0:
		var bounds := block_rect(selected)
		if bounds.end.y > size.y - 8:
			scroll_y += bounds.end.y - size.y + 8
		elif bounds.position.y < 8:
			scroll_y += bounds.position.y - 8
		_clamp_scroll()
	queue_redraw()

func get_selected_items() -> PackedInt32Array:
	return PackedInt32Array([selected]) if selected >= 0 else PackedInt32Array()

func set_zoom(ratio: float) -> void:
	zoom = clampf(ratio, 0.5, 2.0)
	scroll_y = 0.0
	select(selected)

func item_at(point: Vector2) -> int:
	var index := floori((point.y + scroll_y - START.y) / (BLOCK_HEIGHT * zoom)) - 1
	if index >= 0 and index < captions.size() and block_rect(index).has_point(point):
		return index
	return -1

func _get_tooltip(at_position: Vector2) -> String:
	var index := item_at(at_position)
	return captions[index] if index >= 0 else ""

func _gui_input(event: InputEvent) -> void:
	# 只有从空白处起手才滚动。落在积木上的手势仍由 Godot 的拖放系统处理。
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if event.index == _scroll_touch:
				if not _scrolling and not event.canceled and not locked:
					select(-1)
				_end_scroll()
				accept_event()
		elif _scroll_touch < 0 and _scroll_limit() > 0 and item_at(event.position) < 0:
			_scroll_touch = event.index
			_touch_y = event.position.y
			accept_event()
	elif event is InputEventScreenDrag and event.index == _scroll_touch:
		var delta_y: float = _touch_y - event.position.y
		if _scrolling or absf(delta_y) >= 6.0:
			_scrolling = true
			_touch_y = event.position.y
			scroll_y += delta_y
			_clamp_scroll()
		accept_event()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			scroll_y += 35 * direction
			_clamp_scroll()
			accept_event()
		elif not locked and event.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			var index := item_at(event.position)
			# 触摸会合成鼠标按下，等手指抬起再决定是否清除选中项。
			if event.device == InputEvent.DEVICE_ID_EMULATION and index < 0 and _scroll_limit() > 0:
				accept_event()
				return
			select(index)
			if index >= 0 and is_movement(captions[index]):
				var bounds := block_rect(index)
				var local_x: float = (event.position.x - bounds.position.x) * BLOCK_WIDTH / bounds.size.x
				var direction := Vector2(55, 128) if android else Vector2(61, 123)
				var amount := Vector2(128, 178) if android else Vector2(133, 167)
				if local_x >= direction.x and local_x < direction.y:
					show_movement_picker(index)
				elif captions[index].contains("前进") and (event.double_click or (local_x >= amount.x and local_x < amount.y)):
					item_activated.emit(index)
			accept_event()
	if locked or captions.is_empty() or not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_DELETE, KEY_BACKSPACE: delete_requested.emit()
		KEY_UP: select(maxi(0, selected - 1))
		KEY_DOWN: select(mini(captions.size() - 1, selected + 1))
		KEY_HOME: select(0)
		KEY_END: select(captions.size() - 1)
		_: return
	accept_event()

func _get_drag_data(at_position: Vector2) -> Variant:
	var index := item_at(at_position)
	if locked or index < 0 or _scroll_touch >= 0:
		return null
	var preview := Label.new()
	preview.text = captions[index]
	set_drag_preview(preview)
	return {"workspace": self, "index": index}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return not locked and data is Dictionary and (
		data.get("workspace") == self or data.has("command"))

func _drop_data(at_position: Vector2, data: Variant) -> void:
	var target := clampi(floori((at_position.y + scroll_y - START.y) / (BLOCK_HEIGHT * zoom)) - 1, 0, captions.size())
	if data.has("command"):
		block_inserted.emit(data.command, target)
	elif not captions.is_empty():
		block_reordered.emit(data.index, mini(target, captions.size() - 1))
