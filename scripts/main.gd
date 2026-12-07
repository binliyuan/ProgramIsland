extends Control

const IceExpeditionArt = preload("res://scripts/ice_expedition_art.gd")
const IceTrailAlignment = preload("res://assets/courses/ice_expedition/trail_alignment.gdshader")
const IceExpeditionScroll = preload("res://scripts/ice_expedition_scroll.gd")
const IceChapter = preload("res://scripts/ice_chapter.gd")
const CourseIsland = preload("res://scripts/course_island.gd")
const CRYSTAL_VIDEO := "res://assets/tutorials/crystal-collection.mp4"
const ANSWERS := [
	"前进 3 步。",
	"前进 2 步，右转，再前进 2 步。",
	"前进 2 步，收集晶体，再前进 2 步。",
	"循环 6 次，每次前进 1 步。",
	"前进 3 步，右转，前进 2 步，收集晶体，左转，前进 3 步。",
	"循环 5 次。前方可通行时前进 1 步，否则右转。",
	"循环 16 次。脚下有晶体时先收集，再判断前方。能通行就前进 1 步，否则右转。"
]
const RunResult = preload("res://scripts/run_result.gd")
const SCENE_BACKDROP = preload("res://assets/maps/aurora-observatory.png")
const COURSE_BACKGROUND = preload("res://assets/courses/background.jpg")
const AI_BACKGROUND = preload("res://assets/courses/ai_background.jpg")
const COURSE_LOGO = preload("res://assets/courses/logo.png")
const CppCourse = preload("res://scripts/cpp_course.gd")
const COURSES := ["图形化", "Python", "C++"]
const SAVE_KEYS := ["blocks_completed", "python_completed", "cpp_completed"]
const Landing = preload("res://scripts/landing.gd")
const BlockWorkspace = preload("res://scripts/block_workspace.gd")
const Board = preload("res://scripts/board.gd")
const Program = preload("res://scripts/program.gd")
const GUIDE := [
	["基础操作", "任务预览", "程序执行时，左侧场景会演示机器人的动作。道具、代码和步数会随运行更新。"],
	["基础操作", "通关判定", "收集关卡所需的全部晶体，再将机器人移动到金色信标。重置场景可以重新尝试。"],
	["程序结构", "顺序执行", "从上到下执行指令。先移动，再转向和再次移动，顺序会改变结果。"],
	["程序结构", "循环", "把需要重复的动作放在循环体里。循环次数表示执行循环体的次数。"],
	["程序结构", "条件分支", "条件为真时运行对应分支。可用「前方可通行」判断道路，或用「脚下有晶体」决定是否收集。"],
	["路径规划", "环线路径", "绕一圈回到原处的路线叫环线。方形环线可以写成「重复 4 次：前进 N 步，右转」。"],
	["路径规划", "折线路径", "左右交替转向会走出之字形。把「前进、右转、前进、左转」放进循环，就能一路折线推进。"],
	["路径规划", "U型路径", "走出去、横跨、再折返回来，构成 U 形。U 型两岸步数常常相同，注意观察对称结构。"],
	["科考装备", "载具规则", "登乘雪橇后用驾驶积木移动。载人时被动移动不计步，但主动转向仍然计步。"],
	["科考装备", "五米原则", "南极科考规定与企鹅栖息地保持五米距离。栖息地及周围八格都不能落脚，需要绕行。"]
]
const SAVE := "user://progress.cfg"
const LEVELS := [
	{"name":"初入冰原", "skill":"顺序执行", "task":"沿冰雪栈道走到金色目标格。", "hint":"添加三次「前进」。", "map":["S--G"], "goal":Vector2i(3,0)},
	{"name":"紫晶石拱", "skill":"转向", "task":"在转角右转，再走到目标。", "hint":"前进两次，右转，再前进两次。", "map":["S--","..-","..G"], "goal":Vector2i(2,2)},
	{"name":"森谷寻踪", "skill":"收集", "task":"收集沿途的紫晶，再到达目标。", "hint":"走到紫晶格后使用「收集」。", "map":["S-*-G"], "goal":Vector2i(4,0)},
	{"name":"赤岩峡谷", "skill":"循环", "task":"用循环缩短程序，穿过长桥。", "hint":"循环 6 次，把「前进」放到循环里面。", "map":["S-----G"], "goal":Vector2i(6,0)},
	{"name":"林间叠瀑", "skill":"多段循环", "task":"穿过折线栈道，收集紫晶后抵达目标。", "hint":"前进三格，右转后前进两格，收集紫晶，再左转向东。", "map":["S---...","...-...","...*--G"], "goal":Vector2i(6,2)},
	{"name":"珊瑚潮池", "skill":"条件分支", "task":"在可通行时前进，否则右转。", "hint":"将前进和右转分别放在 if 和 else 下，再把判断放入循环。", "map":["S--","..-","..G"], "goal":Vector2i(2,2)},
	{"name":"紫晶之巅", "skill":"循环与条件", "task":"穿过栈道，收齐两枚晶体并返回信标。", "hint":"在循环内先判断脚下有无晶体，然后决定前进还是右转。", "map":["S-*---","G....-","---*--"], "goal":Vector2i(0,1)}
]
const COMMANDS := {
	"前进":"move()", "左转":"left()", "右转":"right()", "收集":"collect()",
	"跳跃":"jump()", "喂食":"feed()", "拍照":"snap()",
	"登乘":"board()", "下橇":"disembark()",
	"驾驶前进":"vehicle_forward(1)", "驾驶左转":"vehicle_left()", "驾驶右转":"vehicle_right()",
	"循环 3 次":"for i in range(3):", "前方可通行":"if can_move():",
	"脚下有晶体":"if on_crystal():", "否则":"else:"
}
const INK := Color("#183d48")
const MUTED := Color("#4f6769")
const TEAL := Color("#176858")
var root_box: VBoxContainer
var viewport: SubViewport
var board: Node3D
var status: Label
var run_metrics: Label
var playback_speed: OptionButton
var progress_label: Label
var editor: CodeEdit
var terminal: Label
var execution_log: PackedStringArray = []
var code_font_size := 16
var block_list: BlockWorkspace
var block_indent: SpinBox
var repeat_count: SpinBox
var tabs: TabContainer
var run_button: Button
var next_button: Button
var level_index := 0
var blocks: Array[String] = []
var block_history: Array[Array] = []
var block_history_index := 0
var undo_button: Button
var redo_button: Button
var block_font_size := 16
var drafts := {}
var completed := {}
var completed_by_mode: Array[Array] = [[], [], []]
var course := 0
var chapter_slide := 0
var revision := 0
var best_stars := 1
var stars_by_level := {}
var chapter := 0


