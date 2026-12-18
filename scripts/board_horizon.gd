extends Node3D

## 远景与棋盘使用相同的世界坐标，转动镜头能看到环绕航道的实景浮岛。
const SkyIslands := preload("res://scripts/sky_islands.gd")
const Trail := preload("res://scripts/trail_islands.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Art := preload("res://scripts/journey_art.gd")
const CLOUDS := preload("res://assets/sprout/route/cloud-sea.png")
const SKY := preload("res://scripts/board_sky.gdshader")
const TINT := [
	"#ffffff", "#cddaff", "#e4fff9", "#ffe2d3", "#fffae2", "#cffbff", "#fff4f6",
	"#ffead3", "#dde5ff", "#f0dcff", "#cacbff", "#e0fcff", "#c7dbff", "#ffe9d6"
]
const COUNT := 12
var _far: Array[Node3D] = []
var _scale := 1.0
var _radius := 8.0
var _high_view := false

func build(chapter: int, number: int, span: Vector2) -> void:
	var night := chapter >= Catalog.FIRST_AI
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_color = Color("#bfcbfc") if night else Color("#e1eeff")
	env.ambient_light_energy = 0.48 if night else 0.41
	var dome := Sky.new()
	dome.radiance_size = Sky.RADIANCE_SIZE_32
	var shader := ShaderMaterial.new()
	shader.shader = SKY
	shader.set_shader_parameter("tint", Color(TINT[chapter]))
	if night:
		var painting := Art.sky(true)
		var size := painting.atlas.get_size()
		var uv := painting.region.position / size
		var extent := painting.region.size / size
		shader.set_shader_parameter("cloud_atlas", painting.atlas)
		shader.set_shader_parameter("region", Vector4(uv.x, uv.y, extent.x, extent.y))
		shader.set_shader_parameter("haze", Color("#6574bc"))
	else:
		shader.set_shader_parameter("cloud_atlas", CLOUDS)
	dome.sky_material = shader
	env.sky = dome
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -35, 0)
	sun.light_energy = 0.45 if night else 0.56
	sun.light_color = Color("#ffefda")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = maxf(18, span.length() * 3.6)
	sun.shadow_normal_bias = 0.5
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-26, 132, 0)
	rim.light_color = Color("#7adfff") if night else Color("#ffe9c7")
	rim.light_energy = 0.35 if night else 0.2
	add_child(rim)

	_radius = maxf(span.length() * 1.34, 6.5)
	_scale = _radius * 0.115
	_high_view = minf(span.x, span.y) >= 3.0
	var distant := StandardMaterial3D.new()
	distant.vertex_color_use_as_albedo = true
	distant.vertex_color_is_srgb = true
	distant.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	distant.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	distant.cull_mode = BaseMaterial3D.CULL_DISABLED
	distant.emission_enabled = true
	distant.emission = Color("#7676c7") if night else Color("#8bc0ef")
	distant.emission_energy_multiplier = 0.27
	distant.albedo_color = Color("#c4d4eb")
	# 地标落在初始朝向的右后方，起点附近留给小芽的轮廓。
	var bearing := deg_to_rad(49.0 if span.y > span.x * 1.4 else 31.0)
	for i in COUNT:
		var angle := TAU * (i - 2) / COUNT + bearing - 0.40 + 0.04 * sin(number * 1.9 + i)
		var landmark := i % 4 == 2
		var island := (SkyIslands.build(chapter) if landmark else Trail.build(chapter, number + i)) as MeshInstance3D
		island.name = "Landmark%02d" % i
		island.rotation.y = angle
		var radius := _radius * (1.0 if landmark else 1.35)
		island.position = Vector3(-sin(angle), 0, -cos(angle)) * radius
		island.material_override = distant
		island.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(island)
		_far.append(island)

func face_camera(yaw: float, pitch: float) -> void:
	# 镜头一侧留空，低角度看路时近景也不会遮挡格子。
	for i in _far.size():
		var island := _far[i]
		var front := cos(yaw - island.rotation.y)
		var fade := smoothstep(0.50, 0.93, front)
		island.visible = fade > 0.001
		if island.visible:
			island.scale = Vector3.ONE * _scale * fade * [0.49, 0.37, 1.04, 0.63][i % 4]
			var height: float = [-0.02, -0.28, -0.17, -0.16][i % 4]
			if _high_view:
				height -= 0.19 if i % 4 == 2 else 0.29
			island.position.y = _radius * (height + maxf(0.0, 0.52 - pitch) * 0.82)
