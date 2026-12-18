extends TextureRect

const Art := preload("res://scripts/journey_art.gd")

func _init(index: int) -> void:
	name = "Landscape%d" % index
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.illustrate(self, index)
