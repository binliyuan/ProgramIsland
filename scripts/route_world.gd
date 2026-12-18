extends Node3D

const SkyIslands := preload("res://scripts/sky_islands.gd")
const Lookout := preload("res://scripts/sprout_lookout.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Spirit := preload("res://scripts/seed_spirit.gd")

@export var hero_scene: PackedScene = preload("res://assets/characters/xiaoya/xiaoya.glb")

# 每站以画面上的地平线位置、镜头深度和投影半径定位。
const DAY := [
	Vector4(492, 461, 13, 107), Vector4(698, 274, 18, 92),
	Vector4(902, 462, 14, 111), Vector4(1122, 315, 17, 95)
]
const NIGHT := [Vector4(510, 403, 14, 125), Vector4(807, 297, 17, 114), Vector4(1100, 425, 13, 124)]
const CENTER := Vector2(640, 400)
const ORIGIN := Vector3(1.86, 2.05, 5.4)
const FOV := 37.5
const LAST_PAGE := Catalog.FIRST_AI - 4
const STATION_WIDTH := 210.0
const TRAIL_STEPS := 24

@onready var camera: Camera3D = $Camera
@onready var route: Node3D = $Route

var islands: Dictionary[int, Node3D] = {}
var screen_radii: Dictionary[int, float] = {}
var anchors: Dictionary[int, Vector3] = {}
var radii: Dictionary[int, float] = {}
var hero: Node3D
var spirit: Node3D
var joints: Dictionary[String, Node3D] = {}
var cursor := Vector2.ZERO
var time := 0.0
var focus := -1
var wave_time := 2.0
var _pointer_time := 0.0
var _flying := 0.0
var night := false
var drift := Vector2.ZERO
var _trail: MultiMesh
var view_corner := Vector2.ZERO

func _ready() -> void:
	add_child(Lookout.build())
	hero = hero_scene.instantiate() as Node3D
	hero.name = "Xiaoya"
	add_child(hero)
	for key in ["Body", "Head", "Sprout", "ArmL", "ArmR", "ScarfL", "ScarfR"]:
		var joint := hero.find_child(key, true, false) as Node3D
		if joint:
			joints[key] = joint
	spirit = Spirit.new()
	spirit.name = "SeedSpirit"
	add_child(spirit)
	spirit.position = _perch()
	_contact_shadow()

func _contact_shadow() -> void:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.25, 0.75)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("#28160b9b"), Color("#3d210e00")])
	var fade := GradientTexture2D.new()
	fade.gradient = ramp
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(0.98, 0.5)
	mat.albedo_texture = fade
	plane.material = mat
	shadow.mesh = plane
	shadow.position = Vector3(0.04, 0.013, 0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func _station(space: Vector4) -> Vector3:
	var unit := 2.0 * tan(deg_to_rad(FOV / 2.0)) * space.z / 800.0
	return ORIGIN + camera.basis * Vector3((space.x - CENTER.x) * unit,
		(CENTER.y - space.y) * unit, -space.z)

func set_view(area: Vector2, corner: Vector2) -> void:
	view_corner = corner
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV / 2.0)) * area.y / 800.0))

func set_route(first: int) -> void:
	focus = -1
	night = first == Catalog.FIRST_AI
	var env := camera.environment
	env.ambient_light_color = Color("#c1d3ff") if night else Color("#e2eeff")
	env.ambient_light_energy = 0.43 if night else 0.37
	$Sun.light_energy = 0.35 if night else 0.56
	$Rim.light_color = Color("#7dfbff") if night else Color("#ffe3a3")
	$Rim.light_energy = 0.44 if night else 0.235
	_build_trail()
	place_islands(float(first))

# 在相邻两站之间连续移动。保留两页重叠的浮岛，只在边缘增减一座。
func place_islands(page: float) -> void:
	var start := clampf(page, 0.0, LAST_PAGE) if not night else float(Catalog.FIRST_AI)
	var left := floori(start)
	var right := ceili(start) + (NIGHT.size() if night else DAY.size())
	for index in islands.keys():
		if index < left or index >= right:
			if focus == index:
				focus = -1
			islands[index].hide()
			islands[index].queue_free()
			islands.erase(index)
			screen_radii.erase(index)
			anchors.erase(index)
			radii.erase(index)
	var slots: Array[Vector4] = []
	for index in range(left, right):
		var offset := index - start
		var slot: Vector4 = NIGHT[index - left] if night else _day_slot(offset)
		# 首尾越界时整条路线仅水平回弹。
		slot.x += (start - page) * STATION_WIDTH
		slots.append(slot)
		if not islands.has(index):
			islands[index] = SkyIslands.build(index)
			route.add_child(islands[index])
		anchors[index] = _station(slot)
		screen_radii[index] = slot.w
		radii[index] = 2.0 * tan(deg_to_rad(FOV / 2.0)) * slot.z * slot.w * edge_scale(offset) / (800.0 * 1.50)
		islands[index].position = anchors[index]
		islands[index].scale = Vector3.ONE * radii[index]
	_update_trail(left, slots, start)

static func edge_scale(offset: float) -> float:
	return clampf(minf(offset + 1.0, DAY.size() - offset), 0.001, 1.0)

