extends Control

## 小节分页只使用章内关号，发出请求时再换算为存档 ID。
signal level_requested(id: int)
signal chapter_requested(index: int)
signal back_requested
signal panorama_requested
signal exit_demo_requested

const UI := preload("res://scripts/sprout_ui.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Rules := preload("res://scripts/campaign_rules.gd")
const World := preload("res://scripts/trail_world.gd")
const Preview := preload("res://scripts/trail_preview.gd")
const RouteGesture := preload("res://scripts/route_gesture.gd")
const Art := preload("res://scripts/journey_art.gd")
const DAY := preload("res://assets/sprout/route/cloud-sea.png")
const PAPER := Color("#fff9e6")
const GOLD := Color("#ffdb85")
const DEEP := Color("#0d334de8")
const EDGE := Color("#fff2c69a")
const MINT := Color("#8eefd3")
const PER_PAGE := 5

@onready var stage: Control = $Stage
@onready var hud: Control = $Stage/Overlay
@onready var sky: TextureRect = $Stage/Sky
@onready var world: World = $Stage/View/Viewport/World

var ui := UI.new()
var chapter := 0
var section := 0
var page := 0
var first_open := 1
var demo := false
var pages: Array[Vector3i] = [] # 小节索引、第一关、关数
var section_pages: Array[int] = []
var sections: Array[Button] = []
var done: Dictionary[int, int] = {}
var markers: Dictionary[int, Button] = {}
var data: Callable
var lessons: Dictionary[int, Dictionary] = {}
var gesture: RouteGesture
var hud_range: Label
var previous: Button
var following: Button
var preview: Preview
var heading: Label
var task: Label
var metrics: Label
var action: Button
var selected := -1
var _motion: Tween
var _offset := 0.0
var _page_width := 1280.0
var _drag_origin := 0.0
var _aspect: Window.ContentScaleAspect
var _sky_origin := Vector2.ZERO
var _hovered := -1
var _hover_time := 0.0
var _touch := OS.has_feature("android")
var _details: Panel

func _ready() -> void:
	_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	gesture = RouteGesture.new(stage, Vector2(155, 571), _hit)
	gesture.tapped.connect(_tap)
	gesture.drag_started.connect(_begin_drag)
	gesture.dragged.connect(_drag)
	gesture.released.connect(shift)
	if _touch:
		$Stage/View/Viewport.msaa_3d = Viewport.MSAA_2X
	resized.connect(_layout)
	_layout()

func _exit_tree() -> void:
	get_window().content_scale_aspect = _aspect

func _layout() -> void:
	gesture.cancel()
	var ratio := minf(size.x / 1280, size.y / 800)
	if ratio <= 0:
		return
	stage.scale = Vector2.ONE * ratio
	stage.position = (size - Vector2(1280, 800) * ratio) * 0.5
	var area := (size / ratio).round()
	_page_width = area.x
	var corner := ((Vector2(1280, 800) - area) * 0.5).round()
	if _touch:
		# 翻页步长取自安全区，只有远景及三维画面延伸到屏幕边缘。
		var bleed := ((get_viewport_rect().size - size).max(Vector2.ZERO) / ratio).ceil()
		area += 2 * bleed
		corner -= bleed
	_sky_origin = corner - Vector2(24, 15)
	sky.position = _sky_origin
	sky.size = area + Vector2(48, 30)
	$Stage/View/Viewport.size = Vector2i(area)
	$Stage/View.size = area
	$Stage/View.position = corner
	world.set_view(area, corner)
	if _touch and _details:
		_fit_touch_controls()

func _fit_touch_controls() -> void:
	# 超宽屏增加小节间距和任务说明宽度，不改变五个岛的投影坐标。
	var extra := clampf((_page_width - 1280) * 0.5, 0, 192)
	var width := sections[0].size.x
	var stride := width + 10 + minf(40, 2 * extra / sections.size())
	for i in sections.size():
		sections[i].position.x = 640 - width * 0.5 + (i - (sections.size() - 1) * 0.5) * stride
	_details.position.x = 40 - extra
	_details.size.x = 1200 + 2 * extra
	for label: Label in [heading, task, metrics]:
		label.size.x = 640 + 2 * extra
	action.position.x = 948 + 2 * extra

func setup(index: int, start_section: int, next: int, completed: Array, energy: Dictionary,
		demonstration: bool, lesson: Callable, return_to := 0) -> void:
	chapter = index
	first_open = next
	demo = demonstration
	data = lesson
	var night := chapter >= Catalog.FIRST_AI
	sky.texture = Art.sky(true) if night else DAY
	var counts := Catalog.chapter_counts(chapter)
	var total := Catalog.main_level_count(chapter)
	var wins := 0
	var score := 0
	for n in range(1, Catalog.chapter_level_count(chapter) + 1):
		var id := Catalog.level_id(n, chapter)
		if completed.has(id):
			done[n] = energy.get(id, 0)
			if n <= total:
				wins += 1
				score += done[n]
	var number := 1
	var initial := return_to if return_to > 0 else first_open
	for s in counts.size():
		section_pages.append(pages.size())
		var amount: int = counts[s]
		for offset in range(0, amount, PER_PAGE):
			var group := Vector3i(s, number + offset, mini(PER_PAGE, amount - offset))
			if initial >= group.y and initial < group.y + group.z:
				page = pages.size()
			pages.append(group)
		number += amount
	if start_section >= 0 and start_section < counts.size() and start_section != pages[page].x:
		page = section_pages[start_section]
	world.setup(chapter, first_open, done, demo, night)
	_header(wins, score, total, night)
	_tabs(counts)
	_footer()
	if _touch:
		_fit_touch_controls()
	_select_page(page, initial)
	var pollen := ui.ornament(stage, "pollen")
	stage.move_child(pollen, hud.get_index())

func _panel(parent: Control, bounds: Rect2, fill := DEEP, radius := 23, stroke := EDGE) -> Panel:
	var node := Panel.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	var box := ui.style(fill, radius, stroke)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 3)
	box.shadow_color = Color("#0a245731")
	node.add_theme_stylebox_override("panel", box)
	ui.place(parent, node, bounds)
	return node

