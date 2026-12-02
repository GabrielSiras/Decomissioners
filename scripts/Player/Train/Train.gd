class_name TrainHead
extends Node3D

@export_category("Train Status")
@onready var turret_slots_container: Node3D = $TurretSlots
@export var max_speed: float = 8.0
var health_bar: HealthBarUI = null
@export var max_health: int = 1000
@onready var current_health: int = max_health
@export var current_armor: int = 10
@export var wagons: Array[Wagon] = []
@export var current_speed: float = 0.0
@export var wheel_markers: Array[Marker3D] = []
@export var brake_distance: float = 20.0
@export var checkpoint_indicator: CheckpointIndicator
@export var gate_wait_time: float = 10.0

@export_category("MENUs/HUDs")
@export var defeat_menu: DefeatMenu
@export var speed_lever: SpeedLever
@export var progress_bar: CanvasLayer
@export var destination_node: Node3D


@export_category("UI Health Bars")
@export var health_bar_scene: PackedScene
@export var bar_min_size: Vector2 = Vector2(80, 16)
@export var bar_offset: Vector3 = Vector3(0, 1.5, 1.2)

@export_category("EMP SKILL")
@export var emp_radius: float = 12.0
@export var emp_force: float = 25.0

@export_category("VFXs")
@export var brake_vfx_scene: PackedScene

@export_category("Metal Storage")
@export var metal_capacity: int = 1000
@export var starting_metal: int = 300
var stored_metal: int = 0

@export_category("Level")
@export var level_id: String = "level01"
@export var level_spawner: Node3D
@export var pre_game_controller: Node
var level_finished: bool = false

@export_category("Audio")
@export var train_loops: Array[AudioStream] = []
@export var checkpoint_sfx: Array[AudioStream] = []
@onready var checkpoint_sfx_player: AudioStreamPlayer = get_node_or_null("CheckpointSfxPlayer")
var _last_checkpoint_sfx: AudioStream
@export var min_pitch: float = 0.75
@export var max_pitch: float = 1.0
@export var avoid_repeat_loop: bool = true
@export var min_speed_db: float = -5.0

@onready var train_loop_player: AudioStreamPlayer = $TrainLoopPlayer

var _last_loop: AudioStream
var _loop_was_silent: bool = true
var _pending_loop_swap: bool = false

@onready var level_gates: Array = get_tree().get_nodes_in_group("Level Gates")
@onready var current_gate: Gate = level_gates[0]
@export var current_gate_index: int = 0
@export var spawner_phase_index: int = 0
var base_max_speed: float = 0.0
var brake_vfx_cooldown_timer: float = 0.0
var slots_status: Dictionary = {}
var current_speed_factor: float = 0.0
var velocity: Vector3 = Vector3.ZERO
var start_position: Vector3
var total_distance: float = 0.0
var approaching_gate: bool = true
var is_dead: bool = false
@export var health: float = 200.0:
	set(value):
		health = clamp(value, 0.0, float(max_health))
		if is_instance_valid(health_bar):
			health_bar.health = health
		current_health = int(health)
@export var wagon_scene: PackedScene
var pregame: bool = false
var energy_bar: HealthBarUI = null

func _ready() -> void:
	GameProgress.current_level_id = level_id
	
	base_max_speed = max_speed
	stored_metal = min(starting_metal, metal_capacity)
	MetalManager.register_storage(self)
	add_to_group("wagons")
	add_to_group("player_base")
	add_to_group("player_targets")
	
	health = float(max_health)
	if is_instance_valid(health_bar) and health_bar.has_method("init_health"):
		health_bar.init_health(float(max_health))

	if is_instance_valid(speed_lever):
		speed_lever.braked.connect(_on_train_braked)
		speed_lever.speed_changed.connect(_on_speed_changed)

	start_position = global_position
	_setup_wagon_count()
	_setup_health_bars()
	current_speed = max_speed * current_speed_factor
	
	if is_instance_valid(train_loop_player):
		train_loop_player.bus = "SFX"
		train_loop_player.volume_db = -45.0
		_pick_next_train_loop()
		if train_loop_player.stream != null and not train_loop_player.playing:
			train_loop_player.play()
	
	if is_instance_valid(destination_node):
		total_distance = start_position.distance_to(destination_node.global_position)
	
	_register_all_slots()
	_apply_checkpoint()
	 
	if current_gate_index > 0:
		var start_gate_children = level_gates[current_gate_index-1].get_children()
		for child in start_gate_children:
			if child.get_class() == "CharacterBody3D":
				child.queue_free()
	
	if not CheckpointManager.has_checkpoint_for_level(level_id):
		CheckpointManager.save_checkpoint(self)
	
	for turret in current_gate.get_children():
		turret.add_to_group("spawned_enemies")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_K:
		take_damage(99999)

