extends Node

const SAVE_PATH := "user://progress.cfg"

const LEVELS := {
	"level01": "res://scenes/Levels/Level01.tscn",
	"level02": "res://scenes/Levels/Level02.tscn",
	"level03": "res://scenes/Levels/Level03.tscn",
}

const ORDER := ["level01", "level02", "level03"]
const ALWAYS_UNLOCKED := ["level01"]
const LEVEL_SELECT_PATH := "res://scenes/UI-UX/UI/MENUs/RailmapMenu.tscn"

var completed: Array = []
var last_result: Dictionary = {}
var current_level_id: String = ""

func _ready() -> void:
	current_level_id = ""
	load_progress()

func is_unlocked(id: String) -> bool:
	if id in ALWAYS_UNLOCKED:
		return true
	var idx := ORDER.find(id)
	if idx <= 0:
		return false
	return completed.has(ORDER[idx - 1])

func complete_level(id: String) -> void:
	if id.is_empty() or completed.has(id):
		return
	completed.append(id)
	save_progress()

func get_next_level_path(id: String) -> String:
	var idx := ORDER.find(id)
	if idx == -1 or idx + 1 >= ORDER.size():
		return ""
	return LEVELS[ORDER[idx + 1]]

func go_to_next_level() -> void:
	get_tree().paused = false
	var path := get_next_level_path(current_level_id)
	if path.is_empty():
		path = LEVEL_SELECT_PATH
	get_tree().change_scene_to_file(path)

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("research_points", "value", UpgradeManager.research_points)
	for key in UpgradeManager.upgrades:
		cfg.set_value(key, "Level", UpgradeManager.upgrades[key]["Level"])
	
	cfg.save(SAVE_PATH)

func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		completed = cfg.get_value("progress", "completed", [])
		UpgradeManager.research_points = cfg.get_value("research_points", "value", [])
		for key in UpgradeManager.upgrades:
			var upgrade = UpgradeManager.upgrades[key]
			upgrade["Level"] = cfg.get_value(key, "Level", [])

func reset_progress() -> void:
	print("PROGRESSO APAGADO")
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var i = 0
	for key in UpgradeManager.upgrades:
		var upgrade: Dictionary = UpgradeManager.upgrades[key]
		if i >= 4:
			UpgradeManager.upgrades[key]["Level"] = 1
		else:
			UpgradeManager.upgrades[key]["Level"] = 0
		i += 1
	UpgradeManager.research_points = 0
	completed.clear()
	save_progress()