func _pill(parent: Control, id: String, bounds: Rect2, caption: String, callback: Callable,
		px := 17, fill := DEEP, ink := PAPER) -> Button:
	var button := ui.button(parent, id, bounds, callback, px, ink)
	button.text = caption
	_paint(button, fill, ink)
	return button

func _paint(button: Button, fill: Color, ink: Color) -> void:
	var radius := roundi(button.size.y * 0.5)
	for state in ["normal", "focus", "hover", "pressed", "disabled"]:
		var bg := fill
		if state in ["hover", "focus"]:
			bg = fill.lightened(0.13)
		elif state == "pressed":
			bg = fill.darkened(0.12)
		button.add_theme_stylebox_override(state, ui.style(bg, radius, GOLD if state == "hover" else EDGE))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)

func _header(wins: int, score: int, total: int, night: bool) -> void:
	var pad := 7 if _touch else 0
	var px := 20 if _touch else 17
	var back := _pill(hud, "BackToMap", Rect2(30, 26 - pad, 150, 49 + 2 * pad), "    浮岛航线", back_requested.emit, px)
	ui.place(back, UI.Ornament.new("left", GOLD), Rect2(10, 9 + pad, 31, 31))
	var shortcut := Rect2(192, 26 - pad, 115, 49 + 2 * pad)
	if demo:
		_pill(hud, "ExitDemo", shortcut, "退出演示", exit_demo_requested.emit, px)
	elif chapter == 0:
		_pill(hud, "Panorama", shortcut, "全景地图", panorama_requested.emit, px)
	var picker := OptionButton.new()
	picker.name = "ChapterPicker"
	for i in Catalog.CHAPTER_COUNT:
		picker.add_item("第 %02d 章    %s" % [i + 1, Catalog.chapter_title(i)])
	picker.select(chapter)
	picker.fit_to_longest_item = false
	picker.item_selected.connect(chapter_requested.emit)
	picker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	picker.alignment = HORIZONTAL_ALIGNMENT_CENTER
	picker.add_theme_font_override("font", ui.bold)
	picker.add_theme_font_size_override("font_size", 31)
	picker.add_theme_color_override("font_outline_color", Color("#153e75c9"))
	picker.add_theme_constant_override("outline_size", 6)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		picker.add_theme_color_override(key, PAPER)
	for state in ["normal","pressed","hover","focus"]:
		picker.add_theme_stylebox_override(state, ui.style(Color.TRANSPARENT if state == "normal" else Color("#12365354"), 26))
	var popup := picker.get_popup()
	popup.add_theme_font_override("font", ui.regular)
	popup.add_theme_font_size_override("font_size", 23 if _touch else 18)
	popup.add_theme_constant_override("v_separation", 15 if _touch else 9)
	if _touch:
		var panel := ui.style(Color("#0d334dfa"), 16, EDGE)
		panel.set_content_margin_all(8)
		popup.add_theme_stylebox_override("panel", panel)
		popup.add_theme_stylebox_override("hover", ui.style(Color("#10675e"), 12))
		popup.add_theme_color_override("font_color", PAPER)
		popup.add_theme_color_override("font_hover_color", GOLD)
	ui.place(hud, picker, Rect2(481, 16, 318, 58))
	var caption := ui.label(hud, Rect2(460, 71, 360, 23), 18 if _touch else 16, PAPER, true)
	caption.text = Catalog.chapter_subtitle(chapter)
	caption.add_theme_color_override("font_outline_color", Color("#174777d1"))
	caption.add_theme_constant_override("outline_size", 4)
	ui.place(hud, Icon.new("wings", GOLD), Rect2(465, 71, 350, 23))
	var tally := _panel(hud, Rect2(936, 26, 314 + pad, 49))
	ui.place(tally, Icon.new("flag", MINT), Rect2(16, 13, 23, 23))
	var count_px := 17 if _touch else 16
	ui.label(tally, Rect2(42, 0, 100 + pad, 49), count_px, PAPER, true).text = "本章 %d/%d" % [wins, total]
	ui.place(tally, Icon.new("star", GOLD), Rect2(151, 13, 23, 23))
	ui.label(tally, Rect2(175, 0, 128 + pad, 49), count_px, GOLD, true).text = "能量 %s/%d" % [Rules.units(score), total * (7 if night else 3)]

