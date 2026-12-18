extends RefCounted

## 同一张画用于首页轮播、浮岛航线和章节侧栏。图集末行是两种航线的天空。
const COVER := preload("res://scripts/chapter_cover.gdshader")
const SHEETS := [
	preload("res://assets/sprout/journey/dawn.png"),
	preload("res://assets/sprout/journey/breeze.png"),
	preload("res://assets/sprout/journey/stars.png"),
	preload("res://assets/sprout/journey/home.png"),
]
# 每张画的主体横坐标。窄卡片以主体为中心，详情显示完整画面。
const FOCUS := [0.55, 0.54, 0.47, 0.48, 0.51, 0.52, 0.51, 0.5, 0.51, 0.49, 0.51, 0.55, 0.51, 0.48]

static func cover(index: int) -> AtlasTexture:
	assert(index >= 0 and index < FOCUS.size())
	return _tile(SHEETS[index >> 2], index % 4)

static func sky(night: bool) -> AtlasTexture:
	return _tile(SHEETS[-1], 3 if night else 2)

static func _tile(sheet: Texture2D, cell: int) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = sheet
	var half := sheet.get_size() / 2.0
	var start := Vector2(cell % 2, cell >> 1) * half
	# 分界处留出四像素，避免缩放时采样到相邻插图。
	picture.region = Rect2(start.ceil(), half.floor()).grow(-4)
	picture.filter_clip = true
	return picture

static func illustrate(image: TextureRect, index: int, miniature := false) -> void:
	var tile := cover(index)
	image.texture = tile.atlas
	if image.material == null:
		var material := ShaderMaterial.new()
		material.shader = COVER
		image.material = material
		image.resized.connect(_resize.bind(image))
	var origin := tile.region.position / tile.atlas.get_size()
	var span := tile.region.size / tile.atlas.get_size()
	image.material.set_shader_parameter("region", Vector4(origin.x, origin.y, span.x, span.y))
	image.material.set_shader_parameter("focus_x", FOCUS[index])
	image.material.set_shader_parameter("miniature", miniature)
	_resize(image)

static func _resize(image: TextureRect) -> void:
	image.material.set_shader_parameter("bounds", image.size.max(Vector2.ONE))
