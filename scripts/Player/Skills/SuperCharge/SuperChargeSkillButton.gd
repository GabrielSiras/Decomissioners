class_name SuperChargeSkillButton
extends SkillBase

@export var supercharge_skill_scene: PackedScene

var supercharge_skill: SuperchargeSkill
var original_button_text: String = ""

func _ready() -> void:
	super._ready()
	
	_unlock_skill()
	
	cooldown_timer.one_shot = true
	original_button_text = text
	if supercharge_skill_scene:
		supercharge_skill = supercharge_skill_scene.instantiate() as SuperchargeSkill
		add_child(supercharge_skill)
		
		cooldown_time = supercharge_skill.cooldown
		cooldown_timer.wait_time = cooldown_time
		
		if supercharge_skill.has_signal("skill_executed"):
			supercharge_skill.skill_executed.connect(_on_skill_executed)
		if supercharge_skill.has_signal("cancelled"):
			supercharge_skill.cancelled.connect(reset_toggle)

func _process(_delta: float) -> void:
	if not cooldown_timer.is_stopped():
		text = "%.1fs" % cooldown_timer.time_left

func _use_skill() -> bool:
	if not is_instance_valid(supercharge_skill):
		print("⚠️ Referência para SuperchargeSkill não encontrada!")
		reset_toggle()
		return false
	
	supercharge_skill.activate_skill_targeting()
	return false

func _on_skill_executed() -> void:
	reset_toggle()
	_start_cooldown()

func _on_cooldown_finished() -> void:
	is_on_cooldown = false
	disabled = false
	reset_toggle()
	text = original_button_text
	
func _unlock_skill() -> void:
	if GameProgress.is_unlocked("level02"):
		visible = true
