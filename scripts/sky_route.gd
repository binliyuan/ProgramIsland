extends Control

## 浮岛航线。主场景只传学习状态，航线负责镜头、浮岛和显示在岛旁的入口。
signal chapter_requested(index: int)
signal course_requested(index: int)
signal first_changed(first: int)
signal guide_requested
signal achievements_requested
signal home_requested
signal toggle_requested
signal demo_requested
signal practice_requested
signal resume_requested

const UI := preload("res://scripts/sprout_ui.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const World := preload("res://scripts/route_world.gd")
const Art := preload("res://scripts/journey_art.gd")
const SKY := preload("res://assets/sprout/route/cloud-sea.png")
const LOGO := preload("res://assets/sprout/wordmark.png")
const DEEP := Color("#0d354de6")
const CREAM := Color("#fffbee")
const AQUA := Color("#0e756f")
const GOLD := Color("#ffdf96")
const RouteGesture := preload("res://scripts/route_gesture.gd")

@onready var stage: Control = $Stage
@onready var hud: Control = $Stage/Overlay
@onready var world: World = $Stage/View/Viewport/World
@onready var sky: TextureRect = $Stage/Sky
var ui := UI.new()
var first := 0
var night := false
var demo := false
var counts: Array[int] = []
var markers: Dictionary[int, Button] = {}
var previous: Button
var following: Button
var route_range: Label
var progress: Label
var start: Button
var greet: Button
var gesture: RouteGesture
var _page := 0.0
var _drag_from := 0.0
var _slide: Tween
var previous_aspect: Window.ContentScaleAspect
var sky_corner := Vector2.ZERO
var _touch := OS.has_feature("android")
var _left: Control
var _right: Control

func _side() -> Control:
	if not _touch:
		return hud
	var group := Control.new()
	group.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(group)
	return group

func _ready() -> void:
	previous_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_left = _side()
	_right = _side()
	resized.connect(_layout)
	gesture = RouteGesture.new(stage, Vector2(115, 700), _button_at)
	gesture.tapped.connect(func(target: Button): target.pressed.emit())
	gesture.drag_started.connect(_begin_drag)
	gesture.dragged.connect(_drag)
	gesture.released.connect(shift)
	_layout()
	if _touch or OS.has_feature("web"):
		$Stage/View/Viewport.msaa_3d = Viewport.MSAA_2X

func _exit_tree() -> void:
	get_window().content_scale_aspect = previous_aspect

func _layout() -> void:
	gesture.cancel()
	var ratio := minf(size.x / 1280, size.y / 800)
	if ratio <= 0.0:
		return
	stage.scale = Vector2.ONE * ratio
	stage.position = (size - Vector2(1280, 800) * ratio) * 0.5
	# 扩展远景和 3D 视野，角色与入口仍以中心的 1280×800 区域为参考。
	var area := (size / ratio).round()
	var corner := ((Vector2(1280, 800) - area) * 0.5).round()
	if _touch:
		# 只把两侧菜单往外移，浮岛、角色点击区域和滑动手势共用舞台坐标。
		var extra := clampf(-corner.x, 0, 192)
		_left.position.x = -extra
		_right.position.x = extra
		# 将草地和云海对称延伸到安全区外，保持相机中心不变。
		var bleed := ((get_viewport_rect().size - size).max(Vector2.ZERO) / ratio).ceil()
		area += 2 * bleed
		corner -= bleed
	sky_corner = corner - Vector2(24, 15)
	sky.position = sky_corner
	sky.size = area + Vector2(48, 30)
	$Stage/View/Viewport.size = Vector2i(area)
	$Stage/View.size = area
	$Stage/View.position = corner
	world.set_view(area, corner)

func setup(page: int, modes: Array, current: int, wins: Array[int], progress_text: String,
		nickname: String, demonstrating: bool, returning: bool) -> void:
	first = page
	night = first == Catalog.FIRST_AI
	demo = demonstrating
	counts = wins
	sky.texture = Art.sky(true) if night else SKY
	_build_header(modes, current, progress_text, nickname)
	_build_controls(returning)
	world.set_route(first)
	_page = float(first)
	_sync_markers()
	_update_range()
	ui.ornament(stage, "pollen")

func _pill(parent: Control, rect: Rect2, fill := DEEP, radius := 23) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", ui.style(fill, radius, Color("#fff3c874")))
	ui.place(parent, panel, rect)
	return panel

func _action(parent: Control, id: String, caption: String, rect: Rect2, act: Callable, fill := DEEP, pixels := 16) -> Button:
	if _touch:
		var inset := 4 if id == "Resume" else 8
		rect = rect.grow_individual(0, inset, 0, inset)
		pixels += 3
	var item := ui.button(parent, id, rect, act, pixels, CREAM)
	item.text = caption
	var radius := int(rect.size.y * 0.5)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var bg := fill
		var border := Color("#fff0c587")
		if state in ["hover", "focus"]:
			bg = fill.lightened(0.14)
			border = GOLD
		elif state == "pressed":
			bg = fill.darkened(0.18)
		elif state == "disabled":
			bg = Color("#14344468")
			border = Color.TRANSPARENT
		item.add_theme_stylebox_override(state, ui.style(bg, radius, border))
	return item

func _build_header(modes: Array, current: int, status: String, nickname: String) -> void:
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.place(_left, logo, Rect2(32, 18, 192, 65))
	var pad := 8 if _touch else 0
	var mode_bar := _pill(hud, Rect2(465, 26 - pad, 350, 54 + 2 * pad), DEEP, 27 + pad)
	for i in modes.size():
		var button := ui.button(mode_bar, "Course%d" % i, Rect2(6 + i * 114, 6, 110, 42 + 2 * pad),
			course_requested.emit.bind(i), 20 if _touch else 17, UI.INK if current == i else Color.WHITE)
		button.text = modes[i]
		button.add_theme_stylebox_override("normal", ui.style(CREAM if current == i else Color.TRANSPARENT, 21 + pad))
		button.add_theme_stylebox_override("hover", ui.style(GOLD if current == i else AQUA, 21 + pad))
	_action(_right, "Knowledge", "知识库", Rect2(906, 29, 90, 46), guide_requested.emit)
	_action(_right, "Achievements", "我的成就", Rect2(1006, 29, 104, 46), achievements_requested.emit)
	var back := _action(_right, "ReturnHome", "返回首页" if nickname.is_empty() else "退出登录",
		Rect2(1120, 29, 128, 46), home_requested.emit)
	back.tooltip_text = nickname
	var heading := ui.label(_left, Rect2(35, 95, 398, 60), 39, CREAM, true, HORIZONTAL_ALIGNMENT_LEFT)
	heading.text = "AI 星光航线" if night else "浮岛航线"
	heading.add_theme_color_override("font_shadow_color", Color("#163b6aca"))
	heading.add_theme_constant_override("shadow_offset_y", 3)
	heading.add_theme_color_override("font_outline_color", Color("#154d7b98"))
	heading.add_theme_constant_override("outline_size", 4)
	var caption := ui.label(_left, Rect2(37, 156, 405, 32), 20 if _touch else 17, Color.WHITE, true, HORIZONTAL_ALIGNMENT_LEFT)
	caption.text = "选择一座浮岛，查看完整解法" if demo else "点击浮岛，和小芽一起出发"
	if not night:
		caption.text = "左右滑动浏览，点击浮岛查看解法" if demo else "左右滑动浏览，点击浮岛出发"
	caption.add_theme_color_override("font_outline_color", Color("#185074bf"))
	caption.add_theme_constant_override("outline_size", 5)
	var tally := _pill(_right, Rect2(932, 90, 316, 42), Color("#123953cc"))
	progress = ui.label(tally, Rect2(0, 0, 316, 42), 18 if _touch else 16, GOLD, true)
	progress.text = status
	if not nickname.is_empty():
		var player := ui.label(_left, Rect2(236, 34, 205, 42), 19 if _touch else 17, CREAM, true, HORIZONTAL_ALIGNMENT_LEFT)
		player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		player.text = nickname
		player.add_theme_color_override("font_outline_color", Color("#153c71ab"))
		player.add_theme_constant_override("outline_size", 4)

func _build_controls(returning: bool) -> void:
	greet = ui.button(hud, "Greet", Rect2(106, 220, 255, 443), world.greet, 14, CREAM, Color.TRANSPARENT)
	greet.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	greet.tooltip_text = "和小芽打招呼"
	_action(_left, "CourseToggle", "浮岛航线" if night else "AI 星光航线",
		Rect2(32, 719, 134, 49), toggle_requested.emit, AQUA, 17)
	_action(_left, "Demonstration", "退出演示" if demo else "全关演示", Rect2(177, 719, 113, 49), demo_requested.emit)
	if not demo:
		_action(_left, "Practice", "独立练习", Rect2(301, 719, 113, 49), practice_requested.emit)
	if not night:
		var pad := 8 if _touch else 0
		_pill(hud, Rect2(524 - 2 * pad, 716 - pad, 232 + 4 * pad, 54 + 2 * pad), DEEP, 27 + pad)
		previous = _action(hud, "PreviousIslands", "", Rect2(530 - 2 * pad, 722, 42 + 2 * pad, 42), shift.bind(-1))
		previous.tooltip_text = "上一站"
		ui.ornament(previous, "left", GOLD)
		following = _action(hud, "NextIslands", "", Rect2(708, 722, 42 + 2 * pad, 42), shift.bind(1))
		following.tooltip_text = "下一站"
		ui.ornament(following, "right", GOLD)
		route_range = ui.label(hud, Rect2(570, 720, 140, 46), 19 if _touch else 17, CREAM, true)
	start = _action(_right, "Resume", "继续学习" if returning else "开始学习",
		Rect2(1012, 708, 236, 65), _start_route, Color("#ffdb85"), 23)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		start.add_theme_color_override(state, UI.INK)
	ui.ornament(start, "flourish", Color("#aa6c29"))
	if demo:
		start.text = "选择章节"

func _start_route() -> void:
	if demo:
		chapter_requested.emit(first)
	else:
		resume_requested.emit()

func shift(step: int) -> void:
	if night or gesture.active():
		return
	var next := clampi(first + step, 0, World.LAST_PAGE)
	if next != first:
		first = next
		first_changed.emit(first)
		_update_range()
	if _slide:
		_slide.kill()
	if _page == first:
		return
	_slide = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_slide.tween_method(_set_page, _page, float(first), 0.26 if step else 0.18)

func _set_page(value: float) -> void:
	if _page == value:
		return
	_page = value
	world.place_islands(_page)
	_sync_markers()

func _sync_markers() -> void:
	for index in markers.keys():
		if not world.islands.has(index):
			hud.remove_child(markers[index])
			markers[index].queue_free()
			markers.erase(index)
	for index in world.islands:
		if not markers.has(index):
			_make_marker(index)
		var item := markers[index]
		var radius := world.screen_radii[index]
		var tag := item.get_node("Tag") as Panel
		var visibility := 1.0 if night else World.edge_scale(index - clampf(_page, 0, World.LAST_PAGE))
		item.size.y = radius * 2.0 + 71
		tag.position.y = radius * (1.17 + 0.83 * visibility) - 4.0
		tag.scale = Vector2.ONE * lerpf(0.65, 1.0, visibility)
		item.modulate.a = visibility
	_update_labels()

func _update_range() -> void:
	if not night:
		previous.disabled = first == 0
		following.disabled = first == World.LAST_PAGE
		previous.modulate.a = 0.4 if previous.disabled else 1.0
		following.modulate.a = 0.4 if following.disabled else 1.0
		route_range.text = "%02d – %02d  /  %02d" % [first + 1, first + World.DAY.size(), Catalog.FIRST_AI]

func _make_marker(index: int) -> void:
	var w := 202.0 if night else 186.0
	var radius := world.screen_radii[index]
	var entry := ui.button(hud, "Chapter%d" % index, Rect2(0, 0, w, radius * 2.0 + 71),
		chapter_requested.emit.bind(index), 16, CREAM, Color.TRANSPARENT)
	markers[index] = entry
	entry.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	var tag := _pill(entry, Rect2(0, radius * 2 - 4, w, 69), DEEP, 20)
	tag.name = "Tag"
	tag.pivot_offset.x = w * 0.5
	var count := Catalog.main_level_count(index)
	var complete := counts[index] == count
	var badge := _pill(tag, Rect2(10, 13, 43, 43), GOLD if complete else Color("#fffae6"), 22)
	var no := ui.label(badge, Rect2(0, 0, 43, 43), 18, UI.INK, true)
	no.text = "%02d" % (index + 1)
	var title := ui.label(tag, Rect2(56, 4, w-62, 34), 21, CREAM, true)
	title.text = Catalog.chapter_title(index)
	var skill := ui.label(tag, Rect2(54, 35, w - 57, 26), 14 if _touch else 13, GOLD, true)
	skill.text = "%s  %d/%d" % [Catalog.chapter_subtitle(index), counts[index], count]
	entry.accessibility_name = "%s，%s" % [title.text, skill.text]
	entry.mouse_entered.connect(_hover.bind(index, true))
	entry.mouse_exited.connect(_hover.bind(index, false))
	entry.focus_entered.connect(_hover.bind(index, true))
	entry.focus_exited.connect(_hover.bind(index, false))

func _hover(index: int, active: bool) -> void:
	if not markers.has(index) or (active and gesture.dragging()):
		return
	if active:
		world.focus = index
	elif world.focus == index:
		world.focus = -1
	var label: Panel = markers[index].get_node("Tag")
	label.add_theme_stylebox_override("panel", ui.style(AQUA if active else DEEP,
		20, GOLD if active else Color("#fff3c874"), 2 if active else 1))

func _update_labels() -> void:
	for index in markers:
		var button := markers[index]
		button.position = (world.projected(index) - Vector2(button.size.x / 2, world.screen_radii[index] * 1.17)).round()

func _process(_delta: float) -> void:
	if not is_node_ready():
		return
	world.cursor = ((stage.get_local_mouse_position() - World.CENTER) / World.CENTER).clamp(-Vector2.ONE, Vector2.ONE)
	sky.position = sky_corner - world.drift * 5.0
	_update_labels()

func _input(event: InputEvent) -> void:
	if not is_node_ready() or not is_instance_valid(greet):
		return
	if event is InputEventKey and event.pressed and not event.echo and not night:
		if event.keycode in [KEY_LEFT, KEY_RIGHT]:
			shift(-1 if event.keycode == KEY_LEFT else 1)
			get_viewport().set_input_as_handled()
	else:
		gesture.handle(event)

func _button_at(point: Vector2) -> Button:
	for item in markers.values():
		if item.modulate.a >= 0.5 and item.get_rect().has_point(point):
			return item
	return greet if greet.get_rect().has_point(point) else null

func _begin_drag() -> void:
	if world.focus >= 0:
		_hover(world.focus, false)
	if _slide:
		_slide.kill()
	_drag_from = _page

func _drag(dx: float) -> void:
	if night:
		return
	var page := clampf(_drag_from - dx / World.STATION_WIDTH, first - 1, first + 1)
	var edge := clampf(page, 0.0, World.LAST_PAGE)
	_set_page(edge + (page - edge) * 0.16)
