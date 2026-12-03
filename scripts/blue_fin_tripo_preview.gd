extends Node3D

@onready var model := $Model as Node3D
@onready var orbit := $Orbit as Node3D
@onready var camera := $Orbit/Camera3D as Camera3D

func _ready() -> void:
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var bounds: AABB = meshes[0].global_transform * meshes[0].get_aabb()
	for mesh in meshes:
		bounds = bounds.merge(mesh.global_transform * mesh.get_aabb())
	var center := bounds.get_center()
	orbit.position = center
	camera.size = maxf(bounds.size.length() * 1.12, 0.1)
	camera.position = Vector3(3, 0.55, 4) * camera.size
	camera.look_at(center)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		orbit.rotate_y(-event.relative.x * 0.009)
