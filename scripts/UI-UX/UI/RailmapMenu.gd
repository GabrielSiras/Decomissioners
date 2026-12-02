class_name RailMapMenu
extends Control

@export var click_delay: float = 0.55
@export var random_pitch: bool = true

@onready var metal_click: AudioStreamPlayer = $MetalClick
@onready var start_timer: Timer = $StartTimer

@export_subgroup("Biome Buttons")
@export var factory_button: Button
@export var junkyard_button: Button
@export var wastes_button: Button
@export_subgroup("Level Panels")
@export var factory_panel: PanelContainer
@export var junkyard_panel: PanelContainer
@export var wastes_panel: PanelContainer

@export var menu_music: AudioStream
var is_changing: bool = false

func _ready() -> void:
	if menu_music != null:
		MusicManager.play_track(menu_music)
	
	_apply_locks()
	#factory_button.toggled.connect(_on_biome_button_toggled.bind(factory_panel))
	#junkyard_button.toggled.connect(_on_biome_button_toggled.bind(junkyard_panel))
	#wastes_button.toggled.connect(_on_biome_button_toggled.bind(wastes_panel))
	
	factory_button.pressed.connect(_on_factory_button_pressed)
	junkyard_button.pressed.connect(_on_junkyard_button_pressed)
	wastes_button.pressed.connect(_on_wastes_button_pressed)
	
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _apply_locks() -> void:
	var map := {
		"level01": wastes_button,
		"level02": junkyard_button,
		"level03": factory_button,
	}
	for id in map:
		var b: BaseButton = map[id]
		if b and not GameProgress.is_unlocked(id):
			b.disabled = true
			b.get_child(0).visible = true

func _go_to(scene_path: String) -> void:
	if is_changing:
		return
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_warning("RailMapMenu: cena não encontrada: " + scene_path)
		return

	is_changing = true
	_set_buttons_disabled(true)

	if random_pitch:
		metal_click.pitch_scale = randf_range(0.9, 1.1)
	metal_click.play()

	start_timer.one_shot = true
	start_timer.start(click_delay)
	await start_timer.timeout

	get_tree().paused = false
	CheckpointManager.clear()
	get_tree().change_scene_to_file(scene_path)

func _set_buttons_disabled(value: bool) -> void:
	for b in find_children("*", "BaseButton", true, false):
		b.disabled = value
		
#func _on_biome_button_toggled(toggled_state: bool, biome_panel: PanelContainer) -> void:
	#if toggled_state == false:
		#biome_panel.visible = false
	#else:
		#biome_panel.visible = true
	
func _on_return_button_pressed() -> void:
	_go_to("res://scenes/UI-UX/UI/MENUs/MainMenu.tscn")

func _on_research_button_pressed() -> void:
	_go_to("res://scenes/UI-UX/UI/MENUs/ResearchMenu.tscn")

func _on_wastes_button_pressed() -> void:
	_go_to(GameProgress.LEVELS["level01"])

func _on_junkyard_button_pressed() -> void:
	_go_to(GameProgress.LEVELS["level02"])

func _on_factory_button_pressed() -> void:
	_go_to(GameProgress.LEVELS["level03"])
