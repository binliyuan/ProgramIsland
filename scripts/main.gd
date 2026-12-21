extends Control

const IceExpeditionArt = preload("res://scripts/ice_expedition_art.gd")
const IceTrailAlignment = preload("res://assets/courses/ice_expedition/trail_alignment.gdshader")
const IceExpeditionScroll = preload("res://scripts/ice_expedition_scroll.gd")
const Rules = preload("res://scripts/campaign_rules.gd")
const BoardView := preload("res://scripts/board_view.gd")
const AndroidLesson := preload("res://scripts/android_lesson.gd")
const SproutUI := preload("res://scripts/sprout_ui.gd")
const GridInspector = preload("res://scripts/grid_inspector.gd")
const CHAPTER_TRAIL = preload("res://scenes/ChapterTrail.tscn")
const AILab = preload("res://scripts/ai_lab.gd")
const IceChapter = preload("res://scripts/ice_chapter.gd")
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
const TRAINING_SKY := preload("res://assets/sprout/route/cloud-sea.png")
const JourneyArt = preload("res://scripts/journey_art.gd")
const SkyRoute = preload("res://scripts/sky_route.gd")
const ROUTE_SCENE = preload("res://scenes/SkyRoute.tscn")
const PlayerProfiles = preload("res://scripts/player_profiles.gd")
const CommandBook = preload("res://scripts/command_book.gd")
const BlockCourse = preload("res://scripts/block_course.gd")
const CppCourse = preload("res://scripts/cpp_course.gd")
const COURSES := ["图形化", "Python", "C++"]
const SAVE_KEYS := ["blocks_completed", "python_completed", "cpp_completed"]
const Landing = preload("res://scripts/landing.gd")
const IslandMusic := preload("res://scripts/island_music.gd")
const SpiritGuide := preload("res://scripts/spirit_guide.gd")
const MusicButton := preload("res://scripts/music_button.gd")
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
	["编程进阶", "变量与数列", "用 n = 2 给变量赋值。每轮执行 n += 1，步数会变为 2、3、4……。把加法换成 n *= 2，步数会变为 2、4、8……。"],
	["编程进阶", "比较与取余", "用 == 判断相等，!= 判断不相等。把整数除以 2 的余数写成 n % 2。结果等于 0 时，n 是偶数。"],
	["编程进阶", "循环嵌套", "外层循环决定有多少组，内层循环决定每组执行多少次。让两层使用不同变量，例如 i 和 j。"],
	["编程进阶", "列表与递推", "route = [2, 3] 保存一组数。route[0] 取第一个数。用 route.append(route[-1] + 1) 把下一个数放到末尾。"],
	["编程进阶", "函数与参数", "def walk(n): 定义一段可重复使用的动作。把函数体缩进四个空格。执行 walk(3) 时，参数 n 的值为 3。"],
	["编程进阶", "递归", "函数可以调用自己。先写停止条件，例如当 n == 0 时执行 return，然后用更小的 n 再调用一次。"],
	["编程进阶", "迷宫侦测", "can_move() 判断前方是否可走。can_move_left() 和 can_move_right() 检查左右侧。at_goal() 判断是否到达终点。"],
	["编程进阶", "广度与深度优先", "广度优先把邻居追加到队尾，从队首逐层取出，在等步长地图上能找到最短路。深度优先沿一个方向走到底，再回退寻找分支。两者都应标记已访问格。"],
	["AI 实验室", "框选与分类", "先选类别，再拖出紧贴物体的矩形。每个目标标一次。点击标注框可移除，切换图片检查是否漏标。"],
	["AI 实验室", "训练与应用", "调整学习率和批次大小，观察本地模拟的准确率。达到 60% 后应用模型，再让小车在金色信标调用 car0.callModel。模型分最多 5 点，代码和步数各值 1 点。"],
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
var board: Board
var board_view: BoardView
var status: Label
var run_metrics: Label
var inspector: GridInspector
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
var course := 1
var chapter_slide := 0
var revision := 0
var energy_by_mode: Array[Dictionary] = [{}, {}, {}]
var model_accuracy := {}
var accuracy_by_mode: Array[Dictionary] = [{}, {}, {}]
var debug_line := -1
var task_progress := Vector3i.ZERO
var printed: Array[String] = []
var pause_button: Button
var step_button: Button
var paused := false
var queued_steps := 0
var save_path := SAVE
var guest_path: String
var music := IslandMusic.new()
var guide_settings := SpiritGuide.Preferences.new()
var companion: SpiritGuide
var profiles := PlayerProfiles.new()
var active_level := {}
var training_button: Button
var save_warning := false
var demonstration := false
var demo_accuracy := 0
var chapter := 0
var android := OS.has_feature("android")
var mobile_editor: AndroidLesson
var _back_action: Callable


func _ready() -> void:
	get_window().title = Landing.BRAND
	if android:
		get_tree().quit_on_go_back = false
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		get_window().size_changed.connect(_fit_safe_area)
		_fit_safe_area()
		code_font_size = 23
		block_font_size = 21
	guest_path = save_path
	# 内部节点不参与 clear_page() 的页面清理，也不改变首页和地图的子节点顺序。
	add_child(music, false, Node.INTERNAL_MODE_BACK)
	music.setup(guest_path)
	guide_settings.setup(guest_path)
	load_progress()
	show_landing()

func _fit_safe_area() -> void:
	var bounds := get_viewport_rect()
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if not safe.has_area():
		return
	var usable := bounds.intersection(get_window().get_screen_transform().affine_inverse() * safe)
	if usable.has_area():
		offset_left = ceilf(usable.position.x)
		offset_top = ceilf(usable.position.y)
		offset_right = floorf(usable.end.x - bounds.end.x)
		offset_bottom = floorf(usable.end.y - bounds.end.y)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and android and is_node_ready():
		_android_back()

func _android_back() -> void:
	# 返回只处理最上层的内容，保留当前课程与未运行的代码。
	if is_instance_valid(mobile_editor) and mobile_editor.expanded:
		mobile_editor.collapse()
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0:
		DisplayServer.virtual_keyboard_hide()
		get_viewport().gui_release_focus()
		return
	for window in get_viewport().get_embedded_subwindows():
		if window.visible and window is Popup:
			window.hide()
			return
	for i in range(get_child_count() - 1, -1, -1):
		var child := get_child(i)
		if child is AcceptDialog and child.visible:
			child.hide()
			child.canceled.emit()
			return
		if child is AILab:
			child.queue_free()
			return
		if child is RunResult:
			child.edit_requested.emit()
			return
		if child is Landing and child.gallery.preview.visible:
			child.gallery.close_preview()
			return
	if is_instance_valid(editor):
		if inspector.visible:
			inspector.hide()
			return
		if board_view.collapse():
			return
	if _back_action.is_valid():
		_back_action.call()

func _music_button(parent: Control = null, at := Vector2.ZERO) -> MusicButton:
	var toggle := MusicButton.new()
	toggle.button_pressed = music.enabled
	toggle.toggled.connect(music.set_enabled)
	if parent:
		parent.add_child(toggle)
		toggle.position = at
		if android and not parent is Container:
			toggle.size = Vector2(58, 58)
			toggle.position -= Vector2(6, 6)
	return toggle

func _map_launcher(hud: Control, at: Vector2) -> void:
	companion.add_launcher(hud, at)
	if android:
		companion.launcher.size.y = 60
		companion.launcher.position.y -= 7
		companion.launcher.add_theme_font_size_override("font_size", 19)