func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SAVE) == OK:
		for index in settings.get_value("journey", "completed", []):
			completed[index] = true
		for index in SAVE_KEYS.size():
			var fallback := completed.keys() if index == 0 and not settings.has_section_key("journey", SAVE_KEYS[1]) else []
			completed_by_mode[index] = settings.get_value("journey", SAVE_KEYS[index], fallback)
		course = clampi(settings.get_value("journey", "course", 0), 0, COURSES.size() - 1)
		stars_by_level = settings.get_value("journey", "stars", {})
	show_landing()

func show_landing() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var landing := Landing.new()
	add_child(landing)
	landing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	landing.adventure_requested.connect(show_map)

func style(fill: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		result.set_content_margin(side, padding)
	return result

func label(parent: Node, words: String, font_size: int, color := INK) -> Label:
	var result := Label.new()
	result.text = words
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result

func button(parent: Node, words: String, action: Callable, primary := false) -> Button:
	var result := Button.new()
	result.text = words
	result.custom_minimum_size.y = 36
	result.add_theme_font_size_override("font_size", 16)
	var color := Color.WHITE if primary else INK
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		result.add_theme_color_override(state, color)
	result.add_theme_stylebox_override("normal", style(TEAL if primary else Color("#e9f1ed"), 9, 8))
	result.add_theme_stylebox_override("hover", style(Color("#217a68") if primary else Color("#dae9e3"), 9, 8))
	parent.add_child(result)
	result.pressed.connect(action)
	return result

func row(parent: Node) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", 10)
	parent.add_child(result)
	return result

func column(parent: Node, spacing := 10) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", spacing)
	parent.add_child(result)
	return result

func panel(parent: Node, fill := Color("#ffffff"), padding := 20) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", style(fill, 16, padding))
	parent.add_child(result)
	return result

func expand(control: Control) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func base(section: String) -> HBoxContainer:
	revision += 1
	board = null
	editor = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var background := ColorRect.new()
	background.color = Color("#f1f5ee")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margins := MarginContainer.new()
	add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 24)
	root_box = column(margins, 16)
	var top := row(root_box)
	var brand := label(top, "编程岛  /  " + section, 21)
	expand(brand)
	progress_label = label(top, progress_text(), 16, MUTED)
	return top

func progress_text() -> String:
	var wins := completed_by_mode[course].size()
	var total := LEVELS.size() - 1
	for index in IceChapter.CHAPTER_COUNT:
		total += IceChapter.chapter_level_count(index)
	return "总关卡 %d/%d   能量 %d/%d" % [wins, total, wins * 3, total * 3]

func switch_course(index: int) -> void:
	if is_instance_valid(editor):
		remember()
		editor = null
	course = index
	save_progress()
	show_map()

func page_background(texture: Texture2D) -> void:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	move_child(picture, 1)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func screen_logo(parent: Control) -> void:
	var logo := TextureRect.new()
	logo.texture = COURSE_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(108, 46)
	parent.add_child(logo)

func map_button(parent: Node, caption: String, action: Callable, fill: Color) -> Button:
	var item := button(parent, caption, action)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		item.add_theme_color_override(state, Color.WHITE)
	item.add_theme_stylebox_override("normal", style(fill, 22, 10))
	item.add_theme_stylebox_override("hover", style(fill.lightened(0.12), 22, 10))
	item.add_theme_stylebox_override("pressed", style(fill.darkened(0.12), 22, 10))
	return item

func shift_chapters(delta: int) -> void:
	chapter_slide = clampi(chapter_slide + delta, 0, LEVELS.size() - 4)
	show_map()

const ISLAND_ACCENTS := [
	Color("#91d5ff"), Color("#dab0ff"), Color("#a7e3b9"), Color("#ffc08e"),
	Color("#9ce6bd"), Color("#7fe6e2"), Color("#d0b2ff")
]
func show_map() -> void:
	if is_instance_valid(editor):
		remember()
	var top := base("探索地图")
	page_background(COURSE_BACKGROUND)
	for child in top.get_children():
		child.hide()
	var header := panel(top, Color("#242740"), 8)
	expand(header)
	var navigation := row(header)
	screen_logo(navigation)
	var spacer := Control.new()
	expand(spacer)
	navigation.add_child(spacer)
	for index in COURSES.size():
		map_button(navigation, COURSES[index], switch_course.bind(index),
			Color("#386be0") if course == index else Color("#171a31"))
	spacer = Control.new()
	expand(spacer)
	navigation.add_child(spacer)
	map_button(navigation, "知识库", open_guide, Color("#333956"))
	map_button(navigation, "我的成就", open_achievements, Color("#333956"))
	map_button(navigation, "首页", show_landing, Color("#333956"))
	var intro := row(root_box)
	var heading := column(intro, 4)
	expand(heading)
	var title := label(heading, "浮岛航线", 44, Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color("#263f73"))
	title.add_theme_constant_override("shadow_offset_y", 3)
	label(heading, "穿过七座浮岛，解锁新的编程本领。", 17, Color("#1d365e"))
	var badge := panel(intro, Color("#182743"), 12)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_label = label(badge, progress_text(), 16, Color("#e4eeff"))
	var space_above := Control.new()
	space_above.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(space_above)
	var strip := row(root_box)
	strip.add_theme_constant_override("separation", 14)
	var previous := map_button(strip, ("‹" if OS.has_feature("web") else "❮"), shift_chapters.bind(-1), Color("#23273f"))
	previous.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	previous.disabled = chapter_slide == 0
	var course_wins := completed_by_mode[course]
	for index in range(chapter_slide, mini(chapter_slide + 4, LEVELS.size())):
		var level: Dictionary = LEVELS[index]
		var accessible := index == 0 or course_wins.has(index - 1) or course_wins.has(index)
		var is_next := accessible and not course_wins.has(index)
		var hue: Color = Color("#ffce83") if is_next else ISLAND_ACCENTS[index]
		var island_button := button(strip, "", show_ice_chapter if index == 0 else open_level.bind(index))
		expand(island_button)
		island_button.disabled = not accessible
		island_button.tooltip_text = level.name if accessible else "完成上一座浮岛后解锁"
		var transparent := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			island_button.add_theme_stylebox_override(state, transparent)
		var stack := VBoxContainer.new()
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		island_button.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		stack.add_theme_constant_override("separation", 5)
		island_button.custom_minimum_size.y = 356
		var station := label(stack, "第 %02d 站" % (index + 1), 14, hue)
		var island := CourseIsland.new()
		island.variant_index = index
		island.locked = not accessible
		island.mouse_filter = Control.MOUSE_FILTER_IGNORE
		island.custom_minimum_size.y = 215
		stack.add_child(island)
		var title_label := label(stack, level.name, 25, Color.WHITE)
		var skill := label(stack, level.skill, 15, Color("#e8f2ff"))
		var status := "已探索" if course_wins.has(index) else ("进入岛屿" if accessible else "待解锁")
		var status_label := label(stack, status, 14, hue)
		for caption in [station, title_label, skill, status_label]:
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.add_theme_color_override("font_outline_color", Color("#213655"))
			caption.add_theme_constant_override("outline_size", 5)
		if accessible:
			island_button.focus_entered.connect(func(): title_label.modulate = Color("#ffce83"))
			island_button.focus_exited.connect(func(): title_label.modulate = Color.WHITE)
	var following := map_button(strip, ("›" if OS.has_feature("web") else "❯"), shift_chapters.bind(1), Color("#23273f"))
	following.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	following.disabled = chapter_slide == LEVELS.size() - 4
	var space_below := Control.new()
	space_below.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(space_below)
	var footer := HBoxContainer.new()
	root_box.add_child(footer)
	var start_space := Control.new()
	expand(start_space)
	footer.add_child(start_space)
	map_button(footer, "AI 实验室", show_ai_course, Color("#398ccf"))
	var end_space := Control.new()
	expand(end_space)
	footer.add_child(end_space)
	var start := 1
	while start < LEVELS.size() - 1 and course_wins.has(start):
		start += 1
	var resume := open_chapter.bind(chapter) if first_chapter_done() else open_chapter.bind(0)
	map_button(footer, "开始学习" if course_wins.is_empty() else "继续学习", resume, Color("#a15719"))

