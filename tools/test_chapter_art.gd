extends SceneTree

## 对实际裁切后的像素做指纹检查，避免不同区域误用同一幅画。
const Art := preload("res://scripts/journey_art.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Copy := preload("res://scripts/landing_text.gd")
const LANGUAGES := ["简中", "繁中", "英文"]

var failures := 0
var covers: Array[AtlasTexture] = []
var fingerprints := {}

func check(ok: bool, detail: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", detail)
	return ok

func _initialize() -> void:
	var total := 0
	check(Catalog.CHAPTER_COUNT == 14, "应有 14 章")
	for chapter in Catalog.CHAPTER_COUNT:
		total += Catalog.chapter_level_count(chapter)
		check_cover(chapter)
	check(total == 920, "应保留 920 关")
	check(fingerprints.size() == 14, "应有 14 幅独立插画")
	for language in LANGUAGES.size():
		check_text(language)
	print("章节插画 %d 幅，课程 %d 关，三语标题与简介检查完成，失败 %d" % [
		fingerprints.size(), total, failures])
	quit(1 if failures else 0)

func check_cover(chapter: int) -> void:
	var prefix := "第 %d 章 " % (chapter + 1)
	var cover := Art.cover(chapter)
	if not check(cover != null and cover.atlas != null, prefix + "缺少图集"):
		return
	var bounds := Rect2(Vector2.ZERO, cover.atlas.get_size())
	var area := cover.region
	if not check(area.has_area() and bounds.encloses(area), prefix + "裁切越界"):
		return
	check(area.size.x > 700 and area.size.y > 390, prefix + "插画尺寸过小")
	check(absf(area.size.aspect() - 16.0 / 9.0) < 0.05, prefix + "插画比例应接近 16:9")
	for other in covers:
		if other.atlas == cover.atlas:
			check(not area.intersects(other.region), prefix + "与前面的插画裁切区域重叠")
	covers.append(cover)
	var pixels := cover.get_image()
	if not check(pixels != null and not pixels.is_empty() and pixels.get_used_rect().has_area(),
			prefix + "无法读取有效像素"):
		return
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(pixels.get_data())
	var key := digest.finish().hex_encode()
	check(not fingerprints.has(key), prefix + "重复使用第 %d 章插画" % fingerprints.get(key, 0))
	fingerprints[key] = chapter + 1

func check_text(language: int) -> void:
	var titles := {}
	var han := RegEx.create_from_string("\\p{Han}")
	for chapter in Catalog.CHAPTER_COUNT:
		var prefix := "第 %d 章%s" % [chapter + 1, LANGUAGES[language]]
		var title := Copy.title(chapter, language).strip_edges()
		var intro := Copy.intro(chapter, language).strip_edges()
		check(not title.is_empty() and not titles.has(title), prefix + "标题缺失或重复")
		check(not intro.is_empty(), prefix + "缺少简介")
		titles[title] = true
		if language == 0:
			check(title == Catalog.chapter_title(chapter), prefix + "标题与目录不同")
		elif language == 2:
			check(han.search(title + intro) == null, prefix + "缺少英文翻译")
