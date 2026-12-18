extends RefCounted

const Ornament := preload("res://scripts/sprout_decoration.gd")
const BASE_FONT := preload("res://assets/fonts/NotoSansSC.ttf")
const INK := Color("#174e59")
const TEAL := Color("#107362")
const MUTED := Color("#517270")
const PAPER := Color("#fffbef")
const GOLD := Color("#ffdfa0")
const NAVY := Color("#153b50")
var regular := FontVariation.new()
var bold := FontVariation.new()

func _init() -> void:
	for font: FontVariation in [regular, bold]:
		font.base_font = BASE_FONT
		font.variation_opentype = {2003265652: 700 if font == bold else 500}

func place(parent: Control, item: Control, bounds: Rect2) -> void:
	parent.add_child(item)
	item.position = bounds.position
	item.size = bounds.size

func style(fill: Color, radius: int, stroke := Color.TRANSPARENT, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.border_color = stroke
	box.set_border_width_all(0 if stroke.a == 0 else width)
	box.set_content_margin_all(0)
	return box

func card(parent: Control, bounds: Rect2, fill := PAPER) -> Panel:
	var panel := Panel.new()
	var frame := style(fill, 22, Color("#fff5d7"), 3)
	frame.shadow_color = Color("#10395452")
	frame.shadow_size = 16
	frame.shadow_offset.y = 6
	panel.add_theme_stylebox_override("panel", frame)
	place(parent, panel, bounds)
	var inset := Panel.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_stylebox_override("panel", style(Color.TRANSPARENT, 16, Color("#d9b879")))
	place(panel, inset, Rect2(Vector2(6, 6), bounds.size - Vector2(12, 12)))
	return panel

func label(parent: Control, bounds: Rect2, pixels: int, color := INK, heavy := false,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.horizontal_alignment = align
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_override("font", bold if heavy else regular)
	item.add_theme_font_size_override("font_size", pixels)
	item.add_theme_color_override("font_color", color)
	place(parent, item, bounds)
	return item

func button(parent: Control, id: String, bounds: Rect2, action: Callable,
		pixels := 17, color := TEAL, hover := Color("#13756613")) -> Button:
	var item := Button.new()
	item.name = id
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_override("font", bold)
	item.add_theme_font_size_override("font_size", pixels)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(state, color)
	item.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	item.add_theme_stylebox_override("hover", style(hover, 12))
	item.add_theme_stylebox_override("pressed", style(Color("#104b5333"), 12))
	item.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, 12, Color("#edac4d"), 2))
	item.pressed.connect(action)
	place(parent, item, bounds)
	return item

func primary(parent: Control, id: String, bounds: Rect2, action: Callable) -> Button:
	var item := button(parent, id, bounds, action, 22, PAPER)
	item.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, 27, Color("#f3b644"), 3))
	for state in ["normal", "hover", "pressed"]:
		var fill := Color("#107c70")
		if state == "hover":
			fill = Color("#159383")
		elif state == "pressed":
			fill = Color("#115c5f")
		var box := style(fill, 27, Color("#d7af63"), 2)
		box.shadow_color = Color("#0f514872")
		box.shadow_size = 3
		box.shadow_offset.y = 2
		item.add_theme_stylebox_override(state, box)
	ornament(item, "flourish", GOLD)
	return item

func ornament(parent: Control, kind: String, color := MUTED) -> Ornament:
	var icon := Ornament.new(kind, color)
	parent.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return icon
