extends Node3D

@export var emitter: ParticleProcessMaterial

func _increase_spread(spread_value: float) -> void:
	emitter.spread = spread_value