func _tabs(counts: Array) -> void:
	var titles := Catalog.chapter_sections(chapter)
	var width := 220 if counts.size() == 5 else 232
	var begin := (1280 - (width + 10) * counts.size() + 10) * 0.5
	var first := 1
	for i in counts.size():
		var wins := 0
		for n in range(first, first + counts[i]):
			wins += int(done.has(n))
		first += counts[i]
		var text := "%s    %d/%d" % [titles[i], wins, counts[i]]
		var bounds := Rect2(begin + i * (width + 10), 107, width, 45)
		var px := 16
		if _touch:
			bounds = bounds.grow_individual(0, 7, 0, 2)
			px = 17 if titles[i].length() > 7 else 19
		var tab := _pill(hud, "Section%d" % i, bounds, text, _jump.bind(section_pages[i]), px)
		sections.append(tab)

func _footer() -> void:
	var pad := 8 if _touch else 0
	var diameter := 41 + 2 * pad
	var strip := _panel(hud, Rect2(509 - 2 * pad, 574 if _touch else 577, 262 + 4 * pad, diameter + 8), DEEP, 23 + pad)
	previous = _pill(strip, "PreviousLevels", Rect2(4, 4, diameter, diameter), "", shift.bind(-1))
	following = _pill(strip, "NextLevels", Rect2(strip.size.x - diameter - 4, 4, diameter, diameter), "", shift.bind(1))
	previous.accessibility_name = "上一段路线"
	following.accessibility_name = "下一段路线"
	ui.ornament(previous, "left", GOLD)
	ui.ornament(following, "right", GOLD)
	hud_range = ui.label(strip, Rect2(5 + diameter, 0, 170, strip.size.y), 19 if _touch else 17, PAPER, true)
	var bar := _panel(hud, Rect2(40, 644, 1200, 133 + pad), Color("#0a3047ee"), 27)
	_details = bar
	preview = Preview.new()
	preview.name = "LevelPreview"
	ui.place(bar, preview, Rect2(12, 4, 230, 100))
	for i in 3:
		var tint: Color = [MINT, GOLD, Color("#dbadff")][i]
		ui.place(bar, Icon.new("flag" if i == 1 else "crystal", tint), Rect2(27 + 71*i, 101, 21, 21))
		var key := ui.label(bar, Rect2(48 + 71*i, 99, 36, 25), 14, tint, true)
		key.text = ["起点", "终点", "晶体"][i]
	ui.place(bar, Icon.new("divider", GOLD), Rect2(249, 20, 8, 94))
	heading = ui.label(bar, Rect2(280, 10, 640, 36), 24 if _touch else 22, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT)
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	task = ui.label(bar, Rect2(280, 46, 640, 50 + pad), 19 if _touch else 17, PAPER, false, HORIZONTAL_ALIGNMENT_LEFT)
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	task.max_lines_visible = 2
	metrics = ui.label(bar, Rect2(280, 96 + pad, 640, 26), 17 if _touch else 15, MINT, true, HORIZONTAL_ALIGNMENT_LEFT)
	action = _pill(bar, "Continue", Rect2(948, 36 - pad * 0.5, 226, 62 + 2 * pad),
			"", _start, 23 if _touch else 21, GOLD, UI.INK)
	ui.ornament(action, "flourish", Color("#a46122"))

