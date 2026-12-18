extends Button

const UI := preload("res://scripts/sprout_ui.gd")
const Copy := preload("res://scripts/landing_text.gd")
var locale_index := 0:
	set(value):
		locale_index = value
		_update_hint()

func _init() -> void:
	name = "MusicToggle"
	toggle_mode = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(38, 38)
	size = Vector2(46, 46)
	size_flags_vertical = SIZE_SHRINK_CENTER
	var ui := UI.new()
	add_theme_stylebox_override("normal", ui.style(Color("#113e59e0"), 23, Color("#fff3cac9")))
	add_theme_stylebox_override("hover", ui.style(UI.NAVY, 23, UI.GOLD))
	add_theme_stylebox_override("pressed", ui.style(Color("#0d6965"), 23, UI.GOLD))
	add_theme_stylebox_override("hover_pressed", ui.style(Color("#10827b"), 23, UI.GOLD))
	add_theme_stylebox_override("focus", ui.style(Color.TRANSPARENT, 23, Color("#f3b644"), 3))

func _ready() -> void:
	_update_hint()

func _toggled(_on: bool) -> void:
	_update_hint()

func _update_hint() -> void:
	accessibility_name = Copy.word("关闭音乐" if button_pressed else "开启音乐", locale_index)
	tooltip_text = accessibility_name + " · " + Copy.word("由 MiniMax AI 生成", locale_index)

func _draw() -> void:
	var center := size * 0.5
	var ink := UI.PAPER if button_pressed else Color("#d0dfe3")
	draw_line(center + Vector2(-4, -6), center + Vector2(9, -9), ink, 4, true)
	for stem: Vector2 in [Vector2(-4, -6), Vector2(9, -9)]:
		var end := center + stem + Vector2(0, 13)
		draw_line(center + stem, end, ink, 2.4, true)
		draw_circle(end - Vector2(2.5, 0), 3.6, ink, true, -1, true)
	if not button_pressed:
		draw_line(center - Vector2(10, 10), center + Vector2(10, 10), UI.NAVY, 5, true)
		draw_line(center - Vector2(10, 10), center + Vector2(10, 10), UI.GOLD, 2.4, true)
