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

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#f8f9fc"))
	for x in range(0, int(size.x), 24):
		draw_line(Vector2(x, 0), Vector2(x, size.y), GRID)
	for y in range(0, int(size.y), 24):
		draw_line(Vector2(0, y), Vector2(size.x, y), GRID)
	draw_block(Rect2(START - Vector2(0, scroll_y), Vector2(145, BLOCK_HEIGHT) * zoom),
		"当  ▶  被点击", Color("#d78051"), false)
	for index in captions.size():
		var fill := Color("#5065e5") if levels[index] == 0 else Color("#5465cf")
		var bounds := block_rect(index)
		if is_movement(captions[index]):
			var direction := "前进" if captions[index].contains("前进") else (
				"左转" if captions[index].contains("左转") else "右转")
			draw_block(bounds, "Coder", fill, index == selected)
			draw_chip(Rect2(bounds.position + Vector2(61, 7) * zoom, Vector2(62, 26) * zoom),
				direction + (" ▼" if OS.has_feature("web") else " ▾"), fill.darkened(0.12))
			if direction == "前进":
				var amount := captions[index].get_slice("前进 ", 1).get_slice(" ", 0)
				draw_chip(Rect2(bounds.position + Vector2(133, 7) * zoom, Vector2(33, 26) * zoom),
					amount, fill.darkened(0.34))
				draw_string(get_theme_default_font(), bounds.position + Vector2(174, 25) * zoom,
					"步", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * zoom), Color.WHITE)
		else:
			draw_block(bounds, captions[index], fill, index == selected)

func draw_block(bounds: Rect2, caption: String, fill: Color, highlighted: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(8)
	style.border_color = Color("#ffda68") if highlighted else fill.darkened(0.18)
	style.set_border_width_all(2 if highlighted else 1)
	draw_style_box(style, bounds)
	var notch := Rect2(bounds.position + Vector2(11 * zoom, bounds.size.y - 5 * zoom), Vector2(20, 9) * zoom)
	draw_style_box(style, notch)
	var font := get_theme_default_font()
	draw_string(font, bounds.position + Vector2(12, 25) * zoom, caption,
		HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 20 * zoom, int(15 * zoom), Color.WHITE)

func draw_chip(bounds: Rect2, caption: String, fill: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(7)
	draw_style_box(style, bounds)
	draw_string(get_theme_default_font(), bounds.position + Vector2(0, 18) * zoom, caption,
		HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, int(14 * zoom), Color.WHITE)

func is_movement(caption: String) -> bool:
	return caption.begins_with("Coder   前进") or caption in ["Coder   左转", "Coder   右转"]

func show_movement_picker(index: int) -> void:
	var choices := PopupMenu.new()
	for command in ["前进", "左转", "右转"]:
		choices.add_item(command)
	choices.id_pressed.connect(func(choice: int): movement_selected.emit(index, choices.get_item_text(choice)))
	choices.popup_hide.connect(choices.queue_free)
	add_child(choices)
	choices.position = Vector2i(get_screen_position() + block_rect(index).position + Vector2(61, 40) * zoom)
	choices.popup()

func block_rect(index: int) -> Rect2:
	return Rect2(START + Vector2(levels[index] * 17 * zoom, (index + 1) * BLOCK_HEIGHT * zoom - scroll_y),
		Vector2(BLOCK_WIDTH, BLOCK_HEIGHT) * zoom)

func add_item(caption: String, indent: int) -> void:
	captions.append(caption)
	levels.append(indent)
	queue_redraw()

func clear() -> void:
	captions.clear()
	levels.clear()
	selected = -1
	queue_redraw()

func get_item_text(index: int) -> String:
	return captions[index]

func select(index: int) -> void:
	selected = index
	queue_redraw()

func get_selected_items() -> PackedInt32Array:
	return PackedInt32Array([selected]) if selected >= 0 else PackedInt32Array()

func set_zoom(ratio: float) -> void:
	zoom = ratio
	scroll_y = 0.0
	queue_redraw()

func item_at(point: Vector2) -> int:
	for index in captions.size():
		if block_rect(index).has_point(point):
			return index
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			var limit := maxf(0, START.y + (captions.size() + 1) * BLOCK_HEIGHT * zoom + 50 - size.y)
			scroll_y = clampf(scroll_y + 35 * direction, 0, limit)
			queue_redraw()
			accept_event()
		elif not locked and event.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			var index := item_at(event.position)
			select(index)
			if index >= 0 and is_movement(captions[index]):
				var local_x: float = (event.position.x - block_rect(index).position.x) / zoom
				if local_x >= 61 and local_x < 123:
					show_movement_picker(index)
				elif captions[index].contains("前进") and (event.double_click or (local_x >= 133 and local_x < 167)):
					item_activated.emit(index)
			accept_event()
	if not locked and event is InputEventKey and event.pressed and event.keycode == KEY_DELETE:
		delete_requested.emit()
		accept_event()

func _get_drag_data(at_position: Vector2) -> Variant:
	var index := item_at(at_position)
	if locked or index < 0:
		return null
	var preview := Label.new()
	preview.text = captions[index]
	set_drag_preview(preview)
	return {"workspace": self, "index": index}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return not locked and data is Dictionary and (
		data.get("workspace") == self or data.has("command"))

func _drop_data(at_position: Vector2, data: Variant) -> void:
	var target := clampi(int(floor((at_position.y + scroll_y - START.y) / (BLOCK_HEIGHT * zoom))) - 1, 0, captions.size())
	if data.has("command"):
		block_inserted.emit(data.command, target)
	elif not captions.is_empty():
		block_reordered.emit(data.index, mini(target, captions.size() - 1))