func _id(number: int) -> int:
	return Catalog.level_id(number, chapter)

func _caption(number: int) -> String:
	if Catalog.is_extra(number, chapter):
		return "加练 %02d" % Catalog.display_number(number, chapter)
	if Catalog.is_reward(number, chapter):
		return "第 %02d 关 · 奖励关" % number
	return "第 %02d 关" % number

func _available(number: int) -> bool:
	return demo or done.has(number) or Catalog.unlocked(number, chapter, first_open)

func _lesson(number: int) -> Dictionary:
	if not lessons.has(number):
		lessons[number] = data.call(_id(number))
	return lessons[number]

func _select_page(index: int, target := -1) -> void:
	_hovered = -1
	if markers.has(selected):
		_tint(selected, false)
	page = index
	var group := pages[page]
	section = group.x
	for i in sections.size():
		_paint(sections[i], PAPER if section == i else DEEP, UI.INK if section == i else PAPER)
	previous.disabled = page == 0
	following.disabled = page == pages.size() - 1
	previous.modulate.a = 0.4 if previous.disabled else 1.0
	following.modulate.a = 0.4 if following.disabled else 1.0
	var end := group.y + group.z - 1
	var first_label := Catalog.display_number(group.y, chapter)
	var last_label := Catalog.display_number(end, chapter)
	var label := "%02d – %02d" % [first_label, last_label] if group.z > 1 else "%02d" % last_label
	if Catalog.is_extra(group.y, chapter):
		hud_range.text = "加练 %s / %02d" % [label, Catalog.EXTRA_SIZE]
	else:
		hud_range.text = "%s   /   %02d" % [label, Catalog.main_level_count(chapter)]
	var here := first_open if first_open >= group.y and first_open <= end else group.y
	if target >= group.y and target <= end:
		here = target
	_place(float(page))
	world.follow(here)
	selected = -1
	_preview(here)

func _place(value: float) -> void:
	_offset = value
	var live := clampf(value, 0, pages.size() - 1)
	var left := floori(live)
	var right := ceili(live)
	for i in world.pages.keys():
		if i >= left and i <= right:
			continue
		var group := pages[i]
		world.remove_page(i, group.y, group.z)
		for n in range(group.y, group.y + group.z):
			hud.remove_child(markers[n])
			markers[n].queue_free()
			markers.erase(n)
			lessons.erase(n)
	for i in range(left, right + 1):
		if not world.pages.has(i):
			var group := pages[i]
			world.add_page(i, group.y, group.z)
			for n in range(group.y, group.y + group.z):
				_marker(n)
		world.place_page(i, (i - value) * _page_width)
	_update_pins()