func _apply_checkpoint() -> void:
	if not CheckpointManager.has_checkpoint_for_level(level_id):
		return

	var d: Dictionary = CheckpointManager.data

	global_position = CheckpointManager.string_to_vec3(str(d["position"]))
	health          = float(d["health"])
	stored_metal    = int(d.get("head_metal", stored_metal))

	var saved_wagons: Dictionary = {}
	var parsed_wagons = JSON.parse_string(str(d.get("wagons", "[]")))
	if parsed_wagons is Array:
		for w_dict in parsed_wagons:
			saved_wagons[String(w_dict["name"])] = w_dict

	var limit_changed: bool = int(d.get("wagon_limit", "-1")) != UpgradeManager.wagon_limit()
	for w in wagons.duplicate():
		if saved_wagons.has(String(w.name)):
			w.health = float(saved_wagons[String(w.name)]["health"])
			w.stored_metal = int(saved_wagons[String(w.name)]["metal"])
		elif not limit_changed:
			remove_child(w)
			w.queue_free()

	_update_wagons_list()
	rearrange_wagons()

	if is_instance_valid(level_spawner) and d.has("spawner_phase_index"):
		level_spawner.current_phase_index = int(d["spawner_phase_index"])
		if level_spawner.has_method("set_phase"):
			level_spawner.set_phase(level_spawner.current_phase_index)

	current_gate_index = int(d.get("current_gate_index", 0))

	for i in range(current_gate_index):
		if i < level_gates.size() and is_instance_valid(level_gates[i]):
			level_gates[i].switch_to_destroyed()

	if current_gate_index < level_gates.size():
		current_gate = level_gates[current_gate_index]
		if is_instance_valid(current_gate):
			current_gate.visible = true

	approaching_gate = true

	var head_turrets: Array = []
	var parsed_head = JSON.parse_string(str(d.get("head_turrets", "[]")))
	if parsed_head is Array:
		head_turrets = parsed_head

	_restore_turrets(self, head_turrets)

	for w in wagons:
		var info = saved_wagons.get(String(w.name))
		if info:
			_restore_turrets(w, info.get("turrets", []))

	MetalManager.refresh()

func _restore_turrets(owner_node: Node, list: Array) -> void:
	for info in list:
		var slot: Node3D = owner_node.turret_slots_container.get_node_or_null(info["slot"])
		if slot == null or not ResourceLoader.exists(info["scene"]):
			continue
		var scene: PackedScene = load(info["scene"])
		var t = scene.instantiate()
		slot.add_child(t)
		t.position = Vector3.ZERO
		t.rotation = Vector3.ZERO
		t.set_meta("scene_path", info["scene"])
		t.set_level(info["level"])
		slots_status[slot] = t
		_watch_turret(t, slot) 
	owner_node.update_energy_bar()

func _process(_delta: float) -> void:
	_update_bar_position()
	
func _update_bar_position() -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(health_bar) or not is_instance_valid(camera):
		return
	var world_pos = global_position + bar_offset
	health_bar.visible = not camera.is_position_behind(world_pos)
	if health_bar.visible:
		health_bar.position = camera.unproject_position(world_pos) - health_bar.size * 0.5
	if is_instance_valid(energy_bar):
		energy_bar.visible = health_bar.visible
		energy_bar.position = health_bar.position + Vector2(0, health_bar.size.y + 2)

