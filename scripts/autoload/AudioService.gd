extends Node

const CHANNELS := 20
const MAX_QUEUE := 24
const FADE_TIME := 0.40
const MUSIC_GAIN := 0.16

var music_volume := 1.0
var sfx_volume := 1.0
var _available: Array[AudioStreamPlayer]
var _queue: Array[Dictionary]
var _active: Dictionary
var _music: Array[AudioStreamPlayer]
var _music_weights: Array[float] = [0.0, 0.0]
var _tracking := 0
var _music_id := ""
var _fade: Tween
var _output_enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_output_enabled = DisplayServer.get_name() != "headless"
	for i in CHANNELS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.finished.connect(_return_player.bind(player))
		_available.append(player)
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_music.append(player)
	EventBus.settings_changed.connect(apply_volumes)
	apply_volumes()


func apply_volumes() -> void:
	music_volume = clampf(float(SaveGame.get_setting("music", 1.0)), 0.0, 1.5)
	sfx_volume = clampf(float(SaveGame.get_setting("sfx", 1.0)), 0.0, 1.5)
	for i in _music.size():
		_set_music_weight(_music_weights[i], i)
	for player: AudioStreamPlayer in _active:
		var request: Dictionary = _active[player]
		player.volume_db = linear_to_db(maxf(float(request["gain"]) * sfx_volume, 0.0001))


func play_music(id: String) -> void:
	if id == _music_id and (_music[_tracking].playing or not _output_enabled):
		return
	var stream: AudioStreamWAV = AssetRegistry.get_audio(id) as AudioStreamWAV
	if stream == null:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	var former: int = _tracking
	_tracking = 1 - _tracking
	_music_id = id
	var incoming: AudioStreamPlayer = _music[_tracking]
	var looping: AudioStreamWAV = stream.duplicate()
	looping.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looping.loop_begin = 0
	looping.loop_end = int(round(looping.get_length() * looping.mix_rate))
	incoming.stream = looping
	_set_music_weight(0.0, _tracking)
	if _output_enabled:
		incoming.play()
	_fade = create_tween().set_parallel(true)
	_fade.tween_method(_set_music_weight.bind(_tracking), 0.0, 1.0, FADE_TIME)
	_fade.tween_method(_set_music_weight.bind(former), _music_weights[former], 0.0, FADE_TIME)
	_fade.chain().tween_callback(_music[former].stop)


func stop_music() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_music_id = ""
	_fade = create_tween().set_parallel(true)
	for i in _music.size():
		_fade.tween_method(_set_music_weight.bind(i), _music_weights[i], 0.0, FADE_TIME)
	_fade.chain().tween_callback(_stop_music_players)


func _stop_music_players() -> void:
	for player: AudioStreamPlayer in _music:
		player.stop()


func _set_music_weight(weight: float, index: int) -> void:
	_music_weights[index] = weight
	_music[index].volume_db = linear_to_db(maxf(weight * music_volume * MUSIC_GAIN, 0.0001))


func play(id: String, allow_overlap := false, pitch := 1.0, volume := 1.0) -> void:
	if not allow_overlap:
		for queued: Dictionary in _queue:
			if queued["id"] == id:
				return
		for request: Dictionary in _active.values():
			if request["id"] == id:
				return
	_queue.append({"id": id, "pitch": pitch, "gain": volume})
	if _queue.size() > MAX_QUEUE:
		_queue.pop_front()


func _process(_delta: float) -> void:
	if _queue.is_empty() or _available.is_empty():
		return
	var request: Dictionary = _queue.pop_front()
	var stream: AudioStream = AssetRegistry.get_audio(str(request["id"]))
	if stream == null:
		return
	var player: AudioStreamPlayer = _available.pop_front()
	_active[player] = request
	player.stream = stream
	player.pitch_scale = float(request["pitch"])
	player.volume_db = linear_to_db(maxf(float(request["gain"]) * sfx_volume, 0.0001))
	if _output_enabled:
		player.play()
	else:
		_return_player(player)


func _return_player(player: AudioStreamPlayer) -> void:
	_active.erase(player)
	_available.append(player)