func chapter_completed(chapter_index: int) -> int:
	var wins := 0
	var count := IceChapter.chapter_level_count(chapter_index)
	for number in range(1, count + 1):
		wins += int(completed_by_mode[course].has(IceChapter.level_id(number, chapter_index)))
	return wins

func next_chapter_level(chapter_index: int) -> int:
	var count := IceChapter.chapter_level_count(chapter_index)
	for number in range(1, count + 1):
		if not completed_by_mode[course].has(IceChapter.level_id(number, chapter_index)):
			return number
	return count

## 第一章是否全部通过（用于解锁第二章）
func first_chapter_done() -> bool:
	return chapter_completed(0) == IceChapter.chapter_level_count(0)

func chapter_unlocked(chapter_index: int) -> bool:
	return chapter_index == 0 or first_chapter_done()

func open_chapter(chapter_index: int) -> void:
	chapter = clampi(chapter_index, 0, IceChapter.CHAPTER_COUNT - 1)
	show_ice_chapter()

func show_ice_chapter() -> void:
	if is_instance_valid(editor):
		remember()
	var title := IceChapter.chapter_title(chapter)
	var top := base(title)
	get_child(0).color = Color("#152743")
	for child in top.get_children():
		child.hide()
	map_button(top, "‹ 浮岛航线", show_map, Color("#253b5e"))
	var heading := column(top, 2)
	expand(heading)
	label(heading, title, 29, Color.WHITE)
	label(heading, IceChapter.chapter_subtitle(chapter), 14, Color("#9fc0e8"))
	# 章节切换标签
	var tabs := row(top)
	tabs.add_theme_constant_override("separation", 8)
	for index in IceChapter.CHAPTER_COUNT:
		var unlocked := chapter_unlocked(index)
		var active := index == chapter
		var fill := Color("#3f74d8") if active else Color("#24375c")
		var tab := map_button(tabs, "%s 第%d章" % ["●" if active else "○", index + 1], open_chapter.bind(index), fill)
		tab.disabled = not unlocked
		tab.tooltip_text = "" if unlocked else "完成第一章后解锁"
	var count := IceChapter.chapter_level_count(chapter)
	var wins := chapter_completed(chapter)
	var badge := label(top, "本章 %d / %d    能量 %d / %d" % [wins, count, wins * 3, count * 3], 16, Color("#ffce83"))
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var scroll := IceExpeditionScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(scroll)
	var strip := HBoxContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation", 0)
	scroll.add_child(strip)
	var tiles: Array[TextureRect] = []
	var first_unfinished := next_chapter_level(chapter)
	var chapter_count := IceChapter.chapter_level_count(chapter)
	for index in chapter_count:
		var number := index + 1
		var art := TextureRect.new()
		art.name = "Expedition%02d" % number
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(art)
		tiles.append(art)
		var id := IceChapter.level_id(number, chapter)
		var done := completed_by_mode[course].has(id)
		var available := done or number <= first_unfinished
		var caption := "%02d  %s%s" % [number, IceChapter.location_name(number), " ✓" if done else ""]
		var color := Color("#17655c") if done else (Color("#a65b23") if available else Color("#263f66de"))
		var pin := map_button(art, caption, open_level.bind(id), color)
		pin.add_theme_font_size_override("font_size", 20)
		pin.custom_minimum_size.y = 42
		pin.disabled = not available
		pin.add_theme_color_override("font_disabled_color", Color("#e2efff"))
		pin.add_theme_stylebox_override("disabled", style(color, 17, 12))
		pin.tooltip_text = caption if available else "完成上一关后解锁"
		pin.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		var half_width := pin.get_combined_minimum_size().x * 0.5
		pin.offset_left = -half_width
		pin.offset_right = half_width
		pin.offset_top = -67
		pin.offset_bottom = -25
	var resize_tiles := func():
		for art in tiles:
			art.custom_minimum_size = Vector2(maxf(scroll.size.x, scroll.size.y * 16.0 / 9.0), scroll.size.y)
	scroll.resized.connect(resize_tiles)

	var footer := row(root_box)
	var page_step := func(direction: int):
		var width := tiles[0].custom_minimum_size.x
		if width > 0.0:
			var current := roundi(scroll.scroll_horizontal / width)
			scroll.glide_to((current + direction) * roundi(width))
	scroll.drag_finished.connect(page_step.bind(0))
	scroll.scroll_ended.connect(page_step.bind(0))
	var previous := map_button(footer, "‹ 上一关", page_step.bind(-1), Color("#253b5e"))
	var indicator := label(footer, "", 16, Color("#d5e6ff"))
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand(indicator)
	var following := map_button(footer, "下一关 ›", page_step.bind(1), Color("#253b5e"))
	var visible_index := [-1]
	var update_controls := func(_value: float):
		var width := tiles[0].custom_minimum_size.x
		if width <= 0.0:
			return
		var index := clampi(floori((scroll.scroll_horizontal + scroll.size.x * 0.5) / width), 0, tiles.size() - 1)
		if visible_index[0] != index:
			visible_index[0] = index
			for tile_index in tiles.size():
				var tile := tiles[tile_index]
				if absi(tile_index - index) > 1:
					tile.texture = null
				elif tile.texture == null:
					var path := "res://assets/courses/ice_expedition/level-%02d.jpg" % (tile_index + 1)
					if ResourceLoader.exists(path):
						tile.texture = load(path)
						var aligned := ShaderMaterial.new()
						aligned.shader = IceTrailAlignment
						var seam: Vector4 = IceExpeditionArt.TRAIL_EDGES[tile_index]
						aligned.set_shader_parameter("entry", Vector2(seam.x, seam.y))
						aligned.set_shader_parameter("exit", Vector2(seam.z, seam.w))
						tile.material = aligned
		indicator.text = "%02d / %02d   %s  ·  左右拖动地图" % [
			index + 1, IceChapter.chapter_level_count(chapter),
			IceChapter.location_name_id(IceChapter.level_id(index + 1, chapter))]
		previous.disabled = scroll.scroll_horizontal == 0
		following.disabled = scroll.scroll_horizontal >= scroll.get_h_scroll_bar().max_value - scroll.get_h_scroll_bar().page - 1.0
	scroll.get_h_scroll_bar().value_changed.connect(update_controls)
	map_button(footer, "继续学习",
		open_level.bind(IceChapter.level_id(first_unfinished, chapter)), Color("#a65b23"))
	await get_tree().process_frame
	if not is_instance_valid(scroll):
		return
	resize_tiles.call()
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_horizontal = (first_unfinished - 1) * roundi(tiles[0].custom_minimum_size.x)
		update_controls.call(0.0)