func _setup_health_bars() -> void:
	var hud_container = get_tree().current_scene.find_child("HealthBarsLayer", true, false)
	if not hud_container:
		print("⚠️ HealthBarsLayer não encontrado na HUD!")
		return

	for child in hud_container.get_children():
		child.queue_free()

	if health_bar_scene:
		var head_bar = health_bar_scene.instantiate()
		hud_container.add_child(head_bar)
		_prepare_bar(head_bar)
		head_bar.init_health(float(max_health))
		health_bar = head_bar
		_make_energy_bar(self, hud_container)

	for wagon in wagons:
		if is_instance_valid(wagon) and health_bar_scene:
			var wagon_bar = health_bar_scene.instantiate()
			hud_container.add_child(wagon_bar)
			_prepare_bar(wagon_bar)
			wagon_bar.init_health(float(wagon.max_health))
			wagon.health_bar = wagon_bar
			_make_energy_bar(wagon, hud_container)

func _prepare_bar(bar: Control) -> void:
	bar.custom_minimum_size = bar_min_size
	bar.size = bar_min_size

func _make_energy_bar(owner_node: Node, layer: Node) -> void:
	var bar: HealthBarUI = health_bar_scene.instantiate()
	layer.add_child(bar)
	_prepare_bar(bar)
	bar.custom_minimum_size.y = 4
	bar.size.y = 8
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.378, 0.176, 1.0)
	bar.add_theme_stylebox_override("fill", fill)
	bar.init_health(float(owner_node.energy_capacity()))
	bar.health = float(owner_node.free_energy())
	owner_node.energy_bar = bar

func _physics_process(delta: float) -> void:	
	if brake_vfx_cooldown_timer > 0.0:
		brake_vfx_cooldown_timer -= delta

	var actual_speed: float = 0.0 if pregame else max(0.0, current_speed)
	velocity = -global_transform.basis.z * actual_speed
	global_position += velocity * delta

	if speed_lever and base_max_speed > 0.0:
		var visual_factor = clamp(current_speed / base_max_speed, 0.0, 1.0)
		speed_lever.update_slider_visual(visual_factor)
		
	if not pregame and global_position.distance_to(current_gate.global_position) - 5 <= brake_distance * current_speed_factor and approaching_gate == true:
		brake_at_gate()
	
	_update_train_loop_audio(delta, actual_speed)
	_update_progress()

func _update_train_loop_audio(delta: float, actual_speed: float) -> void:
	if not is_instance_valid(train_loop_player):
		return
	if train_loop_player.stream == null and train_loops.is_empty():
		return

	var speed_ratio: float = clampf(actual_speed / max_speed, 0.0, 1.0) if max_speed > 0.0 else 0.0
	train_loop_player.pitch_scale = lerpf(min_pitch, max_pitch, speed_ratio)

	var target_db: float
	if _pending_loop_swap or actual_speed <= 0.05:
		target_db = -45.0
	else:
		target_db = lerpf(min_speed_db, 0.0, speed_ratio)
	
	train_loop_player.volume_db = lerpf(train_loop_player.volume_db, target_db, delta * 8.0)

	var is_silent: bool = train_loop_player.volume_db <= -42.0

	if _pending_loop_swap and is_silent:
		_pending_loop_swap = false
		_pick_next_train_loop()
		_loop_was_silent = true
	elif _loop_was_silent and not is_silent and actual_speed > 0.05:
		if not train_loop_player.playing:
			train_loop_player.play()
		_loop_was_silent = false
		_pick_next_train_loop()

	if is_silent:
		_loop_was_silent = true

func _pick_next_train_loop() -> void:
	if not is_instance_valid(train_loop_player) or train_loop_player.stream == null and train_loops.is_empty():
		return

	var valid: Array[AudioStream] = train_loops.filter(func(s): return s != null)
	if valid.is_empty():
		return

	var pool: Array[AudioStream] = valid
	if avoid_repeat_loop and valid.size() > 1 and _last_loop in valid:
		pool = valid.filter(func(s): return s != _last_loop)

	var chosen: AudioStream = pool.pick_random()
	_last_loop = chosen

	if train_loop_player.stream != chosen:
		var was_playing: bool = train_loop_player.playing
		train_loop_player.stream = chosen
		if was_playing:
			train_loop_player.play(0.0)


func stop_train_loop() -> void:
	_pending_loop_swap = false
	if is_instance_valid(train_loop_player):
		train_loop_player.stop()

func get_z_range() -> Vector2:
	var head_z: float = global_position.z
	var tail_z: float = head_z
	for w in wagons:
		if is_instance_valid(w):
			tail_z = max(tail_z, w.global_position.z)
	return Vector2(head_z, tail_z)

