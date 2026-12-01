extends Node3D

@export var lvl1: GPUParticles3D
@export var lvl2_r: GPUParticles3D
@export var lvl2_l: GPUParticles3D
@export var lvl3_r: GPUParticles3D
@export var lvl3_l: GPUParticles3D

#func _ready() -> void:
	#if particles:
		#particles.restart()
		#particles.emitting = true
		#

func _blast(lvl: int) -> void:
	if lvl >= 1:
		lvl1.emitting = true
	if lvl >= 2:
		lvl2_r.emitting = true
		lvl2_l.emitting = true
	if lvl >= 3:
		lvl3_r.emitting = true
		lvl3_l.emitting = true
		
	var wait_time: float = (lvl1.lifetime / lvl1.speed_scale) + 0.2
	await get_tree().create_timer(wait_time).timeout
	
	queue_free()
