extends RefCounted

## 航线和选关页共用舞台坐标、单指手势及鼠标模拟去重逻辑。
signal tapped(target: Button)
signal drag_started
signal dragged(pixels: float)
signal released(step: int)

const NONE := -1
const MOUSE := -2
const TAP_SLOP := 12.0
const SWIPE_DISTANCE := 60.0
enum Gesture { TAP, HORIZONTAL, VERTICAL }

var _stage: Control
var _band: Vector2
var _hit: Callable
var _pointer := NONE
var _origin: Vector2
var _target: Button
var _gesture := Gesture.TAP
var overlay: Control

func _init(stage: Control, band: Vector2, hit: Callable) -> void:
	_stage = stage
	_band = band
	_hit = hit
	stage.get_window().focus_exited.connect(cancel)

func active() -> bool:
	return _pointer != NONE

func dragging() -> bool:
	return active() and _gesture != Gesture.TAP

func handle(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_contact(event.index, event, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_contact(MOUSE, event, event.position)
	elif event is InputEventScreenDrag and event.index == _pointer:
		_move(_point(event.position))
	elif event is InputEventMouseMotion and _pointer == MOUSE and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(_point(event.position))
		else:
			cancel()

func _point(point: Vector2) -> Vector2:
	return _stage.get_global_transform_with_canvas().affine_inverse() * point

func _contact(id: int, event: InputEvent, position_in_view: Vector2) -> void:
	var point := _point(position_in_view)
	if not active() and (not event.is_pressed() or point.y < _band.x or point.y >= _band.y):
		return
	# 从讲解卡上按下时交给 GUI，已经开始的地图拖动仍能在卡片上松手。
	if (not active() and is_instance_valid(overlay) and overlay.is_visible_in_tree()
			and overlay.get_global_rect().has_point(position_in_view)):
		return
	_stage.get_viewport().set_input_as_handled()
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_pressed():
		if not active():
			_pointer = id
			_origin = point
			_gesture = Gesture.TAP
			_target = _hit.call(point)
	elif id == _pointer:
		if event.is_canceled():
			cancel()
			return
		_move(point)
		_pointer = NONE
		var target := _target
		_target = null
		if _gesture == Gesture.HORIZONTAL:
			var dx := point.x - _origin.x
			released.emit(-int(signf(dx)) if absf(dx) >= SWIPE_DISTANCE else 0)
		elif _gesture == Gesture.TAP and is_instance_valid(target) and target == _hit.call(point):
			tapped.emit(target)

func _move(point: Vector2) -> void:
	var offset := point - _origin
	if _gesture == Gesture.TAP:
		if offset.length() < TAP_SLOP:
			return
		_target = null
		_gesture = Gesture.HORIZONTAL if absf(offset.x) > absf(offset.y) else Gesture.VERTICAL
		if _gesture == Gesture.HORIZONTAL:
			drag_started.emit()
	if _gesture == Gesture.HORIZONTAL:
		dragged.emit(offset.x)

func cancel() -> void:
	if not active():
		return
	_pointer = NONE
	_target = null
	if _gesture == Gesture.HORIZONTAL:
		released.emit(0)