func load_progress() -> void:
	completed = {}
	completed_by_mode = [[], [], []]
	energy_by_mode = [{}, {}, {}]
	accuracy_by_mode = [{}, {}, {}]
	course = 1
	var settings := ConfigFile.new()
	save_warning = FileAccess.file_exists(save_path) and settings.load(save_path) != OK
	if not save_warning and FileAccess.file_exists(save_path):
		for index in settings.get_value("journey", "completed", []):
			completed[index] = true
		for index in SAVE_KEYS.size():
			var fallback := completed.keys() if index == 0 and not settings.has_section_key("journey", SAVE_KEYS[1]) else []
			completed_by_mode[index] = settings.get_value("journey", SAVE_KEYS[index], fallback)
		course = clampi(settings.get_value("journey", "course", 0), 0, COURSES.size() - 1)
		var old_stars: Dictionary = settings.get_value("journey", "stars", {})
		for mode in SAVE_KEYS.size():
			energy_by_mode[mode] = settings.get_value("energy", SAVE_KEYS[mode], {})
			for id: int in completed_by_mode[mode]:
				if not energy_by_mode[mode].has(id):
					energy_by_mode[mode][id] = 100 * clampi(int(old_stars.get(id, 1)), 1, 3)
		for mode in SAVE_KEYS.size():
			var key: String = "accuracy" if mode == 1 else SAVE_KEYS[mode] + "_accuracy"
			accuracy_by_mode[mode] = settings.get_value("ai", key, {})
	model_accuracy = accuracy_by_mode[course]

func enter_island(destination: int) -> void:
	if save_path != profiles.save_path:
		save_path = profiles.save_path
		drafts.clear()
		blocks.clear()
		block_history.clear()
		block_history_index = 0
		load_progress()
	chapter_slide = 0
	if destination < 0:
		show_map()
	else:
		open_chapter(destination)

func show_landing() -> void:
	clear_page()
	_back_action = get_tree().quit
	music.select_track(music.route)
	demonstration = false
	profiles.setup(guest_path)
	var landing := Landing.new()
	companion = SpiritGuide.new(guide_settings)
	landing.companion = companion
	landing.profiles = profiles
	landing.music_button = _music_button()
	add_child(landing)
	landing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	landing.adventure_requested.connect(enter_island)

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

func clear_page() -> void:
	revision += 1
	_back_action = show_map
	mobile_editor = null
	board = null
	editor = null
	for child in get_children():
		remove_child(child)
		child.queue_free()

func base(section: String) -> HBoxContainer:
	clear_page()
	var background := ColorRect.new()
	background.color = Color("#f1f5ee")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margins := MarginContainer.new()
	add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 14 if android else 24)
	root_box = column(margins, 16)
	var top := row(root_box)
	var brand := label(top, Landing.BRAND + "  /  " + section, 21)
	expand(brand)
	progress_label = label(top, progress_text(), 16, MUTED)
	return top

func mode_total(_mode: int) -> int:
	var total := 0
	for page in IceChapter.CHAPTER_COUNT:
		total += IceChapter.main_level_count(page)
	return total

func mode_wins(mode: int) -> int:
	var wins := 0
	for id: int in completed_by_mode[mode]:
		if IceChapter.is_main_id(id):
			wins += 1
	return wins

func progress_text() -> String:
	if demonstration:
		return "全关演示    ·    不保存成绩"
	var energy := 0
	for id: int in completed_by_mode[course]:
		if IceChapter.is_main_id(id):
			energy += int(energy_by_mode[course].get(id, 100))
	var total := mode_total(course)
	var maximum := total * 3
	for index in range(IceChapter.FIRST_AI, IceChapter.CHAPTER_COUNT):
		maximum += IceChapter.chapter_level_count(index) * 4
	return "总关卡 %d/%d    能量 %s/%d" % [mode_wins(course), total, Rules.units(energy), maximum]

func switch_course(index: int) -> void:
	if is_instance_valid(editor):
		remember()
		editor = null
	course = index
	model_accuracy = accuracy_by_mode[course]
	if not demonstration:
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

func map_button(parent: Node, caption: String, action: Callable, fill: Color) -> Button:
	var item := button(parent, caption, action)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		item.add_theme_color_override(state, Color.WHITE)
	item.add_theme_stylebox_override("normal", style(fill, 22, 10))
	item.add_theme_stylebox_override("hover", style(fill.lightened(0.12), 22, 10))
	item.add_theme_stylebox_override("pressed", style(fill.darkened(0.12), 22, 10))
	return item

func show_map() -> void:
	music.select_track(music.route)
	if is_instance_valid(editor):
		remember()
	clear_page()
	_back_action = toggle_demonstration if demonstration else show_landing
	var route := ROUTE_SCENE.instantiate() as SkyRoute
	var completed_counts: Array[int] = []
	for i in IceChapter.CHAPTER_COUNT:
		completed_counts.append(chapter_completed(i))
	add_child(route)
	route.chapter_requested.connect(open_chapter)
	route.course_requested.connect(switch_course)
	route.first_changed.connect(func(first: int): chapter_slide = first)
	route.guide_requested.connect(open_guide)
	route.achievements_requested.connect(open_achievements)
	route.home_requested.connect(show_landing)
	route.toggle_requested.connect(toggle_ai)
	route.demo_requested.connect(toggle_demonstration)
	route.practice_requested.connect(show_practice)
	route.resume_requested.connect(resume_route)
	route.setup(chapter_slide, COURSES, course, completed_counts,
		"存档读取失败，原文件已保留" if save_warning else progress_text(),
		profiles.nickname, demonstration, mode_wins(course) > 0)
	progress_label = route.progress
	_music_button(route.hud, Vector2(838, 29))
	companion = SpiritGuide.new(guide_settings)
	_map_launcher(route.hud, Vector2(821, 720))
	route.hud.add_child(companion)
	route.gesture.overlay = companion
	companion.configure(["demo_map" if demonstration else "route"], [route.start])
	companion.fit_on_route()

func toggle_demonstration() -> void:
	demonstration = not demonstration
	show_map()

func chapter_completed(chapter_index: int) -> int:
	var wins := 0
	var count := IceChapter.main_level_count(chapter_index)
	for number in range(1, count + 1):
		wins += int(completed_by_mode[course].has(IceChapter.level_id(number, chapter_index)))
	return wins

func next_chapter_level(chapter_index: int) -> int:
	var count := IceChapter.main_level_count(chapter_index)
	for number in range(1, count + 1):
		if not completed_by_mode[course].has(IceChapter.level_id(number, chapter_index)):
			return number
	return count

func toggle_ai() -> void:
	if chapter_slide == IceChapter.FIRST_AI:
		chapter_slide = 0
	else:
		chapter_slide = IceChapter.FIRST_AI
	show_map()

func show_practice() -> void:
	var dialog := learning_dialog("独立练习 · 不计入章节进度", Vector2i(440, 430))
	var list := column(dialog)
	for id in range(1, LEVELS.size()):
		button(list, "%s   ·   %s" % [LEVELS[id].name, LEVELS[id].skill], open_level.bind(id))
	button(list, "灯塔观测   ·   数据标注", show_ai_course)
	dialog.popup_centered()

func resume_route() -> void:
	var ai := chapter_slide == IceChapter.FIRST_AI
	var end := IceChapter.CHAPTER_COUNT if ai else IceChapter.FIRST_AI
	for page in range(IceChapter.FIRST_AI if ai else 0, end):
		if chapter_completed(page) < IceChapter.main_level_count(page):
			open_level(IceChapter.level_id(next_chapter_level(page), page))
			return
	open_chapter(end - 1)

func open_chapter(chapter_index: int) -> void:
	chapter = clampi(chapter_index, 0, IceChapter.CHAPTER_COUNT - 1)
	if chapter >= IceChapter.FIRST_AI:
		chapter_slide = IceChapter.FIRST_AI
	else:
		chapter_slide = clampi(chapter - 1, 0, IceChapter.FIRST_AI - 4)
	show_ice_chapter()

