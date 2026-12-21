extends Node3D

## 以正交投影布置关卡。各站与索桥一起移动，入口由镜头反投影定位。
const Catalog := preload("res://scripts/ice_chapter.gd")
const Islands := preload("res://scripts/trail_islands.gd")
const Hero := preload("res://assets/characters/xiaoya/xiaoya.glb")
const Spirit := preload("res://scripts/seed_spirit.gd")
const Landmarks := preload("res://scripts/sky_islands.gd")
const UNIT := 80.0
const STEP := 3.0
const HEIGHTS := [430, 347, 428, 343, 425]

@onready var camera: Camera3D = $Camera
var stations: Dictionary[int, Node3D] = {}
var pages: Dictionary[int, Node3D] = {}
var gems: Dictionary[int, Node3D] = {}
var corner := Vector2.ZERO
var cursor := Vector2.ZERO
var focus := -1
var hero_number := -1
var _clock := 0.0
var _hero: Node3D
var _spirit: Node3D
var _joint: Dictionary[String, Node3D] = {}
var _home: Vector3
var _landmark: Node3D
var _shade: PlaneMesh
var _chapter := 0
var _next := 1
var _done: Dictionary
var _demo: bool

func _ready() -> void:
	_home = camera.position
	_hero = Hero.instantiate()
	_hero.name = "Xiaoya"
	add_child(_hero)
	_hero.scale = Vector3.ONE * 1.14
	for part in ["Body", "Head", "Sprout", "ArmL", "ArmR"]:
		var joint := _hero.find_child(part, true, false) as Node3D
		if joint:
			_joint[part] = joint
	_spirit = Spirit.new()
	_spirit.name = "SeedSpirit"
	_spirit.scale = Vector3.ONE * 1.35
	add_child(_spirit)
	_shade = _shadow_mesh()

func setup(chapter: int, next: int, done: Dictionary, demo: bool, night: bool) -> void:
	_chapter = chapter
	_next = next
	_done = done
	_demo = demo
	if night:
		camera.environment.ambient_light_color = Color("#afcbff")
		$Sun.light_energy = 0.42
		$Rim.light_energy = 0.32
		$Rim.light_color = Color("#65dfff")
	_landmark = Landmarks.build(chapter)
	_landmark.name = "ChapterLandmark"
	add_child(_landmark)
	_landmark.scale = Vector3.ONE * 0.41
	_landmark.position = Vector3(0.15, -1.05, -6.6)
	var distant := StandardMaterial3D.new()
	distant.vertex_color_use_as_albedo = true
	distant.vertex_color_is_srgb = true
	distant.cull_mode = BaseMaterial3D.CULL_DISABLED
	distant.emission_enabled = true
	distant.emission = Color("#77caff") if not night else Color("#7475e1")
	distant.emission_energy_multiplier = 0.38
	_landmark.material_override = distant
	_landmark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_view(area: Vector2, offset: Vector2) -> void:
	camera.size = area.y / UNIT
	corner = offset

func _station_position(slot: int, count: int) -> Vector3:
	var x := (slot - (count - 1) * 0.5) * STEP
	var y: float = HEIGHTS[slot] if count > 1 else 398.0
	return Vector3(x, 0, (y - 400.0) / (UNIT * sin(deg_to_rad(27))))

func add_page(page: int, first: int, count: int) -> void:
	var group := Node3D.new()
	group.name = "Islands%d" % page
	add_child(group)
	pages[page] = group
	var last := Vector3.ZERO
	for i in count:
		var number := first + i
		var pos := _station_position(i, count)
		if i:
			var bridge := Islands.bridge(pos - last)
			group.add_child(bridge)
			bridge.position = last
		last = pos
		var island := Islands.build(_chapter, number)
		group.add_child(island)
		island.position = pos
		stations[number] = island
		var won := _done.has(number)
		var open := _demo or won or Catalog.unlocked(number, _chapter, _next)
		var color := Color("#ffd267") if won else (Color("#31dbc0") if open else Color("#70bacc"))
		_dial(island, color, open)
		var token := Node3D.new()
		island.add_child(token)
		gems[number] = token
		_buoy(token, won, open)

func remove_page(page: int, first: int, count: int) -> void:
	var group := pages[page]
	pages.erase(page)
	remove_child(group)
	group.queue_free()
	for n in range(first, first + count):
		stations.erase(n)
		gems.erase(n)

func place_page(page: int, x: float) -> void:
	pages[page].position.x = x / UNIT

func follow(number: int) -> void:
	if gems.has(hero_number):
		gems[hero_number].show()
	hero_number = number
	gems[number].hide()
	_hero.position = stations[number].position + stations[number].get_parent().position + Vector3.UP * 0.13
	_landmark.position.x = -3.5 if stations.size() == 1 else (2.15 if absf(_hero.position.x) < 1.0 else 0.0)
	if _spirit.position.distance_to(_hero.position) > 5.0 or _spirit.position == Vector3.ZERO:
		_spirit.position = _hero.position + Vector3(0.72, 1.63, 0)

