extends Node3D

@export var phase_tracks: Array[AudioStream] = []

func _ready() -> void:
	SettingsOverlay._exit_box_visibility()
	MusicManager.play_random_track(phase_tracks)