func _marker(n: int) -> void:
	var available := _available(n)
	var b := ui.button(hud, "Level%d" % _id(n), Rect2(0, 0, 207, 267), _activate.bind(n), 16, PAPER, Color.TRANSPARENT)
	b.set_meta("number", n)
	b.disabled = not available
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND if available else CURSOR_ARROW
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	markers[n] = b
	var info := _lesson(n)
	var name_text := String(info.name)
	if info.reward:
		var badge := _panel(b, Rect2(62, 188, 83, 27), GOLD, 13, PAPER)
		badge.name = "Reward"
		ui.place(badge, Icon.new("star", UI.INK), Rect2(8, 5, 17, 17))
		ui.label(badge, Rect2(25, 0, 51, 27), 14, UI.INK, true).text = "奖励关"
	var tag := _panel(b, Rect2(5, 218, 197, 48))
	tag.name = "Tag"
	var no := ui.label(tag, Rect2(7, 6, 36, 36), 18 if _touch else 16, UI.INK, true)
	no.name = "Number"
	no.text = "%02d" % Catalog.display_number(n, chapter)
	var title_size := 16 if name_text.length() > 6 else (20 if _touch else 18)
	var title := ui.label(tag, Rect2(45, 1, 123, 46), title_size, PAPER, true)
	title.name = "Title"
	title.text = name_text
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var icon := Icon.new("star" if done.has(n) else ("go" if available else "lock"), GOLD)
	icon.name = "State"
	ui.place(tag, icon, Rect2(167,13,22,22))
	b.accessibility_name = "%s %s %s" % [_caption(n), name_text, "已通关" if done.has(n) else ("可挑战" if available else "待解锁")]
	b.focus_entered.connect(_inspect.bind(n))
	_tint(n, false)

func _tint(n: int, active: bool) -> void:
	var tag := markers[n].get_node("Tag") as Panel
	var ink := UI.INK if active else PAPER
	var fill := GOLD if active else (Color("#10675eed") if done.has(n) else DEEP)
	var frame := ui.style(fill, 24, PAPER if active else EDGE, 2 if active else 1)
	frame.shadow_size = 5
	frame.shadow_color = Color("#08223d52")
	frame.shadow_offset = Vector2(0, 3)
	tag.add_theme_stylebox_override("panel", frame)
	tag.get_node("Title").add_theme_color_override("font_color", ink)
	var no := tag.get_node("Number") as Label
	no.add_theme_stylebox_override("normal", ui.style(UI.INK if active else PAPER, 18))
	no.add_theme_color_override("font_color", PAPER if active else UI.INK)
	var state := tag.get_node("State") as Icon
	state.tint = ink if active or not _available(n) else GOLD
	state.queue_redraw()

func _inspect(n: int) -> void:
	if not gesture.active() and not _sliding() and markers.has(n):
		_preview(n)

func _preview(n: int) -> void:
	if n == selected:
		return
	if markers.has(selected):
		_tint(selected, false)
	selected = n
	world.focus = n
	_tint(n, true)
	var item := _lesson(n)
	heading.text = "%s   %s    ·    %s" % [_caption(n), item.name, item.skill]
	task.text = item.task
	task.tooltip_text = task.text
	var status := "待解锁"
	if demo:
		status = "全关演示"
	elif done.has(n):
		status = "已通关    能量 %s" % Rules.units(done[n])
	elif _available(n):
		status = "可挑战"
	if Catalog.is_extra(n, chapter):
		status += "    不计入主线"
	if item.reward:
		metrics.text = "完成任务即得 3 点能量，行数和步数不扣分      " + status
	else:
		metrics.text = "代码目标 %d 行      步数目标 %d      %s" % [item.code_target, item.step_target, status]
	preview.show_level(item, chapter)
	if demo:
		action.text = "观看演示"
	elif not _available(n):
		action.text = "返回第 %02d 关" % first_open
	elif done.has(n):
		action.text = "再次挑战"
	elif Catalog.is_extra(n, chapter):
		action.text = "开始加练"
	else:
		action.text = "开始挑战" if n == 1 else "继续学习"

func _start() -> void:
	if _available(selected):
		_activate(selected)
		return
	for i in pages.size():
		var group := pages[i]
		if first_open >= group.y and first_open < group.y + group.z:
			_jump(i, first_open)
			return

func _activate(n: int) -> void:
	if _available(n):
		level_requested.emit(_id(n))
	else:
		_preview(n)

func _update_pins() -> void:
	for n in markers:
		markers[n].position = (world.projected(n) - Vector2(103.5, 144)).round()

