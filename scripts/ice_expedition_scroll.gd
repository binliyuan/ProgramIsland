extends ScrollContainer

signal drag_finished

var dragging := false
var drag_origin := 0.0
var scroll_origin := 0
var moved := false
var slide: Tween

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			stop_slide()
			dragging = true
			moved = false
			drag_origin = event.position.x
			scroll_origin = scroll_horizontal
		else:
			dragging = false
			if moved:
				drag_finished.emit()
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			dragging = false
			if moved:
				drag_finished.emit()
			return
		var distance: float = drag_origin - event.position.x
		moved = moved or absf(distance) > 6.0
		if moved:
			scroll_horizontal = scroll_origin + roundi(distance)
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			stop_slide()
			scroll_horizontal -= 110
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			stop_slide()
			scroll_horizontal += 110
			accept_event()

func stop_slide() -> void:
	if slide and slide.is_running():
		slide.kill()

func glide_to(position: int) -> void:
	stop_slide()
	slide = create_tween()
	slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_property(self, "scroll_horizontal", position, 0.3)
