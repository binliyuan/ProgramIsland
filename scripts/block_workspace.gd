extends ItemList

signal block_reordered(from_index: int, to_index: int)

func _get_drag_data(at_position: Vector2) -> Variant:
	var index := get_item_at_position(at_position, true)
	if index < 0:
		return null
	var preview := Label.new()
	preview.text = get_item_text(index)
	set_drag_preview(preview)
	return {"workspace": self, "index": index}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("workspace") == self and get_item_at_position(at_position, true) >= 0

func _drop_data(at_position: Vector2, data: Variant) -> void:
	block_reordered.emit(data.index, get_item_at_position(at_position, true))