func _process(delta: float) -> void:
	if not is_node_ready():
		return
	world.cursor = ((stage.get_local_mouse_position() - Vector2(640,400)) / Vector2(640,400)).clamp(-Vector2.ONE, Vector2.ONE)
	sky.position = _sky_origin - world.cursor * 4.0
	_update_pins()
	if _hovered > 0 and _hovered != selected and not gesture.active() and not _sliding():
		_hover_time += delta
		if _hover_time >= 0.15:
			_inspect(_hovered)

func _hit(point: Vector2) -> Button:
	for b in markers.values():
		if b.get_rect().has_point(point):
			return b
	return null

func _tap(b: Button) -> void:
	_hovered = -1
	_activate(b.get_meta("number"))

func _input(event: InputEvent) -> void:
	if not is_node_ready() or pages.is_empty():
		return
	# 进入章节时指针常停在旧地图的岛上，需主动移动后才预览另一关。
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and not gesture.active():
		var pin := _hit(stage.get_global_transform_with_canvas().affine_inverse() * event.position)
		var number: int = pin.get_meta("number") if pin else -1
		if _hovered != number:
			_hovered = number
			_hover_time = 0.0
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		shift(-1 if event.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()
	else:
		gesture.handle(event)

func _sliding() -> bool:
	return _motion and _motion.is_running()

func _jump(index: int, number := -1) -> void:
	if _motion:
		_motion.kill()
	_select_page(index, number)

func _begin_drag() -> void:
	_hovered = -1
	if _motion:
		_motion.kill()
	_drag_origin = _offset
	world.focus = -1

func _drag(dx: float) -> void:
	var value := clampf(_drag_origin - dx / _page_width, page - 1, page + 1)
	var edge := clampf(value, 0, pages.size() - 1)
	_place(edge + (value - edge) * 0.18)

func shift(step: int) -> void:
	if gesture.active():
		return
	if _motion:
		_motion.kill()
	page = clampi(page + step, 0, pages.size() - 1)
	if is_equal_approx(_offset, page):
		_select_page(page)
		return
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_method(_place, _offset, float(page), 0.35 if step else 0.2)
	_motion.tween_callback(_select_page.bind(page))

class Icon extends Control:
	var motif: String
	var tint: Color
	func _init(kind: String, color: Color) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		motif = kind
		tint = color

	func _draw() -> void:
		var c := size * 0.5
		match motif:
			"lock":
				draw_arc(c + Vector2(0,-2), 4.7, PI, TAU, 15, tint, 2.2, true)
				draw_style_box(_lock_style(), Rect2(c + Vector2(-7,-2), Vector2(14,11)))
				draw_circle(c + Vector2(0,3), 1.65, DEEP, true, -1, true)
			"go":
				draw_polyline(PackedVector2Array([c+Vector2(-4,-7), c+Vector2(3,0), c+Vector2(-4,7)]), tint, 2.6, true)
			"star":
				var points := PackedVector2Array()
				for i in 10:
					points.append(c + Vector2.UP.rotated(i * PI / 5.0) * (10 if i%2 == 0 else 5))
				draw_colored_polygon(points, tint)
			"crystal":
				_diamond(c)
			"flag":
				draw_line(Vector2(4,3), Vector2(4,21), tint, 2, true)
				draw_colored_polygon(PackedVector2Array([Vector2(4,3),Vector2(21,8),Vector2(4,13)]), tint)
			"wings":
				for sign_x in [-1,1]:
					draw_line(c + Vector2(sign_x*64,0), c + Vector2(sign_x*134,0), tint, 1.3, true)
					_diamond(c + Vector2(sign_x*61,0))
			"divider":
				draw_line(Vector2(c.x,0), Vector2(c.x,size.y), Color(tint,0.4), 1.2)
				_diamond(c)

	func _diamond(p: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([p + Vector2.LEFT * 4, p + Vector2.UP * 5,
			p + Vector2.RIGHT * 4, p + Vector2.DOWN * 5]), tint)

	func _lock_style() -> StyleBoxFlat:
		var shape := StyleBoxFlat.new()
		shape.set_corner_radius_all(2)
		shape.bg_color = tint
		return shape