func show_ice_levels(section: int, first: int) -> void:
	var sections: Array = IceChapter.chapter_sections(chapter)
	var counts: Array = IceChapter.chapter_counts(chapter)
	var dialog := learning_dialog(sections[section], Vector2i(620, 300))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	dialog.add_child(grid)
	var first_unfinished := next_chapter_level(chapter)
	for ordinal in counts[section]:
		var number: int = first + ordinal
		var id := IceChapter.level_id(number, chapter)
		var won := completed_by_mode[course].has(id)
		var choice := map_button(grid, "%02d  %s%s" % [number,
			IceChapter.location_name_id(id), " ✓" if won else ""], func():
			dialog.queue_free()
			open_level(id)
		, Color("#245c63") if won else Color("#344e7a"))
		expand(choice)
		choice.disabled = not won and number > first_unfinished
	dialog.popup_centered()

func level_data(index: int) -> Dictionary:
	if index >= IceChapter.CRISIS_BASE_ID:
		return IceChapter.build_id(index)
	if index >= IceChapter.FIRST_NEW_ID:
		return IceChapter.build_id(index)
	return LEVELS[index]

func show_ai_course() -> void:
	var top := base("AI 章节")
	page_background(AI_BACKGROUND)
	button(top, "返回编程课程", show_map)
	var lesson := column(panel(root_box))
	label(lesson, "数据标注 · 灯塔观测", 28)
	label(lesson, "根据观测说明为每条记录选择标签。提交后检查标签是否一致。", 17, MUTED)
	var categories := ["太阳能", "风能", "潮汐能"]
	var records := [
		["光伏板在正午输出达到峰值", 0],
		["风轮转速随海风增大而提高", 1],
		["涨潮时水轮机输出达到峰值", 2],
		["云层遮挡后光伏板的输出下降", 0],
		["夜间近岸风轮仍在运转", 1]
	]
	var choices: Array[OptionButton] = []
	var feedback: Array[Label] = []
	for record in records:
		var entry := row(lesson)
		expand(label(entry, record[0], 16))
		var picker := OptionButton.new()
		picker.add_item("请选择标签")
		for category in categories:
			picker.add_item(category)
		entry.add_child(picker)
		choices.append(picker)
		var result := label(entry, "", 15, MUTED)
		result.custom_minimum_size.x = 105
		feedback.append(result)
	var summary := label(lesson, "", 17, TEAL)
	button(lesson, "提交标注", func():
		var accuracy := 0
		for index in records.size():
			var answer: int = records[index][1]
			var selected := choices[index].selected
			if selected == answer + 1:
				accuracy += 1
				feedback[index].text = "正确"
			elif selected == 0:
				feedback[index].text = "尚未标注"
			else:
				feedback[index].text = "应选" + categories[answer]
		summary.text = "正确 %d/%d" % [accuracy, records.size()]
		if accuracy == records.size():
			var settings := ConfigFile.new()
			settings.load(SAVE)
			settings.set_value("ai", "labeling_completed", true)
			summary.text += " · 已完成数据标注" if settings.save(SAVE) == OK else " · 本地进度写入失败"
	, true)
	var settings := ConfigFile.new()
	if settings.load(SAVE) == OK and settings.get_value("ai", "labeling_completed", false):
		summary.text = "已完成数据标注，可再次练习。"

func learning_dialog(title: String, size: Vector2i) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.get_cancel_button().hide()
	dialog.get_ok_button().text = "关闭"
	dialog.min_size = size
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	return dialog

func open_guide() -> void:
	var dialog := learning_dialog("知识库", Vector2i(620, 390))
	var body := column(dialog)
	var selectors := row(body)
	var language := OptionButton.new()
	for caption in COURSES:
		language.add_item(caption)
	language.select(course)
	selectors.add_child(language)
	var category := OptionButton.new()
	for title in ["全部", "基础操作", "程序结构", "路径规划", "科考装备"]:
		category.add_item(title)
	selectors.add_child(category)
	var layout := row(body)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var topics := ItemList.new()
	topics.custom_minimum_size = Vector2(180, 250)
	layout.add_child(topics)
	var article := label(layout, "", 17, Color.WHITE)
	article.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expand(article)
	var show_topic := func(index: int):
		var entry: Array = GUIDE[int(topics.get_item_metadata(index))]
		var example := ""
		match entry[1]:
			"顺序执行":
				example = "move() → right() → move()" if language.selected == 1 else "前进 → 右转 → 前进"
			"循环":
				example = "for i in range(3):\n    move()" if language.selected == 1 else "循环 3 次：\n    前进"
			"条件分支":
				example = "if can_move():\n    move()\nelse:\n    right()" if language.selected == 1 else "如果前方可通行：\n    前进\n否则：\n    右转"
		if language.selected == 2:
			match entry[1]:
				"顺序执行":
					example = "coder.forward(1);\nright();\ncoder.forward(1);"
				"循环":
					example = "for (int i = 0; i < 3; ++i) {\n    coder.forward(1);\n}"
				"条件分支":
					example = "if (can_move()) {\n    coder.forward(1);\n} else {\n    right();\n}"
		article.text = "%s\n\n%s" % [entry[1], entry[2]]
		if not example.is_empty():
			article.text += "\n\n" + example
	var filter_topics := func(_index: int):
		topics.clear()
		for index in GUIDE.size():
			if category.selected == 0 or GUIDE[index][0] == category.get_item_text(category.selected):
				topics.add_item(GUIDE[index][1])
				topics.set_item_metadata(topics.item_count - 1, index)
		topics.select(0)
		show_topic.call(0)
	topics.item_selected.connect(show_topic)
	category.item_selected.connect(filter_topics)
	language.item_selected.connect(func(_index: int): show_topic.call(topics.get_selected_items()[0]))
	filter_topics.call(0)
	dialog.popup_centered()

