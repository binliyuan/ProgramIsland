extends TextureRect

const Art := preload("res://scripts/journey_art.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const UI := preload("res://scripts/sprout_ui.gd")

func _init(index: int) -> void:
	name = "Landscape%d" % index
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.illustrate(self, index)

## 航线用竖幅，关卡侧栏用横幅。两处都取自首页的同一张插画。
func build_card(parent: Button, index: int, wins: int, ui: UI) -> void:
	var count := Catalog.chapter_level_count(index)
	var card := ui.card(parent, Rect2())
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	offset_bottom = -138
	var badge := ui.label(card, Rect2(19, 19, 92, 32), 15, UI.PAPER, true)
	badge.text = "第 %02d 章" % (index + 1)
	badge.add_theme_stylebox_override("normal", ui.style(Color("#113e52e8"), 15, UI.GOLD))
	var text_panel := Control.new()
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(text_panel)
	text_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	text_panel.offset_top = -135
	var title := ui.label(text_panel, Rect2(), 25, UI.INK, true)
	title.text = Catalog.chapter_title(index)
	_place_row(title, 4, 45)
	var skill := ui.label(text_panel, Rect2(), 16, UI.TEAL)
	skill.text = Catalog.chapter_subtitle(index)
	_place_row(skill, 48, 27)
	var progress := ProgressBar.new()
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.show_percentage = false
	progress.max_value = count
	progress.value = wins
	progress.add_theme_stylebox_override("background", ui.style(Color("#dcdac6"), 4))
	progress.add_theme_stylebox_override("fill", ui.style(Color("#249f83"), 4))
	text_panel.add_child(progress)
	_place_row(progress, 86, 6, 28)
	var status := ui.label(text_panel, Rect2(), 14, UI.MUTED)
	status.text = "%s    %d / %d" % ["已完成" if wins == count else "学习进度", wins, count]
	_place_row(status, 96, 26)
	var highlight := ui.style(Color.TRANSPARENT, 22, Color("#ffd780"), 3)
	highlight.shadow_color = Color("#ffce6890")
	highlight.shadow_size = 10
	for state in ["focus", "hover", "pressed"]:
		parent.add_theme_stylebox_override(state, highlight)
	parent.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	parent.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.mouse_entered.connect(func(): title.modulate = Color("#94ffd7"))
	parent.mouse_exited.connect(func(): title.modulate = Color.WHITE)

func _place_row(item: Control, y: int, height: int, margin := 0) -> void:
	item.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	item.offset_left = margin
	item.offset_right = -margin
	item.offset_top = y
	item.offset_bottom = y + height
