extends SubViewportContainer

## 将棋盘内的手势交给相机，编辑器与俯视坐标继续使用自己的输入。
signal expanded_changed(expanded: bool)

const Board := preload("res://scripts/board.gd")
const UI := preload("res://scripts/sprout_ui.gd")
const DEEP := Color("#0b314de8")
const GOLD := Color("#ffdb83")
const PAPER := Color("#fff9eb")
const EDGE := Color("#ffedbd8a")
var board: Board
var scene := SubViewport.new()
var _fingers: Dictionary[int, Vector2] = {}
var _drag_button := MOUSE_BUTTON_NONE
var _expanded := false
var _expand: Button
var _dial: Symbol
var _tools: Control

func _ready() -> void:
	name = "BoardView"
	stretch = true
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	scene.own_world_3d = true
	scene.msaa_3d = Viewport.MSAA_2X if OS.has_feature("android") else Viewport.MSAA_4X
	scene.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(scene)
	get_window().focus_exited.connect(_clear)
	visibility_changed.connect(_clear)

func _clear() -> void:
	_fingers.clear()
	_drag_button = MOUSE_BUTTON_NONE
	mouse_default_cursor_shape = CURSOR_DRAG

func show_coordinates(enabled: bool) -> void:
	visible = not enabled
	_tools.visible = not enabled

func build_controls(parent: Control) -> void:
	_tools = Control.new()
	_tools.name = "ViewControls"
	_tools.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(_tools)
	var bar := HBoxContainer.new()
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 7)
	_tools.add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	bar.offset_left = -255 if OS.has_feature("android") else -191
	bar.offset_right = -10
	bar.offset_top = -65 if OS.has_feature("android") else -49
	bar.offset_bottom = -9
	_tool(bar, "ZoomOut", "缩小", func(): board.zoom(1.18))
	_tool(bar, "ZoomIn", "放大", func(): board.zoom(1.0 / 1.18))
	_tool(bar, "CameraReset", "恢复视角", _restore)
	_expand = _tool(bar, "ExpandBoard", "展开场景", _toggle_size)
	var badge := Panel.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UI.new().style(DEEP, 19, EDGE))
	_tools.add_child(badge)
	badge.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	badge.offset_left = 10
	badge.offset_top = -48
	badge.offset_right = 110
	badge.offset_bottom = -10
	_dial = Symbol.new("Compass")
	badge.add_child(_dial)
	_dial.size = Vector2(38, 38)
	_dial.position.x = 2
	var angle := Label.new()
	angle.text = "360°"
	angle.position = Vector2(41, 0)
	angle.size = Vector2(54, 38)
	angle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	angle.add_theme_font_size_override("font_size", 17)
	angle.add_theme_color_override("font_color", PAPER)
	angle.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_child(angle)

func _tool(parent: Control, key: String, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = key
	var radius := 28 if OS.has_feature("android") else 20
	b.custom_minimum_size = Vector2.ONE * (radius * 2)
	b.tooltip_text = title
	b.accessibility_name = title
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	var ui := UI.new()
	b.add_theme_stylebox_override("normal", ui.style(DEEP, radius, EDGE))
	b.add_theme_stylebox_override("hover", ui.style(Color("#126f77"), radius, GOLD))
	b.add_theme_stylebox_override("pressed", ui.style(Color("#0c455c"), radius, GOLD, 2))
	var icon := Symbol.new(key)
	b.add_child(icon)
	icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return b

func _restore() -> void:
	board.reset_camera()
	_dial.angle = board.yaw

func collapse() -> bool:
	if not _expanded:
		return false
	_toggle_size()
	return true

func _toggle_size() -> void:
	_expanded = not _expanded
	_expand.tooltip_text = "收起场景" if _expanded else "展开场景"
	_expand.accessibility_name = _expand.tooltip_text
	var icon := _expand.get_child(0) as Symbol
	icon.folded = _expanded
	icon.queue_redraw()
	_clear()
	expanded_changed.emit(_expanded)

func set_board(value: Board) -> void:
	board = value
	_dial.angle = board.yaw

func _turn(by: Vector2) -> void:
	board.orbit(by.x, by.y)
	_dial.angle = board.yaw

func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(board) or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_drag_button = event.button_index if event.pressed and not event.canceled else MOUSE_BUTTON_NONE
				mouse_default_cursor_shape = CURSOR_MOVE if _drag_button != MOUSE_BUTTON_NONE else CURSOR_DRAG
				if event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
					_restore()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					board.zoom(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.9, event.position / size)
	elif event is InputEventMouseMotion and _drag_button != MOUSE_BUTTON_NONE:
		if _drag_button == MOUSE_BUTTON_LEFT and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn(event.relative)
		elif _drag_button == MOUSE_BUTTON_RIGHT and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			board.pan(event.relative / size)
		else:
			_clear()
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_fingers[event.index] = event.position
		else:
			_fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var from := _fingers[event.index]
		_fingers[event.index] = event.position
		if _fingers.size() == 1:
			_turn(event.position - from)
		elif _fingers.size() == 2:
			var other := _fingers.values()[1 if _fingers.keys()[0] == event.index else 0] as Vector2
			var before := from.distance_to(other)
			var after: float = event.position.distance_to(other)
			if minf(before, after) > 5.0:
				board.zoom(before / after, (from + other) / (2.0 * size))
				board.pan((event.position - from) / (2.0 * size))
	elif event is InputEventMagnifyGesture and event.factor > 0.0:
		board.zoom(1.0 / event.factor)
	else:
		return
	accept_event()

class Symbol extends Control:
	var kind: String
	var folded := false
	var angle := 0.0:
		set(value):
			angle = value
			queue_redraw()

	func _init(key: String) -> void:
		kind = key
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"Compass":
				draw_arc(c, 12, 0, TAU, 40, EDGE, 1.4, true)
				for i in 4:
					var tick := Vector2.UP.rotated(i * PI / 2 + angle)
					draw_line(c+tick*10.0, c+tick*13.0, PAPER, 1.5, true)
				var axis := Vector2.UP.rotated(angle)
				var side := axis.orthogonal() * 4
				draw_colored_polygon([c + axis * 10.0,c + side,c - side], GOLD)
				draw_colored_polygon([c - axis * 10.0,c + side,c - side], Color("#62cacd"))
			"ZoomIn", "ZoomOut":
				draw_line(c - Vector2(9,0), c + Vector2(9,0), PAPER, 2.4, true)
				if kind == "ZoomIn":
					draw_line(c - Vector2(0,9), c + Vector2(0,9), PAPER, 2.4, true)
			"CameraReset":
				draw_arc(c, 8.5, -PI * 0.75, PI, 32, PAPER, 2.1, true)
				draw_colored_polygon([c+Vector2(-9,-3), c+Vector2(-1,-4), c+Vector2(-7,-11)], GOLD)
			"ExpandBoard":
				for x in [-1,1]:
					for y in [-1,1]:
						var p := c + Vector2(x,y) * (3 if folded else 9)
						var length := 6 if folded else -6
						draw_polyline([p + Vector2(length * x,0), p, p + Vector2(0,length * y)], PAPER, 2, true)