func show_ice_chapter(section_index := -1, return_to := 0) -> void:
	music.select_track(music.route)
	if is_instance_valid(editor):
		remember()
	clear_page()
	var trail := CHAPTER_TRAIL.instantiate()
	add_child(trail)
	trail.back_requested.connect(show_map)
	trail.chapter_requested.connect(open_chapter)
	trail.level_requested.connect(open_level)
	trail.panorama_requested.connect(show_panorama)
	trail.exit_demo_requested.connect(toggle_demonstration)
	trail.setup(chapter, section_index, next_chapter_level(chapter),
		completed_by_mode[course], energy_by_mode[course], demonstration, level_data, return_to)
	_music_button(trail.hud, Vector2(876, 28))
	companion = SpiritGuide.new(guide_settings)
	var guide_x := 319 if demonstration or trail.hud.has_node("Panorama") else 192
	_map_launcher(trail.hud, Vector2(guide_x, 28))
	trail.hud.add_child(companion)
	companion.position = Vector2(809, 550)
	companion.scale = Vector2.ONE * 0.75
	companion.configure(["demo_map" if demonstration else "trail"], [trail.action])
	trail.gesture.overlay = companion

func show_panorama() -> void:
	music.select_track(music.route)
	var top := base(IceChapter.chapter_title(0))
	_back_action = show_ice_chapter
	get_child(0).color = Color("#152743")
	for child in top.get_children():
		child.hide()
	map_button(top, "‹ 章节选关", show_ice_chapter, Color("#253b5e"))
	label(top, IceChapter.chapter_title(0) + "   /   全景地图", 23, Color.WHITE)
	_music_button(top)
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
		var available := demonstration or done or number <= first_unfinished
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
	var dialog := learning_dialog(sections[section], Vector2i(760, 430))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	expand(grid)
	var first_unfinished := next_chapter_level(chapter)
	for ordinal in counts[section]:
		var number: int = first + ordinal
		var id := IceChapter.level_id(number, chapter)
		var won := completed_by_mode[course].has(id)
		var caption := IceChapter.location_name_id(id)
		if IceChapter.is_reward(number, chapter):
			caption = "奖励关 · " + caption
		var choice := map_button(grid, "%02d  %s%s" % [IceChapter.display_number(number, chapter),
			caption, " ✓" if won else ""], func():
			dialog.queue_free()
			open_level(id)
		, Color("#245c63") if won else Color("#344e7a"))
		expand(choice)
		choice.clip_text = true
		choice.tooltip_text = choice.text
		choice.disabled = not demonstration and not won and not IceChapter.unlocked(number, chapter, first_unfinished)
		if id == level_index:
			scroll.ensure_control_visible.call_deferred(choice)
	dialog.popup_centered()

func level_data(index: int) -> Dictionary:
	if index > 0 and index < LEVELS.size():
		var practice: Dictionary = LEVELS[index].duplicate()
		practice["answer"] = ANSWERS[index]
		practice["code_target"] = [0, 4, 5, 3, 7, 6, 8][index]
		practice["step_target"] = [0, 5, 4, 6, 10, 5, 16][index]
		return practice
	var entry := IceChapter.build_id(index)
	if entry.is_empty():
		return {}
	if course == 0:
		var exercise := BlockCourse.lesson(entry)
		entry.block_starter = exercise.starter
		entry.mode_source = exercise.source
		entry.code_target = exercise.code_target
	elif course == 2:
		var exercise := CppCourse.lesson(entry)
		if exercise.has("error"):
			push_error("第 %d 关的 C++ 课程转换错误 %s" % [index, exercise.error])
			return {}
		entry.mode_source = exercise.source
		entry.mode_starter = exercise.starter
		entry.hint = exercise.get("hint", entry.hint)
		entry.code_target = exercise.code_target
	else:
		entry.mode_source = entry.source
	return entry

func show_ai_course() -> void:
	music.select_track(music.lesson)
	var top := base("AI 章节")
	page_background(JourneyArt.sky(true))
	_music_button(top)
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
			if FileAccess.file_exists(save_path) and settings.load(save_path) != OK:
				summary.text += " · 存档读取失败，原文件已保留"
				return
			settings.set_value("ai", "labeling_completed", true)
			summary.text += " · 已完成数据标注" if write_settings(settings) else " · 本地进度写入失败"
	, true)
	var settings := ConfigFile.new()
	if settings.load(save_path) == OK and settings.get_value("ai", "labeling_completed", false):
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
	for title in ["全部", "基础操作", "程序结构", "路径规划", "科考装备", "编程进阶", "AI 实验室"]:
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
		var wins := mode_wins(index)
		var total_levels := mode_total(index)
		var unlocked := int(wins >= 1) + int(wins >= 3) + int(wins >= total_levels)
		label(overview, "达成成就  %d / 3" % unlocked, 18, Color.WHITE)
		for achievement in [["初次航行", 1], ["稳定巡航", 3], ["航线全通", total_levels]]:
			label(overview, "%s   %s   %d/%d" % [
				"已达成" if wins >= achievement[1] else "进行中", achievement[0],
				mini(wins, achievement[1]), achievement[1]], 16, Color.WHITE)
	dialog.popup_centered()

func _training_bar(content: HBoxContainer, padding: int) -> void:
	var position_in_box := content.get_index()
	var bar := panel(root_box, Color("#0b314de9"), padding)
	expand(bar)
	root_box.move_child(bar, position_in_box)
	content.reparent(bar, false)
	var frame := bar.get_theme_stylebox("panel") as StyleBoxFlat
	frame.border_color = Color("#ffe9ba78")
	frame.set_border_width_all(1)
	frame.content_margin_left = 17
	frame.content_margin_right = 17
	frame.set_corner_radius_all(18)

func _lesson_button(b: Button, active := false) -> Button:
	if android:
		b.custom_minimum_size.y = 54
		b.add_theme_font_size_override("font_size", 20)
	var fill := BoardView.GOLD if active else Color("#1b5169")
	var ink := INK if active else BoardView.PAPER
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state, ink)
	for state in ["normal","hover","pressed","focus"]:
		var color := fill.lightened(0.12) if state in ["hover","focus"] else fill
		if state == "pressed":
			color = fill.darkened(0.1)
		var box := style(color, 20, 6)
		box.content_margin_left = 13
		box.content_margin_right = 13
		box.set_border_width_all(1)
		box.border_color = BoardView.PAPER if active else Color("#ffeec16a")
		b.add_theme_stylebox_override(state, box)
	return b