func open_achievements() -> void:
	var dialog := learning_dialog("我的成就", Vector2i(420, 280))
	var body := column(dialog)
	var modes := TabContainer.new()
	modes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(modes)
	for index in completed_by_mode.size():
		var overview := column(modes)
		overview.name = COURSES[index]
		var wins := completed_by_mode[index].size()
		var total_levels := LEVELS.size() + IceChapter.LEVEL_COUNT - 1
		var unlocked := int(wins >= 1) + int(wins >= 3) + int(wins >= total_levels)
		label(overview, "达成成就  %d / 3" % unlocked, 18, Color.WHITE)
		for achievement in [["初次航行", 1], ["稳定巡航", 3], ["航线全通", total_levels]]:
			label(overview, "%s   %s   %d/%d" % [
				"已达成" if wins >= achievement[1] else "进行中", achievement[0],
				mini(wins, achievement[1]), achievement[1]], 16, Color.WHITE)
	dialog.popup_centered()

func open_level(index: int) -> void:
	if is_instance_valid(editor):
		remember()
	level_index = index
	chapter = IceChapter.chapter_of_id(index)
	var level := level_data(index)
	var chapter_number := IceChapter.level_number(index)
	var top := base(COURSES[course] + "训练区")
	get_child(0).color = Color("#1a1c30")
	var brand := top.get_child(0) as Label
	brand.add_theme_color_override("font_color", Color.WHITE)
	progress_label.add_theme_color_override("font_color", Color("#d4def7"))
	button(top, "知识库", open_guide)
	if chapter_number > 0:
		var section := IceChapter.section_for(chapter_number)
		button(top, "关卡 %d/%d" % [chapter_number - section.y + 1,
			IceChapter.chapter_counts(chapter)[section.x]],
			show_ice_levels.bind(section.x, section.y))
		button(top, "返回章节", show_ice_chapter)
	else:
		button(top, "返回地图", show_map)
	var header := row(root_box)
	var briefing := column(header, 3)
	expand(briefing)
	label(briefing, "%02d  %s" % [chapter_number if chapter_number > 0 else index + 1, IceChapter.location_name_id(index) if chapter_number > 0 else level.name], 28, Color.WHITE)
	label(briefing, level.task, 17, Color("#c8d3ed"))
	var layout := row(root_box)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left_panel := panel(layout, Color.WHITE, 14)
	expand(left_panel)
	left_panel.size_flags_stretch_ratio = 0.72
	var left := column(left_panel)
	var board_header := row(left)
	expand(label(board_header, "任务场景", 18))
	run_metrics = label(board_header, "", 14, MUTED)
	var preview := PanelContainer.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size.y = 220
	preview.clip_contents = true
	left.add_child(preview)
	var scenery := TextureRect.new()
	scenery.texture = SCENE_BACKDROP
	scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(scenery)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	preview.add_child(frame)
	frame.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			board.orbit(event.relative.x)
	)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(viewport)
	reset_board()
	update_metrics(0, 0, 0, board.gems.size())
	status = label(left, "等待运行", 16, TEAL)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var board_actions := row(left)
	button(board_actions, "重置场景", reset_run)
	button(board_actions, "提示", func(): status.text = level.hint)
	playback_speed = OptionButton.new()
	for multiplier in [1, 2, 4]:
		playback_speed.add_item("%d×" % multiplier, multiplier)
	board_actions.add_child(playback_speed)
	var next_action := show_map
	var next_caption := "返回地图"
	if chapter_number > 0:
		next_action = show_ice_chapter
		next_caption = "返回章节"
		if chapter_number < IceChapter.chapter_level_count(chapter):
			next_action = open_level.bind(IceChapter.level_id(chapter_number + 1, chapter))
			next_caption = "下一关"
	elif index + 1 < LEVELS.size():
		next_action = open_level.bind(index + 1)
		next_caption = "下一关"
	next_button = button(board_actions, next_caption, next_action, true)
	next_button.visible = false
	var right_panel := panel(layout, Color("#f8f9fc"), 0)
	expand(right_panel)
	var right := column(right_panel, 0)
	tabs = TabContainer.new()
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(tabs)
	var block_area := row(tabs)
	block_area.name = "积木"
	block_area.add_theme_constant_override("separation", 0)
	var rail := column(panel(block_area, Color.WHITE, 6))
	var tools_pane := column(panel(block_area, Color("#e7eefb"), 12), 8)
	tools_pane.get_parent().custom_minimum_size.x = 195
	var tool_header := label(tools_pane, "Coder", 17, Color("#3e538a"))
	var commands := column(tools_pane, 7)
	var controls := column(tools_pane, 7)
	var science := column(tools_pane, 7)
	controls.hide()
	science.hide()
	map_button(rail, "Coder", func():
		commands.show()
		controls.hide()
		science.hide()
		tool_header.text = "Coder"
	, Color("#4b61db"))
	map_button(rail, "科考", func():
		science.show()
		commands.hide()
		controls.hide()
		tool_header.text = "科考装备"
	, Color("#2f9e8f"))
	map_button(rail, "控制", func():
		controls.show()
		commands.hide()
		science.hide()
		tool_header.text = "控制"
	, Color("#6679b9"))
	for command: String in COMMANDS:
		var action := command
		var pane := commands
		if command in ["循环 3 次", "前方可通行", "脚下有晶体", "否则"]:
			pane = controls
		elif command in ["跳跃", "喂食", "拍照", "登乘", "下橇",
				"驾驶前进", "驾驶左转", "驾驶右转"]:
			pane = science
		var caption := ("Coder   前进 ▼   1 步" if OS.has_feature("web") else "Coder   前进 ▾   1 步") if command == "前进" else ("循环" if command == "循环 3 次" else command)
		var flood := Color("#2f9e8f") if pane == science else Color("#4d63e3")
		var tile := map_button(pane, caption, add_block.bind(action), flood)
		tile.set_drag_forwarding(func(_position: Vector2):
			if block_list.locked:
				return null
			var drag_label := Label.new()
			drag_label.text = caption
			tile.set_drag_preview(drag_label)
			return {"command": action}
		, Callable(), Callable())
	var depth_row := row(controls)
	label(depth_row, "缩进", 14, MUTED)
	block_indent = SpinBox.new()
	block_indent.max_value = 8
	depth_row.add_child(block_indent)
	var loop_row := row(controls)
	label(loop_row, "循环次数", 14, MUTED)
	repeat_count = SpinBox.new()
	repeat_count.min_value = 1
	repeat_count.max_value = 99
	repeat_count.value = 3
	loop_row.add_child(repeat_count)
	var canvas := column(block_area, 0)
	expand(canvas)
	block_list = BlockWorkspace.new()
	block_list.item_activated.connect(edit_block_steps)
	block_list.movement_selected.connect(change_movement)
	block_list.block_reordered.connect(reorder_blocks)
	block_list.block_inserted.connect(add_block)
	block_list.delete_requested.connect(delete_block)
	block_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block_list.custom_minimum_size = Vector2(210, 150)
	canvas.add_child(block_list)
	var workspace_tools := row(canvas)
	workspace_tools.alignment = BoxContainer.ALIGNMENT_END
	undo_button = button(workspace_tools, ("撤销" if OS.has_feature("web") else "↶"), restore_blocks.bind(-1))
	undo_button.tooltip_text = "撤销"
	redo_button = button(workspace_tools, ("重做" if OS.has_feature("web") else "↷"), restore_blocks.bind(1))
	redo_button.tooltip_text = "重做"
	button(workspace_tools, "⊕", zoom_blocks.bind(2)).tooltip_text = "放大"
	button(workspace_tools, "⊖", zoom_blocks.bind(-2)).tooltip_text = "缩小"
	button(workspace_tools, "◎", zoom_blocks.bind(0)).tooltip_text = "恢复缩放"
	button(workspace_tools, "删除", delete_block)
	button(workspace_tools, "清空", clear_blocks)
	block_list.set_zoom(float(block_font_size) / 16.0)
	var code_panel := panel(tabs, Color("#171d32"), 11)
	var python := column(code_panel)
	code_panel.name = COURSES[course] if course != 0 else "Python"
	editor = CodeEdit.new()
	editor.placeholder_text = "// 点击指令卡，或在这里编写 C++" if course == 2 else "# 点击指令卡，或在这里编写 Python"
	editor.gutters_draw_line_numbers = true
	editor.highlight_current_line = true
	editor.indent_automatic = true
	editor.indent_use_spaces = true
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.custom_minimum_size.y = 90
	editor.add_theme_stylebox_override("normal", style(Color("#191d30"), 4, 12))
	editor.add_theme_color_override("line_number_color", Color("#8196c5"))
	editor.add_theme_color_override("font_color", Color("#e4ecff"))
	editor.add_theme_color_override("current_line_color", Color("#263248"))
	editor.syntax_highlighter = make_code_highlighter()
	python.add_child(editor)
	editor.add_theme_font_size_override("font_size", code_font_size)
	var code_tools := row(python)
	code_tools.alignment = BoxContainer.ALIGNMENT_END
	button(code_tools, ("撤销" if OS.has_feature("web") else "↶"), func():
		if editor.editable:
			editor.undo()
	).tooltip_text = "撤销"
	button(code_tools, ("重做" if OS.has_feature("web") else "↷"), func():
		if editor.editable:
			editor.redo()
	).tooltip_text = "重做"
	button(code_tools, "⊕", zoom_code.bind(2)).tooltip_text = "放大"
	button(code_tools, "⊖", zoom_code.bind(-2)).tooltip_text = "缩小"
	button(code_tools, "◎", zoom_code.bind(0)).tooltip_text = "恢复缩放"
	button(code_tools, "复制", func(): DisplayServer.clipboard_set(editor.text)).tooltip_text = "复制代码"
	var library := column(panel(python, Color("#242e4b"), 10), 7)
	label(library, "Coder   ·   指令与例子", 15, Color("#9dbcf8"))
	var snippets := row(library)
	var examples := MenuButton.new()
	examples.text = "语法例子 ▼" if OS.has_feature("web") else "语法例子 ▾"
	for example in ["整数变量", "for 循环", "if / else 分支"]:
		examples.get_popup().add_item(example)
	examples.get_popup().id_pressed.connect(func(id: int): insert_snippet(language_example(id)))
	snippets.add_child(examples)
	# C++ 模式不支持科考装备指令，只列出通用指令
	var robot_commands: Array[String] = ["coder.forward(1)", "left()", "right()", "collect()"]
	var names: Array[String] = ["前进 1 步", "左转", "右转", "收集"]
	if course != 2:
		robot_commands.append_array(["jump()", "feed()", "snap()", "board()", "disembark()", "vehicle_forward(1)"])
		names.append_array(["跳跃", "喂食", "拍照", "登乘雪橇", "下橇", "驾驶前进"])
	for command_index in robot_commands.size():
		var command := robot_commands[command_index] + (";" if course == 2 else "")
		var tile := map_button(snippets, names[command_index], insert_snippet.bind(command), Color("#405d9c"))
		tile.tooltip_text = command
	if course == 1:
		var block_draft: Dictionary = drafts.get(Vector2i(0, level_index), {})
		var toolbar_import := button(code_tools, "导入积木", func():
			if editor.editable:
				editor.text = "\n".join(block_draft.get("blocks", []))
		)
		toolbar_import.disabled = block_draft.is_empty()
	var output := column(panel(python, Color("#1e263e"), 10), 4)
	label(output, "终端", 15, Color("#e2eaff"))
	var log_scroll := ScrollContainer.new()
	log_scroll.custom_minimum_size.y = 64
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	output.add_child(log_scroll)
	terminal = label(log_scroll, "等待运行", 14, Color("#bdd1fc"))
	terminal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expand(terminal)
	execution_log.clear()
	var draft: Dictionary = drafts.get(Vector2i(course, index), {})
	blocks.assign(draft.get("blocks", []))
	block_history.assign(draft.get("history", [blocks.duplicate()]))
	block_history_index = draft.get("history_index", 0)
	editor.text = draft.get("code", "")
	tabs.set_tab_hidden(1 if course == 0 else 0, true)
	tabs.current_tab = 0 if course == 0 else 1
	tabs.tabs_visible = false
	refresh_blocks()
	run_button = map_button(board_actions, "▶  运行程序", run_program, Color("#c56d25"))