func projected(number: int) -> Vector2:
	return camera.unproject_position(stations[number].global_position) + corner

func _dial(island: Node3D, accent: Color, open: bool) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.69
	disc.bottom_radius = 0.74
	disc.height = 0.095
	disc.radial_segments = 32
	_shape(island, disc, Vector3.UP * 0.06, Color("#ddb675") if open else Color("#29516e"))
	_ring(island, 0.665, 0.038, Color("#ffcd67") if open else Color("#fef4cf"))
	_ring(island, 0.525, 0.016, accent)
	var shadow := MeshInstance3D.new()
	shadow.mesh = _shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.12
	island.add_child(shadow)

func _shadow_mesh() -> PlaneMesh:
	var shade := PlaneMesh.new()
	shade.size = Vector2(1.04, 0.83)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("#0b203995"), Color("#10233b00")])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.99, 0.5)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = texture
	shade.material = paint
	return shade

func _ring(parent: Node3D, radius: float, width: float, color: Color) -> void:
	var hoop := TorusMesh.new()
	hoop.inner_radius = radius - width
	hoop.outer_radius = radius + width
	hoop.rings = 32
	hoop.ring_segments = 6
	_shape(parent, hoop, Vector3.UP * 0.115, color)

func _buoy(parent: Node3D, won: bool, open: bool) -> void:
	var tint := Color("#ffb51c") if won else (Color("#0bc8a7") if open else Color("#6843c9"))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.13
	crown.bottom_radius = 0.32
	crown.height = 0.22
	crown.radial_segments = 6
	_shape(parent, crown, Vector3.UP * 0.11, tint.lightened(0.22))
	var gem := CylinderMesh.new()
	gem.top_radius = 0.32
	gem.bottom_radius = 0.0
	gem.height = 0.44
	gem.radial_segments = 6
	_shape(parent, gem, Vector3.DOWN * 0.22, tint)
	var orbit := TorusMesh.new()
	orbit.rings = 32
	orbit.ring_segments = 6
	orbit.inner_radius = 0.426
	orbit.outer_radius = 0.457
	var frame := _shape(parent, orbit, Vector3.DOWN * 0.08, Color("#ffda82"))
	frame.rotation_degrees.z = 35.0
	var star := SphereMesh.new()
	star.radius = 0.045
	star.height = 0.09
	star.radial_segments = 6
	star.rings = 3
	_shape(frame, star, Vector3.RIGHT * 0.44, Color("#ffe7a6"))

func _shape(parent: Node3D, mesh: Mesh, point: Vector3, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.08
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = mat
	shape.position = point
	parent.add_child(shape)
	return shape

func _process(delta: float) -> void:
	if not is_instance_valid(_landmark):
		return
	_clock += delta
	var ease := 1.0 - exp(-7.0 * delta)
	camera.position = camera.position.lerp(_home + Vector3(0.09 * cursor.x, -0.036 * cursor.y, 0), ease)
	_landmark.position.y = -1.05 + 0.05 * sin(_clock)
	_landmark.rotation.y = 0.18 * sin(0.4 * _clock)
	for n in gems:
		var gem := gems[n]
		if not gem.visible:
			continue
		gem.rotation.y = _clock * 0.85 + n * 1.75
		gem.position.y = 0.88 + 0.065 * sin(_clock * 2.8 + n)
		gem.scale = gem.scale.lerp(Vector3.ONE * (1.15 if n == focus else 1.0), ease)
	_hero.visible = stations.has(hero_number)
	_spirit.visible = _hero.visible
	if not _hero.visible:
		return
	_hero.position = stations[hero_number].global_position + Vector3.UP * 0.13
	var target := _hero.position + Vector3(0.88, 1.38, 0.15)
	if focus != hero_number and stations.has(focus):
		target = stations[focus].global_position + Vector3(0.63, 1.34, 0.24)
	target.y += 0.065 * sin(_clock * 2.8)
	var flight := target - _spirit.position
	_spirit.position += flight * ease
	_spirit.rotation.z = clampf(-flight.x * 0.18, -0.48, 0.48)
	_hero.rotation.y = lerp_angle(_hero.rotation.y, clampf((target.x - _hero.position.x) * 0.34, -0.75, 0.75), ease)
	var breath := sin(_clock * 2.5)
	if _joint.has("Body"):
		_joint.Body.scale.y = 1.0 + 0.012 * breath
		_joint.Body.rotation.z = 0.02 * cos(_clock * 1.6)
	if _joint.has("Head"):
		_joint.Head.rotation.x = -0.21 - 0.03 * breath
		_joint.Head.rotation.y = 0.16 * cursor.x
	if _joint.has("Sprout"):
		_joint.Sprout.rotation.z = 0.11 * breath
	if _joint.has("ArmL"):
		_joint.ArmL.rotation.z = -0.17 + 0.05 * breath
	if _joint.has("ArmR"):
		_joint.ArmR.rotation.z = 0.16 - 0.05 * breath
