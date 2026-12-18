extends Node

## 两个播放器跟随主场景。切换页面时暂停淡出的曲子，回来后从原处继续。
const ROUTE := preload("res://assets/music/cloud_voyage.mp3")
const LESSON := preload("res://assets/music/quiet_thinking.mp3")
const FADE_SECONDS := 0.85
# 按成品响度调整，地图约 -28 LUFS，解题时约 -31 LUFS。
const ROUTE_DB := -7.0
const LESSON_DB := -13.0

var enabled := true
# 普通无头回放不解码音乐。音频采集测试可在进入场景前启用混音。
var mix_audio := AudioServer.get_driver_name() != "Dummy" or OS.has_feature("movie")
var route: AudioStreamPlayer
var lesson: AudioStreamPlayer
var _current: AudioStreamPlayer
var _fade: Tween
var _settings_path: String

func setup(guest_path: String) -> void:
	_settings_path = guest_path + ".audio.cfg"
	var settings := ConfigFile.new()
	if FileAccess.file_exists(_settings_path) and settings.load(_settings_path) == OK:
		enabled = settings.get_value("music", "enabled", true) == true
	route = _player(ROUTE)
	lesson = _player(LESSON)

func _exit_tree() -> void:
	route.stop()
	lesson.stop()

func _player(track: AudioStreamMP3) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = track
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.volume_linear = 0.0
	add_child(player)
	return player

func select_track(next: AudioStreamPlayer) -> void:
	if next == _current:
		return
	_current = next
	if enabled:
		_mix(FADE_SECONDS)

func set_enabled(value: bool) -> void:
	enabled = value
	_mix(0.18)
	var settings := ConfigFile.new()
	settings.set_value("music", "enabled", enabled)
	if settings.save(_settings_path) != OK:
		push_warning("未能保存音乐偏好，本次设置仍然生效。")

func _mix(seconds: float) -> void:
	if not mix_audio:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for player: AudioStreamPlayer in [route, lesson]:
		if enabled and player == _current:
			player.stream_paused = false
			if not player.playing:
				player.play()
			var gain := db_to_linear(LESSON_DB if player == lesson else ROUTE_DB)
			_fade.tween_property(player, "volume_linear", gain, seconds)
		elif player.playing:
			_fade.tween_property(player, "volume_linear", 0.0, seconds)
	_fade.chain().tween_callback(_pause_silent)

func _pause_silent() -> void:
	for player: AudioStreamPlayer in [route, lesson]:
		if not enabled or player != _current:
			player.stream_paused = true