func make_code_highlighter() -> CodeHighlighter:
	var syntax := CodeHighlighter.new()
	for keyword in ["for", "if", "else", "range", "int"]:
		syntax.add_keyword_color(keyword, Color("#dd9dff"))
	for command in ["coder", "forward", "left", "right", "collect", "can_move", "on_crystal"]:
		syntax.add_keyword_color(command, Color("#89dfff"))
	syntax.number_color = Color("#ffd388")
	syntax.symbol_color = Color("#a8c0ff")
	syntax.add_color_region("//" if course == 2 else "#", "", Color("#8399b7"), true)
	return syntax

func language_example(index: int) -> String:
	if course == 2:
		return [
			"int steps = 2;\ncoder.forward(steps);",
			"for (int i = 0; i < 2; ++i) {\n    coder.forward(1);\n}",
			"if (can_move()) {\n    coder.forward(1);\n} else {\n    right();\n}"
		][index]
	return [
		"steps = 2\ncoder.forward(steps)",
		"for i in range(2):\n    coder.forward(1)",
		"if can_move():\n    coder.forward(1)\nelse:\n    right()"
	][index]

func insert_snippet(source: String) -> void:
	if not editor.editable:
		return
	editor.grab_focus()
	var line := editor.get_line(editor.get_caret_line())
	var indentation := " ".repeat(line.length() - line.strip_edges(true, false).length())
	if not line.strip_edges().is_empty():
		editor.set_caret_column(line.length())
		source = "\n" + source
	source = source.replace("\n", "\n" + indentation) if not indentation.is_empty() else source
	editor.insert_text_at_caret(source)

