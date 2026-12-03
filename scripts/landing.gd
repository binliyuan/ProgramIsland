extends Control

signal adventure_requested

const BACKGROUND = preload("res://assets/landing/background.jpg")
const LOGO = preload("res://assets/landing/logo.png")
const TRANSLATE = preload("res://assets/landing/translate.svg")
const TITLES := [
	preload("res://assets/landing/title.png"),
	preload("res://assets/landing/title_tw.png"),
	preload("res://assets/landing/title_en.png")
]
const SLIDES := [
	preload("res://assets/landing/feature_0.jpg"),
	preload("res://assets/landing/feature_1.jpg"),
	preload("res://assets/landing/feature_2.jpg"),
	preload("res://assets/landing/feature_3.jpg"),
	preload("res://assets/landing/feature_4.jpg"),
	preload("res://assets/landing/feature_5.jpg"),
	preload("res://assets/landing/feature_6.jpg")
]
const LABELS := [
	["趣味编程挑战", "Python进阶学习", "C++高阶成长", "次世代AI学习", "权威赛事活动", "自学解析视频", "丰富学科故事"],
	["趣味程式挑戰", "Python進階學習", "C++高階成長", "次世代AI學習", "權威賽事活動", "自學解析影片", "豐富學科故事"],
	["Coding Challenges", "Explore Python", "Advanced C++", "Discover AI", "Competitions", "Video Guides", "Explore Stories"]
]
const COLORS := ["5079e3", "f4a657", "8fc22d", "eec600", "5abbb4", "bc89f9", "ea829f"]

var content: Control
var title: TextureRect
var cover: TextureRect
var tabs: Array[Button] = []
var locale_menu: MenuButton
var adventure: Button
var active_slide := 0
var language := 0

func _ready() -> void:
	var background := image(self, BACKGROUND, Rect2(), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content = Control.new()
	add_child(content)
	image(content, LOGO, Rect2(40, 32, 100, 29))
	title = image(content, TITLES[0], Rect2(434, 37, 412, 34))
	for index in SLIDES.size():
		var tab := make_button("", Rect2(270 + 106 * index, 103, 106, 43), Color(COLORS[index]), 0)
		var tab_style := tab.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		tab_style.corner_radius_top_left = 14
		tab_style.corner_radius_top_right = 14
		tab.add_theme_stylebox_override("normal", tab_style)
		tab.pressed.connect(select_slide.bind(index))
		tabs.append(tab)
	var frame := Panel.new()
	frame.position = Vector2(197, 142)
	frame.size = Vector2(886, 468)
	content.add_child(frame)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover = image(content, SLIDES[0], Rect2(202, 147, 874, 458), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	make_button("‹‹", Rect2(116, 353, 42, 42), Color("#242941"), 21).pressed.connect(
		func(): select_slide(active_slide - 1))
	make_button("››", Rect2(1122, 353, 42, 42), Color("#242941"), 21).pressed.connect(
		func(): select_slide(active_slide + 1))
	adventure = make_button("", Rect2(527, 629, 226, 46), Color("#477cf2"), 23)
	adventure.pressed.connect(adventure_requested.emit)
	locale_menu = MenuButton.new()
	locale_menu.icon = TRANSLATE
	locale_menu.position = Vector2(1105, 31)
	locale_menu.size = Vector2(132, 29)
	locale_menu.add_theme_stylebox_override("normal", pill(Color("#4c78e0"), 5))
	content.add_child(locale_menu)
	for caption in ["简体中文", "繁體中文", "English"]:
		locale_menu.get_popup().add_item(caption)
	locale_menu.get_popup().id_pressed.connect(select_language)
	var autoplay := Timer.new()
	autoplay.wait_time = 2.0
	add_child(autoplay)
	autoplay.timeout.connect(func(): select_slide(active_slide + 1))
	autoplay.start()
	select_language(0)
	select_slide(0)
	resized.connect(layout)
	layout()

func layout() -> void:
	var ratio := minf(size.x / 1280.0, size.y / 720.0)
	content.scale = Vector2.ONE * ratio
	content.position = (size - Vector2(1280, 720) * ratio) * 0.5

func image(parent: Control, texture: Texture2D, bounds: Rect2,
		mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = mode
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	result.position = bounds.position
	result.size = bounds.size
	return result

func pill(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

func make_button(caption: String, bounds: Rect2, color: Color, radius: int) -> Button:
	var result := Button.new()
	result.text = caption
	result.add_theme_font_size_override("font_size", 15)
	result.add_theme_stylebox_override("normal", pill(color, radius))
	result.add_theme_stylebox_override("hover", pill(color.lightened(0.12), radius))
	result.add_theme_stylebox_override("pressed", pill(color.darkened(0.12), radius))
	content.add_child(result)
	result.position = bounds.position
	result.size = bounds.size
	return result

func select_slide(index: int) -> void:
	active_slide = posmod(index, SLIDES.size())
	cover.texture = SLIDES[active_slide]
	for slot in tabs.size():
		tabs[slot].position.y = 103 if slot == active_slide else 109

func select_language(index: int) -> void:
	language = index
	locale_menu.text = locale_menu.get_popup().get_item_text(index) + " ⌄"
	title.texture = TITLES[index]
	adventure.text = ["开始冒险", "開始冒險", "Start Adventure"][index]
	for slot in tabs.size():
		tabs[slot].text = LABELS[language][slot]
