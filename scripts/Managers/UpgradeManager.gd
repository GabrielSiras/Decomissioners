extends Node

var research_points: int = 0

var upgrades: Dictionary = {
	
	# Train Upgrades:
	"Armor": {"Level": 0, "Max": 3},
	"Magnetism": {"Level": 0, "Max": 3},
	"Transmission": {"Level": 0, "Max": 4},
	"Wagons": {"Level": 0, "Max": 4},
	
	#Skill Upgrades:
	"Bombardment": {"Level": 1, "Max": 3},
	"Repair": {"Level": 1, "Max": 3},
	"Pitch": {"Level": 1, "Max": 3},
	"Supercharge": {"Level": 1, "Max": 3},
	
	#Turret Upgrades:
	"Machinegun": {"Level": 1, "Max": 3},
	"Artillery": {"Level": 1, "Max": 3},
	"Blast": {"Level": 1, "Max": 3},
	"Incendiary": {"Level": 1, "Max": 3},
}

func preview(key: String) -> String:
	if not PREVIEW.has(key):
		return ""
	var lvl: int = upgrades[key]["Level"]
	var lines: Array[String] = []
	for e in PREVIEW[key]:
		var arr: Array = e["arr"]
		var cur: float
		var nxt: float
		if upgrades.keys().find(key) < 4:
			cur = arr[clampi(lvl, 0, arr.size() - 1)] * e["mult"]
			nxt = arr[clampi(lvl + 1, 0, arr.size() - 1)] * e["mult"]
		else:
			cur = arr[clampi(lvl-1, 0, arr.size() - 1)] * e["mult"]
			nxt = arr[clampi(lvl, 0, arr.size() - 1)] * e["mult"]
		lines.append("%s: %s%s → %s%s" % [e["label"], str(snappedf(cur, 0.1)), e["suffix"], str(snappedf(nxt, 0.1)), e["suffix"]])
	return "\n".join(lines)

const PREVIEW := {
	"Armor":        [{"label": "Penetration reduction", "arr": ARMOR_PEN_REDUCTION, "mult": 100.0, "suffix": "%"}],
	"Magnetism":    [{"label": "Bonus metal", "arr": MAGNETISM_BONUS, "mult": 100.0, "suffix": "%"}],
	"Transmission": [{"label": "Energy per wagon", "arr": TRANSMISSION_POWER, "mult": 1.0, "suffix": ""}],
	"Bombardment":  [{"label": "Damage", "arr": BOMB_DAMAGE_MULT, "mult": 100.0, "suffix": "%"},
					 {"label": "Radius", "arr": BOMB_RADIUS_MULT, "mult": 100.0, "suffix": "%"}],
	"Pitch":        [{"label": "Slow", "arr": PITCH_SLOW, "mult": 100.0, "suffix": "%"}],
	"Supercharge":  [{"label": "Duration", "arr": SUPER_DURATION, "mult": 1.0, "suffix": "s"},
					 {"label": "Attack speed", "arr": SUPER_ATK_SPEED, "mult": 100.0, "suffix": "%"}],
	"Repair":       [{"label": "Heal", "arr": REPAIR_HEAL, "mult": 1.0, "suffix": ""},
					 {"label": "Cost", "arr": REPAIR_COST, "mult": 1.0, "suffix": " metal"},
					 {"label": "Cooldown", "arr": REPAIR_COOLDOWN, "mult": 1.0, "suffix": "s"}],
}

# do train
const ARMOR_PEN_REDUCTION := [0.0, 0.15, 0.30, 0.45]
const MAGNETISM_BONUS     := [0.0, 0.10, 0.20, 0.30]
const TRANSMISSION_POWER  := [5, 6, 7, 8, 9]
const WAGON_LIMIT         := [1, 2, 3, 4, 5]

# skills
const BOMB_DAMAGE_MULT := [1.0, 1.25, 1.5]
const BOMB_RADIUS_MULT := [1.0, 1.15, 1.3]

const PITCH_SLOW       := [0.2, 0.35, 0.5]

const SUPER_DURATION   := [5.0, 7.0, 9.0]
const SUPER_ATK_SPEED  := [1.2, 1.35, 1.5]
const SUPER_DAMAGE_MULT := [1.1, 1.2, 1.3]

const REPAIR_HEAL     := [400, 550, 700]
const REPAIR_COST     := [40, 35, 30]
const REPAIR_COOLDOWN := [22.0, 20.0 , 18.0]

func level(key: String) -> int:
	return upgrades[key]["Level"]

func pick(arr: Array, key: String) -> float:
	if upgrades.keys().find(key) > 4:
		return arr[clampi(upgrades[key]["Level"]-1, 0, arr.size() - 1)]
	else:
		return arr[clampi(upgrades[key]["Level"], 0, arr.size() - 1)]

func add_research_points(n: int) -> void:
	research_points += n

func armor_penetration_after_upgrade(pen: float) -> float:
	return maxf(0.0, pen - pick(ARMOR_PEN_REDUCTION, "Armor"))

func magnetism_mult() -> float:
	return 1.0 + pick(MAGNETISM_BONUS, "Magnetism")

func transmission_power() -> int:
	return int(pick(TRANSMISSION_POWER, "Transmission"))

func wagon_limit() -> int:
	return int(pick(WAGON_LIMIT, "Wagons"))
