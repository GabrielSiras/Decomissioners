extends Node

@export var default_bus: String = "Music"

var _player: AudioStreamPlayer
var _last_random_track: AudioStream
var _current_phase_pool: Array[AudioStream] = []
var _auto_cycle_phase: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = default_bus
	add_child(_player)
	_player.finished.connect(_on_player_finished)


func play_track(stream: AudioStream, from_position: float = -1.0) -> void:
	if stream == null:
		return

	_auto_cycle_phase = false

	if _player.stream == stream and _player.playing:
		return

	var pos := from_position
	if pos < 0.0 and _player.stream == stream:
		pos = _player.get_playback_position()

	_player.stream = stream
	_player.play(maxf(pos, 0.0))


func play_random_track(tracks: Array[AudioStream], avoid_repeat: bool = true, auto_next: bool = true) -> void:
	var valid_tracks := tracks.filter(func(t): return t != null)
	if valid_tracks.is_empty():
		_auto_cycle_phase = false
		return

	_current_phase_pool = valid_tracks.duplicate()
	_auto_cycle_phase = auto_next

	var pool := valid_tracks
	if avoid_repeat and valid_tracks.size() > 1 and _last_random_track in valid_tracks:
		pool = valid_tracks.filter(func(t): return t != _last_random_track)

	var chosen: AudioStream = pool.pick_random()
	_last_random_track = chosen

	_player.stop()
	_player.stream = chosen
	_player.play(0.0)


func stop_music() -> void:
	_auto_cycle_phase = false
	_player.stop()


func _on_player_finished() -> void:
	if _auto_cycle_phase and not _current_phase_pool.is_empty():
		play_random_track(_current_phase_pool, true, true)