static func _day_slot(offset: float) -> Vector4:
	var last := DAY.size() - 1
	var slot_index := clampi(floori(offset), 0, last - 1)
	var result: Vector4 = DAY[slot_index].lerp(DAY[slot_index + 1], clampf(offset - slot_index, 0, 1))
	result.x += (offset - clampf(offset, 0, last)) * 140.0
	return result

func _build_trail() -> void:
	var quad := SphereMesh.new()
	quad.radius = 1.0
	quad.height = 2.0
	quad.radial_segments = 8
	quad.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#ffdf83") if night else Color("#ffffd2")
	quad.material = m
	_trail = MultiMesh.new()
	_trail.transform_format = MultiMesh.TRANSFORM_3D
	_trail.mesh = quad
	_trail.instance_count = DAY.size() * (TRAIL_STEPS - 1)
	var path := MultiMeshInstance3D.new()
	path.multimesh = _trail
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	route.add_child(path)

func _update_trail(left: int, slots: Array[Vector4], page: float) -> void:
	var bead := 0
	for i in range(slots.size() - 1):
		var arc := clampf((slots[i].y - slots[i + 1].y) / 150.0, -1.0, 1.0)
		var strength := minf(edge_scale(left + i - page), edge_scale(left + i + 1 - page))
		for step in range(1, TRAIL_STEPS):
			var t := float(step) / TRAIL_STEPS
			var pos := anchors[left + i].lerp(anchors[left + i + 1], t)
			pos += Vector3(0, 0.68 * arc, -0.6) * sin(t * PI)
			var r := strength * (0.041 if step % 4 == 0 else 0.023)
			_trail.set_instance_transform(bead, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), pos))
			bead += 1
	_trail.visible_instance_count = bead

func projected(index: int) -> Vector2:
	return camera.unproject_position(islands[index].global_position) + view_corner

func greet() -> void:
	wave_time = 0.0

func _process(delta: float) -> void:
	time += delta
	wave_time += delta
	drift = drift.lerp(cursor, 1.0 - exp(-4.0 * delta))
	camera.position = ORIGIN + Vector3(0.095 * drift.x, -0.055 * drift.y + 0.012 * sin(time * 0.8), 0)
	for index in islands:
		var island := islands[index]
		island.position.y = anchors[index].y + 0.079 * sin(time * 1.2 + index * 2.1)
		island.rotation.y = sin(time * 0.55 + index) * 0.075
		var zoom := radii[index] * (1.07 if index == focus else 1.0)
		island.scale = island.scale.lerp(Vector3.ONE * zoom, 1.0 - exp(-9.0 * delta))
	_fly(delta)
	_animate_explorer(delta)

func _perch() -> Vector3:
	return Vector3(0.51 + 0.046 * sin(time * 1.2), 1.67 + 0.05 * sin(time * 2.7), 0.05)

func _fly(delta: float) -> void:
	# 小精灵先在小芽身旁扑翅，停留在目标上方后飞去领路。
	var destination := _perch()
	_pointer_time = _pointer_time + delta if focus >= 0 else 0.0
	var guiding := _pointer_time > 0.16 and islands.has(focus)
	_flying = lerpf(_flying, 1.0 if guiding else 0.0, 1.0 - exp(-5 * delta))
	if guiding:
		var point := projected(focus) + Vector2(-84, -87 + 7 * sin(time * 3))
		destination = camera.project_position(point - view_corner, 6.8)
	else:
		destination.y += 0.23 * sin(minf(wave_time / 1.4, 1.0) * PI)
	var offset := destination - spirit.position
	spirit.position += offset * (1 - exp(-6.0 * delta))
	spirit.rotation = Vector3(0, -0.15 + 0.13 * sin(time * 1.4), clampf(-offset.x * 0.32, -0.6, 0.6))
	spirit.scale = Vector3.ONE * (1.0 - _flying * 0.17)

func _animate_explorer(delta: float) -> void:
	var breathe := sin(2.35 * time)
	var engaged := focus >= 0
	var wave := sin(minf(1.0, wave_time / 1.4) * PI)
	hero.rotation.y = lerp_angle(hero.rotation.y, 0.68 if engaged else 0.47, 1.0 - exp(-5.0 * delta))
	if joints.has("Body"):
		joints.Body.rotation.z = 0.016 * sin(time * 1.3) + wave * 0.055
		joints.Body.scale.y = 1.0 + 0.009 * breathe
	if joints.has("Head"):
		joints.Head.rotation.x = -0.075 - 0.021 * sin(time * 2.05) - 0.04 * wave
		joints.Head.rotation.y = 0.11 * drift.x + 0.052 * sin(time * 0.98)
		joints.Head.rotation.z = 0.03 * breathe
	if joints.has("ArmL"):
		joints.ArmL.rotation.z = -0.19 + 0.027 * breathe + maxf(1.02 * _flying, wave * (1.9 + 0.18 * sin(15.0 * wave_time)))
	if joints.has("ArmR"):
		joints.ArmR.rotation.z = 0.18 - 0.029 * breathe
	if joints.has("Sprout"):
		joints.Sprout.rotation.z = 0.10 * sin(2.5 * time)
	for key in ["ScarfL", "ScarfR"]:
		if joints.has(key):
			joints[key].rotation.x = 0.18 + 0.07 * sin(3.1 * time + (1 if key == "ScarfL" else 0))