func zoom_code(offset: int) -> void:
	code_font_size = 16 if offset == 0 else clampi(code_font_size + offset, 12, 28)
	editor.add_theme_font_size_override("font_size", code_font_size)

func insert_code(source: String) -> void:
	editor.grab_focus()
	editor.insert_text_at_caret(source)

func show_run_status(message: String) -> void:
	status.text = message
	if execution_log.is_empty():
		terminal.text = message
	else:
		terminal.text = "\n".join(execution_log) + "\n" + message

func log_step(step: String, step_number: int) -> void:
	var labels := {
		"move()": "前进 1 步", "left()": "左转", "right()": "右转", "collect()": "收集晶体",
		"jump()": "跳跃越过裂缝", "feed()": "喂食企鹅", "snap()": "拍照记录",
		"board()": "登乘雪橇", "disembark()": "下橇",
		"vehicle_forward()": "驾驶雪橇前进", "vehicle_left()": "雪橇左转",
		"vehicle_right()": "雪橇右转",
	}
	var description: String = labels.get(step, step)
	if execution_log.size() == 3:
		execution_log.remove_at(0)
	execution_log.append("%02d  %s" % [step_number, description])
	terminal.text = "\n".join(execution_log)

func remember() -> void:
	drafts[Vector2i(course, level_index)] = {
		"blocks": blocks.duplicate(),
		"history": block_history.duplicate(),
		"history_index": block_history_index,
		"code": editor.text
	}

func refresh_blocks() -> void:
	undo_button.disabled = block_history_index == 0
	redo_button.disabled = block_history_index + 1 >= block_history.size()
	block_list.clear()
	for index in blocks.size():
		var source := blocks[index]
		var command: Variant = COMMANDS.find_key(source.strip_edges())
		var caption := str(command) if command != null else source.strip_edges()
		if source.strip_edges().begins_with("coder.forward("):
			caption = "前进 %s 步" % source.get_slice("(", 1).get_slice(")", 0)
		if source.strip_edges().begins_with("for "):
			caption = "循环 %s 次" % source.get_slice("(", 1).get_slice(")", 0)
		var indent := source.length() - source.strip_edges().length()
		block_list.add_item("Coder   " + caption, indent >> 2)

func record_blocks() -> void:
	block_history.resize(block_history_index + 1)
	block_history.append(blocks.duplicate())
	block_history_index += 1
	refresh_blocks()

func restore_blocks(offset: int) -> void:
	if block_list.locked:
		return
	var target := block_history_index + offset
	if target < 0 or target >= block_history.size():
		return
	block_history_index = target
	blocks.assign(block_history[target])
	refresh_blocks()

func clear_blocks() -> void:
	if block_list.locked:
		return
	if not blocks.is_empty():
		blocks.clear()
		record_blocks()

func zoom_blocks(offset: int) -> void:
	block_font_size = 16 if offset == 0 else clampi(block_font_size + offset, 12, 28)
	block_list.set_zoom(float(block_font_size) / 16.0)

func add_block(command: String, at_index := -1) -> void:
	if block_list.locked:
		return
	var source: String = COMMANDS[command]
	if command == "前进":
		source = "coder.forward(1)"
	if command == "循环 3 次":
		source = "for i in range(%d):" % int(repeat_count.value)
	var insertion := blocks.size() if at_index < 0 else clampi(at_index, 0, blocks.size())
	blocks.insert(insertion, "    ".repeat(int(block_indent.value)) + source)
	record_blocks()
	block_list.select(insertion)
	if source.ends_with(":"):
		block_indent.value += 1

func change_movement(index: int, command: String) -> void:
	if block_list.locked:
		return
	var previous := blocks[index].strip_edges()
	if command == "前进" and (previous == "move()" or previous.begins_with("coder.forward(")):
		return
	var indent := blocks[index].length() - previous.length()
	var replacement: String = "coder.forward(1)" if command == "前进" else COMMANDS[command]
	if previous != replacement:
		blocks[index] = " ".repeat(indent) + replacement
		record_blocks()
		block_list.select(index)

func edit_selected_steps() -> void:
	var selection := block_list.get_selected_items()
	if not selection.is_empty():
		edit_block_steps(selection[0])

func edit_block_steps(index: int) -> void:
	if block_list.locked:
		return
	var source := blocks[index].strip_edges()
	if source != "move()" and not source.begins_with("coder.forward("):
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "前进步数"
	dialog.ok_button_text = "确认"
	dialog.get_cancel_button().text = "取消"
	var number := SpinBox.new()
	number.min_value = 1
	number.max_value = 99
	number.value = 1 if source == "move()" else int(source.get_slice("(", 1).get_slice(")", 0))
	dialog.add_child(number)
	dialog.confirmed.connect(func():
		number.apply()
		var indentation := blocks[index].length() - source.length()
		var replacement := " ".repeat(indentation) + "coder.forward(%d)" % int(number.value)
		if replacement != blocks[index]:
			blocks[index] = replacement
			record_blocks()
		block_list.select(index)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(240, 110))

func move_block(amount: int) -> void:
	var selection := block_list.get_selected_items()
	if selection.is_empty():
		return
	reorder_blocks(selection[0], selection[0] + amount)

func reorder_blocks(index: int, target: int) -> void:
	if block_list.locked:
		return
	if index != target and target >= 0 and target < blocks.size():
		var source: String = blocks.pop_at(index)
		blocks.insert(target, source)
		record_blocks()
		block_list.select(target)

func delete_block() -> void:
	if block_list.locked:
		return
	var selection := block_list.get_selected_items()
	if not selection.is_empty():
		blocks.remove_at(selection[0])
		record_blocks()