func _on_train_braked() -> void:
	trigger_brake_vfx()

func trigger_brake_vfx() -> void:
	if brake_vfx_cooldown_timer > 0.0:
		return

	if not brake_vfx_scene or wheel_markers.is_empty():
		return

	brake_vfx_cooldown_timer = 0.4

	for marker in wheel_markers:
		if is_instance_valid(marker):
			var vfx = brake_vfx_scene.instantiate()
			marker.add_child(vfx)

func _clean_wagons_list() -> void:
	wagons = wagons.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())

func _setup_wagon_count() -> void:
	var wanted: int = UpgradeManager.wagon_limit() - 1
	_update_wagons_list()

	while wagons.size() > wanted:
		var old: Wagon = wagons.pop_back()
		remove_child(old)
		old.queue_free()

	while wagons.size() < wanted and wagon_scene:
		var last: Node3D = wagons.back() if not wagons.is_empty() else self
		var w: Wagon = wagon_scene.instantiate()
		add_child(w)
		w.name = "Wagon%d" % (wagons.size() + 1)
		var dist: float = last.follow_distance if last is Wagon else 3.5
		w.global_position = last.global_position + last.global_transform.basis.z * dist
		wagons.append(w)

	rearrange_wagons()

func rearrange_wagons() -> void:
	wagons = wagons.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())
	
	if wagons.is_empty():
		return
		
	if "target" in wagons[0]:
		wagons[0].target = self
		
	for i in range(1, wagons.size()):
		if "target" in wagons[i]:
			wagons[i].target = wagons[i - 1]

func get_train_center_position() -> Vector3:
	_clean_wagons_list()
	
	if wagons.is_empty():
		return global_position
		
	var last_wagon = wagons[-1]
	if is_instance_valid(last_wagon):
		return (global_position + last_wagon.global_position) * 0.5
		
	return global_position

func _register_all_slots() -> void:
	slots_status.clear()
	
	if is_instance_valid(turret_slots_container):
		for slot in turret_slots_container.get_children():
			slots_status[slot] = null
			
	for wagon in wagons:
		if is_instance_valid(wagon) and wagon.has_node("TurretSlots"):
			for slot in wagon.get_node("TurretSlots").get_children():
				slots_status[slot] = null

func _update_wagons_list() -> void:
	wagons.clear()
	for child in get_children():
		if child is Wagon:
			wagons.append(child)

func _update_progress() -> void:
	if not progress_bar or not is_instance_valid(destination_node) or total_distance <= 0.0:
		return
		
	var current_distance = global_position.distance_to(destination_node.global_position)
	var distance_traveled = total_distance - current_distance
	var progress_percentage = (distance_traveled / total_distance) * 100.0
	
	if progress_bar.has_method("update_progress"):
		progress_bar.update_progress(progress_percentage)
	elif progress_bar.has_node("ProgressBar"):
		progress_bar.get_node("ProgressBar").value = progress_percentage

	if current_distance <= 1.2:
		_on_destination_reached()

func _exit_tree() -> void:
	stop_train_loop()

func _on_destination_reached() -> void:
	if level_finished:
		return
	level_finished = true

	GameProgress.complete_level(level_id)
	CheckpointManager.clear()
	stop_train_loop()
	var win_menu_scene = load("res://scenes/UI-UX/UI/MENUs/WinMenu.tscn")
	if win_menu_scene:
		var win_menu_instance = win_menu_scene.instantiate()
		get_tree().current_scene.add_child(win_menu_instance)
		get_tree().paused = true
	
func _on_speed_changed(factor: float) -> void:
	current_speed_factor = factor
	current_speed = max_speed * current_speed_factor

func get_available_slots() -> Array[Marker3D]:
	var available: Array[Marker3D] = []
	for slot in slots_status.keys():
		if slots_status[slot] == null:
			available.append(slot)
	return available

func _slot_owner(slot: Node) -> Node:
	var n: Node = slot.get_parent()
	while n:
		if n is Wagon or n == self:
			return n
		n = n.get_parent()
	return self