func open_level(index: int) -> void:
	if is_instance_valid(editor):
		remember()
	level_index = index
	chapter = IceChapter.chapter_of_id(index)
	active_level = level_data(index)
	if active_level.is_empty():
		show_map()
		show_result_help("关卡加载失败", "请检查课程数据和编程模式。")
		return
	var level := active_level
	demo_accuracy = 0
	if demonstration and level.has("ai_config"):
		var config: Dictionary = level.ai_config
		# 仅在演示中使用完整样本计算参考结果，不向个人存档写入模型。
		var reference := AILab.Training.evaluate(config, config.frames, config.best_rate, config.best_batch)
		demo_accuracy = reference.accuracy
	if chapter >= IceChapter.FIRST_AI:
		chapter_slide = IceChapter.FIRST_AI
	elif chapter >= 0 and (chapter < chapter_slide or chapter >= chapter_slide + 4):
		chapter_slide = clampi(chapter, 0, IceChapter.FIRST_AI - 4)
	var chapter_number := IceChapter.level_number(index)
	var extra := IceChapter.is_extra(chapter_number, chapter)
	debug_line = -1
	paused = false
	queued_steps = 0
	printed.clear()
	music.select_track(music.lesson)
	var top := base(COURSES[course] + "训练区")
	page_background(JourneyArt.sky(true) if chapter >= IceChapter.FIRST_AI else TRAINING_SKY)
	root_box.add_theme_constant_override("separation", 9)
	_training_bar(top, 5)
	var brand := top.get_child(0) as Label
	brand.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	brand.add_theme_color_override("font_color", BoardView.PAPER)
	brand.add_theme_font_override("font", SproutUI.new().bold)
	progress_label.add_theme_color_override("font_color", BoardView.GOLD)
	_music_button(top)
	companion = SpiritGuide.new(guide_settings)
	companion.add_launcher(top)
	_lesson_button(button(top, "知识库", open_guide))
	if chapter_number > 0:
		var section := IceChapter.section_for(chapter_number, chapter)
		_back_action = show_ice_chapter.bind(section.x, chapter_number)
		_lesson_button(button(top, "关卡 %d/%d" % [chapter_number - section.y + 1,
			IceChapter.chapter_counts(chapter)[section.x]],
			show_ice_levels.bind(section.x, section.y)))
		_lesson_button(button(top, "返回章节", show_ice_chapter.bind(section.x, chapter_number))).name = "BackToChapter"
	else:
		_lesson_button(button(top, "返回地图", show_map))
	var header := row(root_box)
	_training_bar(header, 8)
	var briefing := column(header, 3)
	expand(briefing)
	var subtitle := IceChapter.chapter_title(chapter) if chapter >= 0 else "独立练习"
	if extra:
		subtitle += " · 加练"
	elif level.get("reward", false):
		subtitle += " · 奖励关"
	var display_number := IceChapter.display_number(chapter_number, chapter) if chapter_number > 0 else index
	label(briefing, "%s  /  %02d  %s   ·   %s" % [subtitle, display_number, level.name, level.skill], 26 if android else 23, Color.WHITE)
	var task_text := String(level.task)
	if level.get("auto_collect", false) and not "自动" in task_text:
		task_text += "  经过晶体会自动拾取。"
	if demonstration:
		task_text = "演示模式  ·  " + task_text
	elif course == 0 and not level.get("block_starter", []).is_empty():
		task_text += "  选择本关积木补全空位。"
	var task := label(briefing, task_text, 20 if android else 16, Color("#d0f2f3"))
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if level.has("model_name"):
		training_button = map_button(header, model_caption(), open_lab, Color("#276ea1"))
	var layout := row(root_box)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left_panel := panel(layout, Color("#0b304aef"), 10)
	var trim := left_panel.get_theme_stylebox("panel") as StyleBoxFlat
	trim.set_border_width_all(1)
	trim.border_color = BoardView.EDGE
	expand(left_panel)
	left_panel.size_flags_stretch_ratio = 0.91
	var left := column(left_panel, 8)
	var board_header := row(left)
	inspector = GridInspector.new(level)
	inspector.name = "GridInspector"
	inspector.hide()
	var view := _lesson_button(button(board_header, "俯视坐标", func(): inspector.visible = not inspector.visible))
	view.name = "GridToggle"
	view.tooltip_text = "切换 3D 场景与俯视图，查看位置和朝向"
	var room := Control.new()
	expand(room)
	board_header.add_child(room)
	pause_button = _lesson_button(button(board_header, "暂停", toggle_pause))
	step_button = _lesson_button(button(board_header, "单步", func(): queued_steps += 1))
	pause_button.hide()
	step_button.hide()
	run_metrics = label(board_header, "", 17 if android else 14, BoardView.GOLD)
	var guide_slot := Control.new()
	left.add_child(guide_slot)
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size.y = 220
	preview.clip_contents = true
	left.add_child(preview)
	board_view = BoardView.new()
	preview.add_child(board_view)
	board_view.build_controls(preview)
	preview.add_child(inspector)
	viewport = board_view.scene
	inspector.visibility_changed.connect(func():
		if is_instance_valid(view) and is_instance_valid(board_view) and inspector.is_inside_tree():
			view.text = "3D 场景" if inspector.visible else "俯视坐标"
			board_view.show_coordinates(inspector.visible)
	)
	reset_board()
	update_metrics(0, 0, 0, task_count())
	var welcome := "左键拖动环视，滚轮缩放，放大后右键平移。"
	if android or DisplayServer.is_touchscreen_available():
		welcome = "单指拖动环视，双指缩放，放大后可用双指平移。"
	if level.has("model_name"):
		welcome = "先在 AI 实验室训练，准确率达到 60% 后在终点调用模型。"
	if demonstration:
		welcome = "已载入参考程序，运行时可暂停或单步查看。"
	status = label(left, welcome, 18 if android else 15, Color("#c2f3df"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var board_actions := row(left)
	_lesson_button(button(board_actions, "重置", reset_run))
	_lesson_button(button(board_actions, "提示", func(): show_result_help("本关提示", level.hint)))
	playback_speed = OptionButton.new()
	for multiplier in [1, 2, 4, 8, 16]:
		playback_speed.add_item("%d×" % multiplier, multiplier)
	board_actions.add_child(playback_speed)
	_lesson_button(playback_speed)
	var space := Control.new()
	expand(space)
	board_actions.add_child(space)
	var next_action := show_map
	var next_caption := "返回地图"
	if chapter_number > 0:
		next_action = show_ice_chapter
		next_caption = "返回章节"
		var pending := next_chapter_level(chapter)
		if extra:
			if chapter_number < IceChapter.chapter_level_count(chapter):
				next_action = open_level.bind(IceChapter.level_id(chapter_number + 1, chapter))
				next_caption = "下一道加练"
			else:
				next_action = show_ice_chapter.bind(IceChapter.section_for(chapter_number, chapter).x, chapter_number)
				next_caption = "返回加练"
		elif not demonstration and pending < chapter_number:
			next_action = open_level.bind(IceChapter.level_id(pending, chapter))
			next_caption = "继续学习"
		elif chapter_number < IceChapter.main_level_count(chapter):
			next_action = open_level.bind(IceChapter.level_id(chapter_number + 1, chapter))
			next_caption = "下一关"
		elif chapter + 1 < IceChapter.CHAPTER_COUNT:
			next_action = open_chapter.bind(chapter + 1)
			next_caption = "下一章"
	elif index + 1 < LEVELS.size():
		next_action = open_level.bind(index + 1)
		next_caption = "下一关"
	next_button = _lesson_button(button(board_actions, next_caption, next_action))
	next_button.visible = false
	var right_panel := panel(layout, Color("#f8f9fc"), 0)
	board_view.expanded_changed.connect(func(expanded: bool): right_panel.visible = not expanded)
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
	var tools_panel := panel(block_area, Color("#e7eefb"), 9)
	tools_panel.custom_minimum_size.x = 218
	var tool_scroll := ScrollContainer.new()
	tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tools_panel.add_child(tool_scroll)
	var tools_pane := column(tool_scroll, 7)
	expand(tools_pane)
	var tool_header := label(tools_pane, "选择积木补全程序", 16, Color("#3e538a"))
	var choices := column(tools_pane, 7)
	var commands := column(tools_pane, 7)
	var controls := column(tools_pane, 7)
	var science := column(tools_pane, 7)
	var panes := [choices, commands, science, controls]
	var headings := ["选择积木补全程序", "基础动作", "科考装备", "控制与缩进"]
	var switch_pane := func(index: int):
		for i in panes.size():
			panes[i].visible = index == i
		tool_header.text = headings[index]
	var options: Array[String] = []
	if course == 0:
		options = BlockCourse.choices(level)
	if not options.is_empty():
		map_button(rail, "本关", switch_pane.bind(0), Color("#c46e2e"))
		for source in options:
			var caption := BlockCourse.caption(source)
			var tile := button(choices, caption, fill_block.bind(source))
			tile.name = "Candidate%d" % (choices.get_child_count() - 1)
			tile.clip_text = true
			tile.add_theme_font_size_override("font_size", 14)
			tile.add_theme_stylebox_override("normal", style(Color("#d3e2ff"), 10, 9))
			tile.tooltip_text = caption + "\n" + source
			tile.set_drag_forwarding(func(_position: Vector2):
				if block_list.locked:
					return null
				var preview_caption := Label.new()
				preview_caption.text = caption
				tile.set_drag_preview(preview_caption)
				return {"command": "choice:" + source}
			, Callable(), Callable())
		button(choices, "还原题目", restore_exercise)
		var tip := label(choices, "点选空位后选择积木，或拖动积木到空位。", 13, MUTED)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_button(rail, "动作", switch_pane.bind(1), Color("#4b61db"))
	map_button(rail, "科考", switch_pane.bind(2), Color("#2f9e8f"))
	map_button(rail, "控制", switch_pane.bind(3), Color("#6679b9"))
	switch_pane.call(1 if options.is_empty() else 0)
	var forward: Button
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
		if command == "前进":
			forward = tile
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
	block_list.android = android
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
	undo_button = button(workspace_tools, ("撤销" if OS.has_feature("web") or android else "↶"), restore_blocks.bind(-1))
	undo_button.tooltip_text = "撤销"
	redo_button = button(workspace_tools, ("重做" if OS.has_feature("web") or android else "↷"), restore_blocks.bind(1))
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
	button(code_tools, ("撤销" if OS.has_feature("web") or android else "↶"), func():
		if editor.editable:
			editor.undo()
	).tooltip_text = "撤销"
	button(code_tools, ("重做" if OS.has_feature("web") or android else "↷"), func():
		if editor.editable:
			editor.redo()
	).tooltip_text = "重做"
	button(code_tools, "⊕", zoom_code.bind(2)).tooltip_text = "放大"
	button(code_tools, "⊖", zoom_code.bind(-2)).tooltip_text = "缩小"
	button(code_tools, "◎", zoom_code.bind(0)).tooltip_text = "恢复缩放"
	if not initial_code().is_empty():
		button(code_tools, "还原题目", func():
			if editor.editable:
				editor.select_all()
				editor.insert_text_at_caret(initial_code())
				focus_exercise()
		).tooltip_text = "恢复初始代码，可撤销"
	button(code_tools, "复制", func(): DisplayServer.clipboard_set(editor.text)).tooltip_text = "复制代码"
	var palette_panel: Control
	if course != 0:
		forward = build_palette(python)
		palette_panel = python.get_child(-1)
	if course == 1:
		var block_draft: Dictionary = drafts.get(Vector2i(0, level_index), {})
		var toolbar_import := button(code_tools, "导入积木", func():
			if editor.editable:
				editor.select_all()
				editor.insert_text_at_caret("\n".join(block_draft.get("blocks", [])))
		)
		toolbar_import.disabled = block_draft.get("blocks", []).is_empty()
	var output := column(panel(python, Color("#1e263e"), 10), 4)
	var terminal_heading := row(output)
	expand(label(terminal_heading, "终端", 15, Color("#e2eaff")))
	var expand_log := button(terminal_heading, "查看输出", func():
		show_result_help("程序输出", "\n".join(printed) if not printed.is_empty() else terminal.text)
	)
	expand_log.add_theme_font_size_override("font_size", 13)
	expand_log.custom_minimum_size.y = 24
	var log_scroll := ScrollContainer.new()
	log_scroll.custom_minimum_size.y = 64
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	output.add_child(log_scroll)
	terminal = label(log_scroll, "等待运行", 14, Color("#bdd1fc"))
	terminal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expand(terminal)
	execution_log.clear()
	var draft: Dictionary = {} if demonstration else drafts.get(Vector2i(course, index), {})
	blocks.assign(draft.get("blocks", level.get("block_starter", [])))
	if demonstration and course == 0:
		blocks.assign(String(level.mode_source).split("\n", false))
	block_history.assign(draft.get("history", [blocks.duplicate()]))
	block_history_index = draft.get("history_index", 0)
	editor.text = draft.get("code", initial_code())
	focus_exercise()
	tabs.set_tab_hidden(1 if course == 0 else 0, true)
	tabs.current_tab = 0 if course == 0 else 1
	tabs.tabs_visible = false
	refresh_blocks()
	first_block_slot()
	editor.text_changed.connect(refresh_editor_metrics)
	refresh_editor_metrics()
	run_button = _lesson_button(button(board_actions, "▶  运行程序", run_program), true)
	run_button.custom_minimum_size = Vector2(168, 60) if android else Vector2(138, 42)
	run_button.add_theme_font_override("font", SproutUI.new().bold)
	add_child(companion)
	companion.fit_in_lesson(guide_slot)
	if android:
		for spin in [block_indent, repeat_count]:
			spin.get_line_edit().virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			spin.custom_minimum_size.y = 50
		companion.launcher.custom_minimum_size = Vector2(116, 52)
		progress_label.add_theme_font_size_override("font_size", 19)
		run_metrics.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		run_metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		run_metrics.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		room.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		log_scroll.custom_minimum_size.y = 44
		terminal.add_theme_font_size_override("font_size", 17)
		expand_log.custom_minimum_size.y = 39
		expand_log.add_theme_font_size_override("font_size", 17)
		if course != 0:
			AndroidLesson.fit_toolbar(code_tools)
			mobile_editor = AndroidLesson.new()
			root_box.add_child(mobile_editor)
			mobile_editor.editing_finished.connect(guide_first_edit)
			mobile_editor.setup(root_box, editor, code_tools, [top.get_parent(), header.get_parent(),
				left_panel, code_tools, palette_panel, output.get_parent()], companion, course == 2)
		else:
			AndroidLesson.fit_toolbar(workspace_tools)
			for pane: VBoxContainer in panes:
				for tile in pane.get_children():
					if tile is Button:
						tile.custom_minimum_size.y = 54
			for tab in rail.get_children():
				tab.custom_minimum_size.y = 54
	board_view.expanded_changed.connect(func(expanded: bool):
		companion.launcher.disabled = expanded or run_button.disabled
		companion.visible = not expanded and guide_settings.active and not run_button.disabled)
	if demonstration:
		companion.configure(["demo"], [run_button])
	elif index == 0:
		var task_panel := header.get_parent() as Control
		match course:
			0:
				companion.configure(["first", "blocks", "amount", "run"], [task_panel, forward, block_list, run_button])
				if guide_settings.active:
					switch_pane.call(1)
				companion.launcher.pressed.connect(func():
					if guide_settings.active:
						switch_pane.call(1))
			1: companion.configure(["first", "python", "distance", "run"], [task_panel, forward, editor, run_button])
			2: companion.configure(["first", "cpp", "run"], [task_panel, editor, run_button])
		if not draft.is_empty():
			guide_first_edit()
		editor.text_changed.connect(guide_first_edit)
	else:
		var intro := "task"
		var target: Control = header.get_parent()
		if level.has("model_name") and model_accuracy.get(index, 0) < 60:
			intro = "lab"
			target = training_button
		var write := "code"
		var workspace: Control = editor
		if course == 0:
			write = "free" if options.is_empty() else "build"
			workspace = block_area
		companion.configure([intro, write, "run"], [target, workspace, run_button])

func guide_first_edit() -> void:
	if level_index != 0 or demonstration or not companion.visible:
		return
	var source := "\n".join(blocks) if course == 0 else editor.text
	var code := PackedStringArray()
	for line in source.split("\n"):
		var statement := line.get_slice("//" if course == 2 else "#", 0).strip_edges()
		if not statement.is_empty():
			code.append(statement)
	if "\n".join(code) == active_level.mode_source:
		companion.prompt("run")
	elif course == 2:
		companion.prompt("cpp")
	elif code.size() == 1 and code[0].begins_with("coder.forward("):
		companion.prompt("amount" if course == 0 else "distance")
	elif code.is_empty() or companion.current == "run":
		companion.prompt("blocks" if course == 0 else "python")

func initial_code() -> String:
	if demonstration and course != 0:
		return active_level.get("mode_source", "")
	if course == 2:
		return active_level.get("mode_starter", "")
	if course != 1:
		return ""
	var starter := String(active_level.get("starter", ""))
	if active_level.has("model_name"):
		starter = starter.replace("\ncar0.callModel", "\n\ncar0.callModel")
	return starter

func focus_exercise() -> void:
	if demonstration:
		editor.set_caret_line(0)
		editor.set_caret_column(0)
		editor.scroll_vertical = 0
		return
	for i in editor.get_line_count():
		var line := editor.get_line(i)
		if line.strip_edges().begins_with("//" if course == 2 else "#"):
			continue
		var blank := line.find("___")
		if blank >= 0:
			editor.set_caret_line(i)
			editor.set_caret_column(blank + 3)
			editor.select(i, blank, i, blank + 3)
			editor.center_viewport_to_caret()
			return
		if active_level.has("model_name") and line.begins_with("car0.callModel"):
			editor.set_caret_line(maxi(0, i - 1))
			editor.set_caret_column(editor.get_line(maxi(0, i - 1)).length())
			return
	editor.set_caret_line(editor.get_line_count() - 1)
	editor.set_caret_column(editor.get_line(editor.get_caret_line()).length())

func make_code_highlighter() -> CodeHighlighter:
	var syntax := CodeHighlighter.new()
	syntax.add_keyword_color("___", Color("#ffc35d"))
	for keyword in ["void", "vector", "bool", "string", "true", "false", "for", "if", "else", "elif", "range", "int", "in", "while", "break", "def", "return", "and", "or", "not", "True", "False"]:
		syntax.add_keyword_color(keyword, Color("#dd9dff"))
	for command in ["coder", "car0", "callModel", "forward", "backward", "left", "right", "collect", "can_move", "on_crystal", "len", "append", "at_goal", "print", "push_back"] + Program.SENSORS:
		syntax.add_keyword_color(command, Color("#89dfff"))
	syntax.function_color = Color("#a7eaff")
	syntax.member_variable_color = Color("#c5d9ff")
	syntax.number_color = Color("#ffd388")
	syntax.symbol_color = Color("#a8c0ff")
	syntax.add_color_region("//" if course == 2 else "#", "", Color("#8399b7"), true)
	return syntax

func build_palette(parent: VBoxContainer) -> Button:
	var forward: Button
	var pages := CommandBook.pages(active_level, course == 2)
	var palette := column(panel(parent, Color("#232e4b"), 9), 6)
	var header := row(palette)
	header.add_theme_constant_override("separation", 4)
	var stack := column(palette, 0)
	var page_buttons: Array[Button] = []
	var page_grids: Array[GridContainer] = []
	var select_page := func(slot: int):
		for i in page_grids.size():
			page_grids[i].visible = i == slot
			page_buttons[i].add_theme_stylebox_override("normal",
				style(Color("#3b69ac") if i == slot else Color("#19233d"), 7, 6))
	for section: String in pages:
		var tab := map_button(header, section, select_page.bind(page_buttons.size()), Color("#35446b"))
		tab.add_theme_font_size_override("font_size", 18 if android else 14)
		tab.custom_minimum_size.y = 46 if android else 29
		tab.tooltip_text = "%s · %d 条指令" % [section, pages[section].size()]
		page_buttons.append(tab)
		var grid := GridContainer.new()
		grid.columns = mini(pages[section].size(), 4)
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		page_grids.append(grid)
		stack.add_child(grid)
		for caption: String in pages[section]:
			var snippet: String = pages[section][caption]
			var card := button(grid, caption, insert_snippet.bind(snippet))
			if caption == "前进":
				forward = card
			card.add_theme_font_size_override("font_size", 20 if android else 15)
			if android:
				card.custom_minimum_size.y = 54
			card.add_theme_stylebox_override("normal", style(Color("#344a76"), 8, 6))
			card.add_theme_stylebox_override("hover", style(Color("#41649d"), 8, 6))
			for state in ["font_color", "font_hover_color", "font_pressed_color"]:
				card.add_theme_color_override(state, Color("#e3edff"))
			card.tooltip_text = snippet
			expand(card)
	select_page.call(0)
	var space := Control.new()
	expand(space)
	header.add_child(space)
	if "___" in editor.text or "___" in initial_code():
		var locate := button(header, "定位填空", func():
			editor.grab_focus()
			focus_exercise()
		)
		locate.add_theme_font_size_override("font_size", 17 if android else 13)
		locate.custom_minimum_size.y = 46 if android else 28
	return forward

func insert_snippet(source: String) -> void:
	if not editor.editable:
		return
	if not android:
		editor.grab_focus()
	if editor.has_selection() and editor.get_selected_text() == "___":
		var line := editor.get_line(editor.get_caret_line()).strip_edges()
		if course == 2 and line != "___":
			source = source.trim_suffix(";")
		editor.insert_text_at_caret(source)
		return
	if source.begins_with("car0.callModel") and source in editor.text:
		show_run_status("模型调用已经在程序中，移动指令要放在调用前。")
		return
	var line := editor.get_line(editor.get_caret_line())
	if line.begins_with("car0.callModel") and not source.begins_with("car0.callModel"):
		editor.set_caret_column(0)
		editor.insert_text_at_caret(source + "\n")
		return
	var indentation := " ".repeat(line.length() - line.strip_edges(true, false).length())
	if not line.strip_edges().is_empty():
		editor.set_caret_column(line.length())
		source = "\n" + source
	source = source.replace("\n", "\n" + indentation) if not indentation.is_empty() else source
	editor.insert_text_at_caret(source)

func zoom_code(offset: int) -> void:
	code_font_size = (23 if android else 16) if offset == 0 else clampi(code_font_size + offset, 12, 32 if android else 28)
	editor.add_theme_font_size_override("font_size", code_font_size)

func insert_code(source: String) -> void:
	editor.grab_focus()
	editor.insert_text_at_caret(source)

func show_run_status(message: String) -> void:
	status.text = message
	var lines := PackedStringArray(printed)
	lines.append_array(execution_log)
	lines.append(message)
	terminal.text = "\n".join(lines)

func log_step(step: String, step_number: int) -> void:
	var labels := {
		"move()": "前进 1 步", "left()": "左转", "right()": "右转", "collect()": "收集晶体",
		"jump()": "跳跃越过裂缝", "feed()": "喂食企鹅", "snap()": "拍照记录",
		"board()": "登乘雪橇", "disembark()": "下橇",
		"vehicle_forward()": "驾驶雪橇前进", "vehicle_left()": "雪橇左转",
		"vehicle_right()": "雪橇右转", "model()": "调用模型", "backward()": "后退 1 步",
	}
	var description: String = labels.get(step, step)
	if execution_log.size() == 3:
		execution_log.remove_at(0)
	execution_log.append("%02d  %s" % [step_number, description])
	terminal.text = "\n".join(execution_log)

func remember() -> void:
	if demonstration:
		return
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
		var indent := source.length() - source.strip_edges().length()
		block_list.add_item(BlockCourse.caption(source), indent >> 2)
	if course == 0:
		refresh_editor_metrics()

func first_block_slot() -> void:
	var slot := BlockCourse.first_slot(blocks)
	if slot >= 0:
		block_list.select(slot)

func restore_exercise() -> void:
	if block_list.locked:
		return
	if demonstration:
		blocks.assign(String(active_level.mode_source).split("\n", false))
	else:
		blocks.assign(active_level.get("block_starter", []))
	block_indent.value = 0
	record_blocks()
	first_block_slot()

func fill_block(source: String, target := -1) -> void:
	if block_list.locked:
		return
	var preferred := target if target >= 0 else block_list.selected
	var slot := BlockCourse.first_slot(blocks, preferred)
	if slot == -1:
		# 自由搭建或空位都已填完，允许继续插入指令。
		var at := blocks.size() if target < 0 else clampi(target, 0, blocks.size())
		blocks.insert(at, "    ".repeat(int(block_indent.value)) + source)
		record_blocks()
		block_list.select(at)
		return
	blocks[slot] = BlockCourse.at_depth(source, blocks[slot])
	record_blocks()
	var following := BlockCourse.first_slot(blocks)
	block_list.select(following if following >= 0 else slot)

func record_blocks() -> void:
	block_history.resize(block_history_index + 1)
	block_history.append(blocks.duplicate())
	block_history_index += 1
	refresh_blocks()
	guide_first_edit()

func restore_blocks(offset: int) -> void:
	if block_list.locked:
		return
	var target := block_history_index + offset
	if target < 0 or target >= block_history.size():
		return
	block_history_index = target
	blocks.assign(block_history[target])
	refresh_blocks()
	guide_first_edit()

func clear_blocks() -> void:
	if block_list.locked:
		return
	block_indent.value = 0
	block_list.scroll_y = 0
	if not blocks.is_empty():
		blocks.clear()
		record_blocks()

func zoom_blocks(offset: int) -> void:
	block_font_size = (21 if android else 16) if offset == 0 else clampi(block_font_size + offset, 12, 28)
	block_list.set_zoom(float(block_font_size) / 16.0)

func add_block(command: String, at_index := -1) -> void:
	if block_list.locked:
		return
	if command.begins_with("choice:"):
		fill_block(command.trim_prefix("choice:"), at_index)
		return
	var source: String = COMMANDS[command]
	if command == "前进":
		source = "coder.forward(1)"
	if command == "循环 3 次":
		source = "for i in range(%d):" % int(repeat_count.value)
	if BlockCourse.first_slot(blocks) >= 0:
		fill_block(source, at_index)
		return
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
	if android:
		var controls := row(dialog)
		_lesson_button(button(controls, "− 1", func(): number.value -= 1))
		controls.add_child(number)
		expand(number)
		number.get_line_edit().virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		number.get_line_edit().add_theme_font_size_override("font_size", 24)
		_lesson_button(button(controls, "+ 1", func(): number.value += 1))
	else:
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
	dialog.popup_centered(Vector2i(390, 155) if android else Vector2i(240, 110))
	if android:
		dialog.position.y = roundi(get_viewport_rect().size.y * 0.14)
		for action in [dialog.get_cancel_button(), dialog.get_ok_button()]:
			action.custom_minimum_size = Vector2(116, 54)
			action.add_theme_font_size_override("font_size", 20)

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
	var view := Vector3.ZERO
	var framing := Vector2.ZERO
	if is_instance_valid(board):
		view = Vector3(board.yaw, board.pitch, board.zoom_factor)
		framing = board.framing
		viewport.remove_child(board)
		board.queue_free()
	board = Board.new()
	viewport.add_child(board)
	board.build(active_level, chapter if chapter >= 0 else level_index)
	if view.z > 0:
		board.yaw = view.x
		board.pitch = view.y
		board.zoom_factor = view.z
		board.framing = framing
		board.fit_camera()
	board_view.set_board(board)
	inspector.board = board
	inspector.queue_redraw()

func task_count() -> int:
	# 金色信标始终是一项目标。
	return (1 + board.gems.size() + board.markers.size() + int(active_level.has("model_name"))
		+ int(active_level.get("feed_target", 0)) + int(active_level.get("snap_target", 0))
		+ int(active_level.get("vehicle_target", 0)) + int(active_level.get("stop_target", 0)))

func refresh_editor_metrics() -> void:
	if not is_instance_valid(board) or not is_instance_valid(editor) or not editor.editable:
		return
	var lines := blocks.size() if course == 0 else CommandBook.count_lines(editor.text, course == 2)
	update_metrics(task_progress.x, lines, task_progress.y, task_progress.z)

func toggle_pause() -> void:
	paused = not paused
	queued_steps = 0
	pause_button.text = "继续" if paused else "暂停"
	step_button.visible = paused

func mark_line(line: int) -> void:
	if course == 0:
		if line > 0 and line <= blocks.size():
			block_list.select(line - 1)
		return
	if debug_line >= 0 and debug_line < editor.get_line_count():
		editor.set_line_background_color(debug_line, Color.TRANSPARENT)
	debug_line = line - 1
	if debug_line >= 0 and debug_line < editor.get_line_count():
		editor.set_line_background_color(debug_line, Color("#455f86"))
		if debug_line < editor.get_first_visible_line() or debug_line > editor.get_first_visible_line() + editor.get_visible_line_count() - 1:
			editor.set_caret_line(debug_line)
			editor.center_viewport_to_caret()

func _effort_text(label_text: String, actual: int, target: int) -> String:
	if active_level.get("reward", false):
		return "%s %d" % [label_text, actual]
	return "%s %d/%d" % [label_text, actual, target]

func update_metrics(collected: int, code_lines: int, moves: int, total_gems: int) -> void:
	task_progress = Vector3i(collected, moves, total_gems)
	if inspector.visible:
		inspector.queue_redraw()
	run_metrics.text = "任务 %d/%d   %s   %s" % [collected, total_gems,
		_effort_text("代码", code_lines, active_level.code_target), _effort_text("步数", moves, active_level.step_target)]
	if active_level.get("reward", false):
		run_metrics.text += "   通关即满星"

func set_execution_locked(locked: bool) -> void:
	run_button.disabled = locked
	companion.launcher.disabled = locked or not tabs.is_visible_in_tree()
	companion.visible = not locked and guide_settings.active and tabs.is_visible_in_tree()
	if not locked:
		mark_line(0)
		paused = false
		queued_steps = 0
		pause_button.text = "暂停"
		pause_button.hide()
		step_button.hide()
	if active_level.has("model_name"):
		training_button.disabled = locked
	block_list.locked = locked
	editor.editable = not locked

func reset_run() -> void:
	revision += 1
	reset_board()
	set_execution_locked(false)
	next_button.visible = false
	execution_log.clear()
	printed.clear()
	show_run_status("等待运行")
	update_metrics(0, 0, 0, task_count())
	refresh_editor_metrics()

func run_program() -> void:
	var source := "\n".join(blocks) if course == 0 else editor.text
	var comment := "//" if course == 2 else "#"
	var has_instruction := false
	for line in source.split("\n"):
		if not line.get_slice(comment, 0).strip_edges().is_empty():
			has_instruction = true
			break
	if course == 0:
		if BlockCourse.first_slot(blocks) >= 0:
			first_block_slot()
			show_run_status("还有待填积木，请从本关候选中选择。")
			return
	else:
		for line in source.split("\n"):
			if "___" in line.get_slice(comment, 0):
				focus_exercise()
				editor.grab_focus()
				show_run_status("请先把选中的空白替换为代码。")
				return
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
	var source_map: Array = []
	if course == 2:
		var translated := CppCourse.translate(source)
		if translated.has("error"):
			show_run_status(translated.error)
			set_execution_locked(false)
			return
		source = translated.source
		source_map = translated.get("line_map", [])
	var accuracy := demo_accuracy if demonstration else int(model_accuracy.get(level_index, 0))
	var ai := active_level.has("model_name")
	if ai and accuracy < 60:
		show_run_status("先在 AI 实验室完成标注和训练，达到 60% 后应用模型。")
		set_execution_locked(false)
		open_lab()
		return
	program.run(source, board.tiles, board.gems, board.animals, board.vehicle_cell,
		Rules.features(active_level, board.start_cell, board.vehicle_tiles, accuracy))
	printed.assign(program.output)
	var total := task_count()
	var items: int = board.gems.size() + board.markers.size()
	var moves := 0
	var lines := CppCourse.statement_count(source_map) if course == 2 else program.rows.size()
	update_metrics(0, lines, moves, total)
	var executed := 0
	var actions := {"model()": int(ai), "feed()": active_level.get("feed_target", 0),
		"snap()": active_level.get("snap_target", 0), "disembark()": active_level.get("stop_target", 0)}
	var done := 0
	var used := {}
	pause_button.visible = not program.steps.is_empty()
	for step: String in program.steps:
		while revision == current and paused and queued_steps == 0:
			await get_tree().process_frame
		if current != revision:
			return
		if paused:
			queued_steps -= 1
		var line_number := program.step_lines[executed]
		if course == 2:
			line_number = source_map[line_number - 1] if line_number > 0 and line_number <= source_map.size() else 0
		mark_line(line_number)
		executed += 1
		log_step(step, executed)
		status.text = "正在执行  " + step
		var speed := float(playback_speed.get_selected_id())
		board.animate(step, speed)
		while revision == current and board.is_acting:
			await get_tree().process_frame
		if revision != current:
			return
		if step in ["move()", "backward()", "left()", "right()", "vehicle_left()", "vehicle_right()", "jump()"]:
			moves += 1
		if actions.get(step, 0) > 0:
			actions[step] -= 1
			done += 1
		if step == "vehicle_forward()" and is_instance_valid(board.current_sled):
			used[board.current_sled.get_instance_id()] = true
		var count: int = items - board.gems.size() - board.markers.size() + done + used.size()
		update_metrics(count + int(board.robot_position == active_level.goal), lines, moves, total)
	set_execution_locked(false)
	moves = program.metric_moves()
	var collected: int = (items - program.gems.size() - board.markers.size() + done
		+ program.vehicles_used.size() + int(program.position == active_level.goal))
	update_metrics(collected, lines, moves, total)
	var failure := Rules.failure(active_level, program)
	if not failure.is_empty():
		show_run_status(failure)
		show_result(false, failure, collected, total, lines, moves)
		return
	var saved := true
	if not demonstration:
		completed[level_index] = true
		if not completed_by_mode[course].has(level_index):
			completed_by_mode[course].append(level_index)
		var earned := Rules.energy(active_level, lines, moves, accuracy)
		energy_by_mode[course][level_index] = maxi(earned, energy_by_mode[course].get(level_index, 0))
		progress_label.text = progress_text()
		saved = save_progress()
	set_execution_locked(true)
	board.celebrate(float(playback_speed.get_selected_id()))
	while revision == current and board.is_acting:
		await get_tree().process_frame
	if revision != current:
		return
	set_execution_locked(false)
	if demonstration:
		show_run_status("演示完成，个人学习记录保持不变。")
	else:
		show_run_status("挑战完成！" if saved else "挑战完成！本地进度写入失败。")
	next_button.visible = true
	show_result(true, "", collected, total, lines, moves)

func model_caption() -> String:
	var accuracy := demo_accuracy if demonstration else int(model_accuracy.get(level_index, 0))
	return "AI 实验室   ·   %d%%" % accuracy if accuracy >= 60 else "AI 实验室   ·   开始训练"

func open_lab() -> void:
	if has_node("TrainingLab"):
		return
	var current_guide := companion
	current_guide.hide()
	var lab := AILab.new()
	lab.name = "TrainingLab"
	add_child(lab)
	lab.tree_exited.connect(func():
		if is_instance_valid(current_guide) and current_guide.is_inside_tree() and guide_settings.active:
			current_guide.show()
			if current_guide.current == "lab" and model_accuracy.get(level_index, 0) >= 60:
				current_guide.go_to(1)
	)
	lab.trained.connect(func(accuracy: int):
		if demonstration:
			demo_accuracy = accuracy
		else:
			model_accuracy[level_index] = clampi(accuracy, 0, 100)
		training_button.text = model_caption()
		var message := "已应用 %s，准确率 %d%%。抵达终点后调用模型。" % [active_level.model_name, accuracy]
		if not demonstration and not save_progress():
			message += " 本地进度写入失败。"
		show_run_status(message)
	)
	lab.setup(active_level)

func show_result(success: bool, detail: String, collected: int, total: int, code_lines: int, moves: int) -> void:
	var result := RunResult.new()
	result.name = "SuccessOverlay" if success else "FailureOverlay"
	add_child(result)
	var level := active_level
	var stars := Rules.stars(level, code_lines, moves)
	var accuracy := demo_accuracy if demonstration else int(model_accuracy.get(level_index, 0))
	var earned := Rules.energy(level, code_lines, moves, accuracy)
	var metrics: Array[String] = [
		"准确率 %d%%" % accuracy if level.has("model_name") else "任务 %d/%d" % [collected, total],
		_effort_text("代码", code_lines, level.code_target),
		_effort_text("步数", moves, level.step_target)
	]
	var score := "能量 %s / %d" % [Rules.units(earned), 7 if level.has("model_name") else 3]
	if demonstration:
		score = "演示成绩    " + score
	result.show_result(success, detail, metrics, level.skill, next_button.text, stars if success else 0, score, level_index == 2)
	companion.hide()
	if guide_settings.active and not demonstration:
		var feedback := SpiritGuide.new(guide_settings)
		result.layout.add_child(feedback)
		feedback.position = Vector2(392, 612)
		feedback.scale = Vector2.ONE * 0.9
		feedback.configure(["win" if success else "retry"], [result.primary_action])
		if success:
			guide_settings.active = false
			guide_settings.save()
	result.edit_requested.connect(func():
		remove_child(result)
		result.queue_free()
		if guide_settings.active and not demonstration:
			if level_index == 0:
				companion.show()
				guide_first_edit()
			else:
				companion.go_to(1)
		else:
			companion.sync_visibility()
		if course == 0:
			block_list.grab_focus()
		elif not android:
			editor.grab_focus()
	)
	if success:
		result.next_requested.connect(func(): next_button.pressed.emit())
	result.guide_requested.connect(open_guide)
	result.answer_requested.connect(func():
		var answer := String(level.answer)
		if course == 0 and level.has("mode_source"):
			var captions := PackedStringArray()
			for line in String(level.mode_source).split("\n"):
				var spaces := line.length() - line.strip_edges(true, false).length()
				captions.append(" ".repeat(spaces) + BlockCourse.caption(line))
			answer = "积木顺序\n\n" + "\n".join(captions)
		elif course == 2 and level.has("mode_source"):
			answer = "C++ 参考程序\n\n" + level.mode_source
		elif level.has("source") and not String(level.source) in answer:
			answer += "\n\nPython 参考程序\n\n" + String(level.source)
		show_result_help("参考答案", answer)
	)
	result.video_requested.connect(open_result_video)

func open_result_video() -> void:
	if level_index != 2:
		show_result_help("本关提示", active_level.hint)
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('crystal-collection.mp4', '_blank', 'noopener')", true)
		return
	if OS.shell_open(ProjectSettings.globalize_path(CRYSTAL_VIDEO)) != OK:
		show_result_help("教学视频", "无法打开本地演示视频。")

func show_result_help(title: String, description: String) -> void:
	var help := learning_dialog(title, Vector2i(580, 380))
	var copy := TextEdit.new()
	copy.editable = false
	copy.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	copy.text = description
	copy.add_theme_font_size_override("font_size", 17)
	help.add_child(copy)
	help.popup_centered()

func save_progress() -> bool:
	var settings := ConfigFile.new()
	if FileAccess.file_exists(save_path) and settings.load(save_path) != OK:
		save_warning = true
		return false
	settings.set_value("journey", "completed", completed.keys())
	for index in SAVE_KEYS.size():
		settings.set_value("journey", SAVE_KEYS[index], completed_by_mode[index])
	settings.set_value("journey", "course", course)
	for mode in SAVE_KEYS.size():
		settings.set_value("energy", SAVE_KEYS[mode], energy_by_mode[mode])
	for mode in SAVE_KEYS.size():
		var key: String = "accuracy" if mode == 1 else SAVE_KEYS[mode] + "_accuracy"
		settings.set_value("ai", key, accuracy_by_mode[mode])
	return write_settings(settings)

func write_settings(settings: ConfigFile) -> bool:
	var tmp := save_path + ".tmp"
	if settings.save(tmp) != OK:
		return false
	var result := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),
		ProjectSettings.globalize_path(save_path))
	return result == OK
