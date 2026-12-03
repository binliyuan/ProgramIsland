extends Control

const ART := [
	preload("res://assets/courses/islands/island_1.png"),
	preload("res://assets/courses/islands/island_2.png"),
	preload("res://assets/courses/islands/island_3.png"),
	preload("res://assets/courses/islands/island_4.png"),
	preload("res://assets/courses/islands/island_5.png"),
	preload("res://assets/courses/islands/island_6.png"),
	preload("res://assets/courses/islands/island_7.png")
]

var variant_index := 0
var locked := false

func _draw() -> void:
	var image: Texture2D = ART[variant_index]
	var image_size := image.get_size()
	var image_scale := minf(size.x / image_size.x, size.y / image_size.y)
	var bounds := Rect2((size - image_size * image_scale) * 0.5, image_size * image_scale)
	var tint := Color(0.72, 0.75, 0.84) if locked else Color.WHITE
	draw_texture_rect(image, bounds, false, tint)
	if locked:
		var lock_position := size * Vector2(0.5, 0.76)
		draw_circle(lock_position, 17, Color("#d18d2c"), true, -1, true)
		draw_arc(lock_position + Vector2(0, -3), 5, PI, TAU, 16, Color("#fff3ca"), 2, true)
		draw_style_box(lock_body(), Rect2(lock_position - Vector2(8, 3), Vector2(16, 12)))
		draw_circle(lock_position + Vector2(0, 2), 1.5, Color("#a45a16"), true, -1, true)

func lock_body() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#ffe5a0")
	box.set_corner_radius_all(3)
	return box