func place_turret_at_slot(target_slot: Node3D, turret_scene: PackedScene, lvl: int = 1) -> bool:
	if not slots_status.has(target_slot) or slots_status[target_slot] != null:
		return false

	var t = turret_scene.instantiate()
	var owner_node = _slot_owner(target_slot)
	t.set_level(lvl)

	if lvl > UpgradeManager.level(t.upgrade_key) \
			or lvl > owner_node.free_energy() \
			or not MetalManager.spend_metal(t.build_cost):
		t.free()
		return false

	target_slot.add_child(t)
	t.position = Vector3.ZERO
	t.rotation = Vector3.ZERO
	t.set_level(lvl)
	t.set_meta("scene_path", turret_scene.resource_path)
	slots_status[target_slot] = t
	_watch_turret(t, target_slot)
	owner_node.update_energy_bar()
	return true

func get_upgrade_status(slot: Node3D) -> Dictionary:
	var t = slots_status.get(slot)
	if not is_instance_valid(t) or not t.has_method("set_level"):
		return {"can": false, "reason": "", "cost": 0}

	var cur: int = t.turret_level
	var next: int = cur + 1
	if next > t.level_models.size():
		return {"can": false, "reason": "MAX", "cost": 0}
	if next > UpgradeManager.level(t.upgrade_key):
		return {"can": false, "reason": "Locked", "cost": 0}

	var cost: int = maxi(0, t.cost_per_level[next - 1])
	if _slot_owner(slot).free_energy() < 1:
		return {"can": false, "reason": "No energy", "cost": cost}
	if MetalManager.get_metal() < cost:
		return {"can": false, "reason": "No metal", "cost": cost}
	return {"can": true, "reason": "", "cost": cost}

func upgrade_turret_at_slot(slot: Node3D) -> bool:
	var st: Dictionary = get_upgrade_status(slot)
	if not st["can"] or not MetalManager.spend_metal(st["cost"]):
		return false
	var t = slots_status[slot]
	t.set_level(t.turret_level + 1)
	_slot_owner(slot).update_energy_bar()
	return true

func demolish_turret_at_slot(target_slot: Node3D) -> void:
	if not slots_status.has(target_slot) or slots_status[target_slot] == null:
		return
		
	var turret_instance = slots_status[target_slot]
	var refund_amount: int = 0
	if "build_cost" in turret_instance:
		refund_amount = int(turret_instance.build_cost * 0.7)
	
	if MetalManager.has_method("add_metal"):
		MetalManager.add_metal(refund_amount)
	elif MetalManager.has_method("gain_metal"):
		MetalManager.gain_metal(refund_amount)
	
	turret_instance.queue_free()
	slots_status[target_slot] = null

func apply_supercharge_to_turrets(damage_mult: float, speed_mult: float, duration: float) -> void:	
	if not is_instance_valid(turret_slots_container):
		return

	for slot in turret_slots_container.get_children():
		var turret_instance = slots_status.get(slot)
		
		if not is_instance_valid(turret_instance):
			turret_instance = _find_turret_in_slot(slot)
			if is_instance_valid(turret_instance):
				slots_status[slot] = turret_instance

		if is_instance_valid(turret_instance) and turret_instance.has_method("apply_supercharge"):
			turret_instance.apply_supercharge(damage_mult, speed_mult, duration)

func _find_turret_in_slot(slot: Node) -> Node:
	for child in slot.get_children():
		if child.has_method("apply_supercharge") or child is TurretBase:
			return child
		for sub_child in child.get_children():
			if sub_child.has_method("apply_supercharge") or sub_child is TurretBase:
				return sub_child
	return null

func take_damage(amount: int, penetration: float = 1.0) -> void:
	if health <= 0:
		return
	var pen: float = UpgradeManager.armor_penetration_after_upgrade(penetration)
	var final_damage: float = maxf(1.0, float(amount) * pen)
	health -= final_damage
	if health <= 0:
		die()

func die() -> void:
	stop_train_loop()
	if is_dead:
		return
	is_dead = true
	if is_instance_valid(checkpoint_indicator):
		checkpoint_indicator.hide_now()
	if defeat_menu:
		defeat_menu.show_defeat()

func trigger_emp() -> void:
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node3D:
			var distance = global_position.distance_to(enemy.global_position)
			if distance <= emp_radius:
				var push_dir = (enemy.global_position - global_position).normalized()
				push_dir.y = 0
				if enemy.has_method("apply_knockback"):
					enemy.apply_knockback(push_dir * emp_force)