func reset_board() -> void:
	if is_instance_valid(board):
		viewport.remove_child(board)
		board.queue_free()
	board = Board.new()
	viewport.add_child(board)
	board.build(level_data(level_index), 0 if IceChapter.level_number(level_index) > 0 else level_index)

func update_metrics(collected: int, code_lines: int, moves: int, total_gems: int) -> void:
	run_metrics.text = "道具 %d/%d   代码 %d   步数 %d" % [collected, total_gems, code_lines, moves]

func set_execution_locked(locked: bool) -> void:
	run_button.disabled = locked
	block_list.locked = locked
	editor.editable = not locked

func reset_run() -> void:
	revision += 1
	reset_board()
	set_execution_locked(false)
	next_button.visible = false
	execution_log.clear()
	show_run_status("等待运行")
	update_metrics(0, 0, 0, board.gems.size())

func run_program() -> void:
	var source := "\n".join(blocks) if course == 0 else editor.text
	var comment := "//" if course == 2 else "#"
	var has_instruction := false
	for line in source.split("\n"):
		if not line.get_slice(comment, 0).strip_edges().is_empty():
			has_instruction = true
			break
	if not has_instruction:
		var notice := AcceptDialog.new()
		notice.title = "提示"
		notice.dialog_text = "代码不能为空!"
		notice.ok_button_text = "确认"
		notice.confirmed.connect(notice.queue_free)
		notice.canceled.connect(notice.queue_free)
		add_child(notice)
		notice.popup_centered(Vector2i(320, 135))
		return
	reset_run()
	set_execution_locked(true)
	var current := revision
	var program := Program.new()
	if course == 2:
		var translated := CppCourse.translate(source)
		if translated.has("error"):
			show_run_status(translated.error)
			set_execution_locked(false)
			return
		source = translated.source
	var level_entry := level_data(level_index)
	program.run(source, board.tiles, board.gems, board.animals, board.vehicle_cell,
		{"start": board.start_cell, "vehicle_tiles": board.vehicle_tiles})
	var total_gems: int = board.gems.size()
	var moves := 0
	update_metrics(0, program.rows.size(), moves, total_gems)
	var executed := 0
	for step: String in program.steps:
		executed += 1
		log_step(step, executed)
		status.text = "正在执行  " + step
		var before: Vector2i = board.robot_position
		var speed := float(playback_speed.get_selected_id())
		board.animate(step, speed)
		while revision == current and board.is_acting:
			await get_tree().process_frame
		if revision != current:
			return
		if before != board.robot_position:
			moves += 1
		update_metrics(total_gems - board.gems.size(), program.rows.size(), moves, total_gems)
	set_execution_locked(false)
	var collected: int = total_gems - program.gems.size()
	var failure: String = program.error
	if failure.is_empty() and not program.gems.is_empty():
		failure = "未完成收集任务哦~"
	if failure.is_empty() and program.fed < int(level_entry.get("feed_target", 0)):
		failure = "还有企鹅没喂饱哦~"
	if failure.is_empty() and program.photographed < int(level_entry.get("snap_target", 0)):
		failure = "还有科考照片没拍哦~"
	if failure.is_empty() and program.position != level_entry.goal:
		failure = "还没有到达目标哦~"
	if not failure.is_empty():
		show_run_status(failure)
		show_result(false, failure, collected, total_gems, program.rows.size(), moves)
		return
	completed[level_index] = true
	if not completed_by_mode[course].has(level_index):
		completed_by_mode[course].append(level_index)
	progress_label.text = progress_text()
	var saved := save_progress()
	set_execution_locked(true)
	var celebration_speed := float(playback_speed.get_selected_id())
	board.celebrate(celebration_speed)
	while revision == current and board.is_acting:
		await get_tree().process_frame
	if revision != current:
		return
	set_execution_locked(false)
	show_run_status("挑战完成！" if saved else "挑战完成！本地进度写入失败。")
	next_button.visible = true
	show_result(true, "", collected, total_gems, program.rows.size(), moves)

func show_result(success: bool, detail: String, collected: int, total_gems: int, code_lines: int, moves: int) -> void:
	var result := RunResult.new()
	result.name = "SuccessOverlay" if success else "FailureOverlay"
	add_child(result)
	var level := level_data(level_index)
	var custom := level_index >= IceChapter.FIRST_NEW_ID
	var code_target: int = int(level.code_target) if custom else [2, 4, 5, 3, 7, 6, 8][level_index]
	var step_target: int = int(level.step_target) if custom else [3, 4, 4, 6, 8, 4, 13][level_index]
	var code_count := code_lines + int(course == 0)
	# 三星评价（对齐官方规则）：
	#   1 星 完成任务；2 星 代码行数达标；3 星 步数也达标
	var stars := 1
	if code_count <= code_target:
		stars += 1
	if moves <= step_target:
		stars += 1
	if success:
		best_stars = maxi(best_stars, stars)
		stars_by_level[level_index] = best_stars
	var metrics: Array[String] = [
		"道具 %d/%d" % [collected, total_gems],
		"代码 %d/%d" % [code_count, code_target],
		"步数 %d/%d" % [moves, step_target]
	]
	result.show_result(success, detail, metrics, level.skill, next_button.text, stars if success else 0)
	result.edit_requested.connect(func():
		remove_child(result)
		result.queue_free()
		if course == 0:
			block_list.grab_focus()
		else:
			editor.grab_focus()
	)
	result.next_requested.connect(func(): next_button.pressed.emit())
	result.guide_requested.connect(open_guide)
	result.answer_requested.connect(func(): show_result_help("参考答案", level.answer if custom else ANSWERS[level_index]))
	result.video_requested.connect(open_result_video)

func open_result_video() -> void:
	if level_index != 2:
		show_result_help("教学视频", "这个本地关卡暂无教学视频。可通过知识库查看操作说明。")
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('crystal-collection.mp4', '_blank', 'noopener')", true)
		return
	if OS.shell_open(ProjectSettings.globalize_path(CRYSTAL_VIDEO)) != OK:
		show_result_help("教学视频", "无法打开本地演示视频。")

func show_result_help(title: String, description: String) -> void:
	var help := learning_dialog(title, Vector2i(370, 145))
	var copy := label(help, description, 16, Color.WHITE)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.popup_centered()

func save_progress() -> bool:
	var settings := ConfigFile.new()
	settings.load(SAVE)
	settings.set_value("journey", "completed", completed.keys())
	for index in SAVE_KEYS.size():
		settings.set_value("journey", SAVE_KEYS[index], completed_by_mode[index])
	settings.set_value("journey", "course", course)
	settings.set_value("journey", "stars", stars_by_level)
	return settings.save(SAVE) == OK
