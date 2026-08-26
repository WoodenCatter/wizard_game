extends Node

## 所有游戏BGM和音效的统一入口。该节点为PAUSABLE，游戏暂停时播放器会一起暂停。
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const SFX_POOL_SIZE := 6

var bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ensure_audio_bus(MUSIC_BUS)
	_ensure_audio_bus(SFX_BUS)
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BGMPlayer"
	bgm_player.bus = MUSIC_BUS
	bgm_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(bgm_player)
	for index in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % (index + 1)
		player.bus = SFX_BUS
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(player)
		_sfx_players.append(player)
	GameState.settings_changed.connect(_apply_saved_volumes)
	_apply_saved_volumes()


func play_bgm(stream: AudioStream, restart: bool = false) -> void:
	if stream == null:
		return
	if bgm_player.stream == stream and bgm_player.playing and not restart:
		return
	bgm_player.stream = stream
	bgm_player.play()


func stop_bgm() -> void:
	bgm_player.stop()


func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if stream == null or _sfx_players.is_empty():
		return
	var player := _sfx_players[_next_sfx_index]
	_next_sfx_index = (_next_sfx_index + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.25, 4.0)
	player.play()


func set_music_volume(linear_volume: float) -> void:
	_set_bus_linear_volume(MUSIC_BUS, linear_volume)


func set_sfx_volume(linear_volume: float) -> void:
	_set_bus_linear_volume(SFX_BUS, linear_volume)


func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), muted)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(SFX_BUS), muted)


func _ensure_audio_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func _set_bus_linear_volume(bus_name: StringName, linear_volume: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var clamped := clampf(linear_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus_index, -80.0 if clamped <= 0.0001 else linear_to_db(clamped))


func _apply_saved_volumes() -> void:
	set_music_volume(float(GameState.get_setting(&"music_volume", 0.80)))
	set_sfx_volume(float(GameState.get_setting(&"sfx_volume", 0.90)))
