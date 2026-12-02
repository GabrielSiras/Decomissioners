class_name SuperchargeSkill
extends Node

signal skill_executed
signal cancelled

@export_category("Atributos da Sobrecarga")
@export var damage_multiplier: float = 1.5
@export var attack_speed_multiplier: float = 1.8
@export var duration: float = 8.0
@export var cooldown: float = 15.0

@export_category("Referências")
@export var building_ui: Control

@export_category("Áudio")
@export var supercharge_sounds: Array[AudioStream] = []
@export var min_pitch: float = 0.94
@export var max_pitch: float = 1.06
@export var avoid_repeat: bool = true

@onready var sfx_player: AudioStreamPlayer = $SfxPlayer

var is_targeting: bool = false
var is_on_cooldown: bool = false
var _last_sound: AudioStream
var _prev_building_ui_filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	if is_instance_valid(sfx_player):
		sfx_player.bus = "SFX"

func activate_skill_targeting() -> void:
	is_targeting = true
	
	if is_instance_valid(building_ui):
		_prev_building_ui_filter = building_ui.mouse_filter
		building_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _unhandled_input(event: InputEvent) -> void:
	if not is_targeting:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_cancel_targeting()
		cancelled.emit()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var input_pos = event.position
		var clicked_wagon = _raycast_select_wagon(input_pos)

		if is_instance_valid(clicked_wagon):
			if _apply_supercharge_on_wagon(clicked_wagon):
				_play_random_supercharge_sfx()
				_cancel_targeting()
				_start_cooldown()
				skill_executed.emit()
			else:
				print("Escolha um vagão que contenha pelo menos uma torre.")
		else:
			print("O clique funcionou, mas o Raycast NÃO acertou em nada na Layer 2!")

		get_viewport().set_input_as_handled()

func _play_random_supercharge_sfx() -> void:
	if not is_instance_valid(sfx_player):
		return

	var valid: Array[AudioStream] = supercharge_sounds.filter(func(s): return s != null)
	if valid.is_empty():
		return

	var pool: Array[AudioStream] = valid
	if avoid_repeat and valid.size() > 1 and _last_sound in valid:
		pool = valid.filter(func(s): return s != _last_sound)

	var chosen: AudioStream = pool.pick_random()
	_last_sound = chosen

	sfx_player.stream = chosen
	sfx_player.pitch_scale = randf_range(min_pitch, max_pitch)
	sfx_player.play()

func _raycast_select_wagon(screen_pos: Vector2) -> Node3D:
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return null

	var ray_origin = camera.project_ray_origin(screen_pos)
	var ray_end = ray_origin + camera.project_ray_normal(screen_pos) * 2000.0

	var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = 2
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var space_state = camera.get_world_3d().direct_space_state
	var result = space_state.intersect_ray(query)

	if result:
		var hit_collider = result.collider
		var current_node: Node = hit_collider
		while is_instance_valid(current_node):
			if current_node.is_in_group("wagons") or current_node.is_in_group("player_targets"):
				return current_node as Node3D
			current_node = current_node.get_parent()
			
	return null

func _apply_supercharge_on_wagon(target: Node3D) -> bool:
	if not is_instance_valid(target):
		return false

	if target.has_method("has_any_turret") and not target.has_any_turret():
		return false

	if target.has_method("apply_supercharge_to_turrets"):
		var spd: float = UpgradeManager.pick(UpgradeManager.SUPER_ATK_SPEED, "Supercharge")
		var dur: float = UpgradeManager.pick(UpgradeManager.SUPER_DURATION, "Supercharge")
		var dmg: float = UpgradeManager.pick(UpgradeManager.SUPER_DAMAGE_MULT, "Supercharge")
		target.apply_supercharge_to_turrets(dmg, spd, dur)
		return true

	return false

func _cancel_targeting() -> void:
	is_targeting = false
	
	if is_instance_valid(building_ui):
		building_ui.mouse_filter = _prev_building_ui_filter

func _start_cooldown() -> void:
	is_on_cooldown = true
	await get_tree().create_timer(cooldown).timeout
	is_on_cooldown = false
