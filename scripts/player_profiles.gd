extends RefCounted

## 本机口令用来避免孩子们误开彼此的进度。游戏存档本身仍可在本机编辑。
var nickname := ""
var save_path := ""
var _guest_path := ""
var _index_path := ""
var _name_format := RegEx.create_from_string("^[\\p{Han}a-zA-Z0-9]{1,12}\\z")
var _pin_format := RegEx.create_from_string("^[0-9]{4}\\z")

func setup(legacy_save_path: String) -> void:
	_guest_path = legacy_save_path
	_index_path = legacy_save_path + ".profiles.cfg"
	nickname = ""
	save_path = _guest_path

func last_nickname() -> String:
	var index := ConfigFile.new()
	if not FileAccess.file_exists(_index_path) or index.load(_index_path) != OK:
		return ""
	var last := str(index.get_value("recent", "nickname", ""))
	return last if _name_format.search(last) != null else ""

func register(player_name: String, pin: String) -> String:
	return _open_profile(player_name.strip_edges(), pin, true)

func login(player_name: String, pin: String) -> String:
	return _open_profile(player_name.strip_edges(), pin, false)

func _open_profile(player_name: String, pin: String, creating: bool) -> String:
	if _name_format.search(player_name) == null:
		return "昵称请用 1 到 12 个汉字、字母或数字"
	if _pin_format.search(pin) == null:
		return "请输入 4 位数字口令"
	if _guest_path.is_empty():
		return "本机档案尚未准备好"
	var index := ConfigFile.new()
	if FileAccess.file_exists(_index_path) and index.load(_index_path) != OK:
		return "无法读取本机档案，请先用游客模式"
	var key := "player_" + player_name.to_lower()
	var salt: String
	if creating:
		if index.has_section(key):
			return "这个昵称已有档案，请登录或换个昵称"
		salt = Crypto.new().generate_random_bytes(16).hex_encode()
		if salt.length() != 32:
			return "暂时无法创建档案，请稍后再试"
		index.set_value(key, "nickname", player_name)
		index.set_value(key, "salt", salt)
		index.set_value(key, "digest", _digest(pin, salt))
	else:
		if not index.has_section(key):
			return "没有找到这个昵称，请先创建档案"
		salt = str(index.get_value(key, "salt", ""))
		player_name = str(index.get_value(key, "nickname", ""))
		if salt.length() != 32 or not salt.is_valid_hex_number() or "player_" + player_name.to_lower() != key:
			return "无法读取这个档案，请先用游客模式"
		if index.get_value(key, "digest", "") != _digest(pin, salt):
			return "口令不对，再试一次吧"

	# 改名替换，避免写到一半退出时丢失其他孩子的档案。
	if creating or index.get_value("recent", "nickname", "") != player_name:
		index.set_value("recent", "nickname", player_name)
		var tmp := _index_path + ".tmp"
		if index.save(tmp) != OK or DirAccess.rename_absolute(
				ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(_index_path)) != OK:
			return "无法保存本机档案，请检查存储空间"
	nickname = player_name
	# 仅使用随机十六进制编号构造路径，绝不用昵称作为文件名。
	save_path = _guest_path + "." + salt + ".cfg"
	return ""

func _digest(pin: String, salt: String) -> String:
	var value := pin
	for i in 4096:
		value = (salt + value).sha256_text()
	return value