func play_brake_vfx(vfx_scene: PackedScene, spawn_point: Node3D) -> void:
	if not vfx_scene or not is_instance_valid(spawn_point):
		return
	var vfx = vfx_scene.instantiate()
	spawn_point.add_child(vfx)
	vfx.position = Vector3.ZERO
	vfx.rotation = Vector3.ZERO

func has_any_turret() -> bool:
	if not is_instance_valid(turret_slots_container):
		return false

	for slot in turret_slots_container.get_children():
		var turret_instance = slots_status.get(slot)
		if not is_instance_valid(turret_instance):
			turret_instance = _find_turret_in_slot(slot)
			if is_instance_valid(turret_instance):
				slots_status[slot] = turret_instance
		
		if is_instance_valid(turret_instance):
			return true
			
	return false

func brake_at_gate() -> void:
	if is_dead:
		return
	speed_lever.v_slider.editable = false
	speed_lever.v_slider.value -= 0.05
	speed_lever.visible = false

	if current_speed_factor <= 0.01:
		_pending_loop_swap = true
		level_spawner.current_phase_index += 1
		level_spawner.set_phase(level_spawner.current_phase_index)
		approaching_gate = false
		
		if is_instance_valid(level_spawner):
			spawner_phase_index = level_spawner.current_phase_index
		
		if is_instance_valid(checkpoint_indicator):
			checkpoint_indicator.show_waiting()

		await get_tree().create_timer(gate_wait_time).timeout
		if not is_inside_tree() or is_dead:
			return
		
		_play_checkpoint_sfx()

		if is_instance_valid(checkpoint_indicator):
			checkpoint_indicator.show_done_then_reward("+3 Researchs Points")
		
		UpgradeManager.add_research_points(3)

		current_gate.switch_to_destroyed()
		get_tree().call_group("spawned_enemies", "die")

		current_gate_index += 1
		
		level_spawner.current_phase_index += 1
		level_spawner.set_phase(level_spawner.current_phase_index)
		spawner_phase_index = level_spawner.current_phase_index
		
		if current_gate_index < level_gates.size():
			current_gate = level_gates[current_gate_index]
			approaching_gate = true
			pre_game_controller._pregame_on()
			for turret in current_gate.get_children():
				turret.add_to_group("spawned_enemies")
			health = max_health
			for wagon in wagons:
				wagon.restore_wagon()

		else:
			speed_lever.v_slider.visible = true
			level_spawner.stop_spawning()
			var camera = get_viewport().get_camera_3d()
			camera.target = null
			speed_lever.v_slider.value = 0.5
			
		CheckpointManager.save_checkpoint(self)
		GameProgress.save_progress()
		speed_lever.v_slider.editable = true

func _play_checkpoint_sfx() -> void:
	if not is_instance_valid(checkpoint_sfx_player):
		return

	var valid: Array[AudioStream] = checkpoint_sfx.filter(func(s): return s != null)
	if valid.is_empty():
		return

	var pool: Array[AudioStream] = valid
	if valid.size() > 1 and _last_checkpoint_sfx in valid:
		pool = valid.filter(func(s): return s != _last_checkpoint_sfx)

	var chosen: AudioStream = pool.pick_random()
	_last_checkpoint_sfx = chosen

	checkpoint_sfx_player.bus = "SFX"
	checkpoint_sfx_player.stream = chosen
	checkpoint_sfx_player.pitch_scale = randf_range(0.96, 1.04)
	checkpoint_sfx_player.play()

func energy_capacity() -> int:
	return UpgradeManager.transmission_power()

func used_energy() -> int:
	var total := 0
	if is_instance_valid(turret_slots_container):
		for slot in turret_slots_container.get_children():
			var t = _find_turret_in_slot(slot)
			if is_instance_valid(t) and not t.is_queued_for_deletion() and "turret_level" in t:
				total += t.turret_level
	return total

func free_energy() -> int:
	return energy_capacity() - used_energy()

func update_energy_bar() -> void:
	if is_instance_valid(energy_bar):
		energy_bar.health = float(free_energy())

func _watch_turret(t: Node, slot: Node3D) -> void:
	t.turret_removed.connect(func():
		if slots_status.get(slot) == t:
			slots_status[slot] = null
		var o = _slot_owner(slot)
		if is_instance_valid(o):
			o.call_deferred("update_energy_bar")
	)
