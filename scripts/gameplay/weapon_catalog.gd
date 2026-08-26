extends Node

## 法杖的唯一数据入口。地面掉落只保存 weapon_id 与 rarity，具体数值均由这里生成。

const RARITIES: Array[StringName] = [&"C", &"B", &"A", &"S"]
const WEAPON_IDS: Array[StringName] = [
	&"glintstone",
	&"frost",
	&"ember",
	&"scatter",
	&"prism",
	&"meteor",
	&"familiar",
]

const RARITY_COLORS := {
	"C": Color("#54a8ff"),
	"B": Color("#54d889"),
	"A": Color("#b77cff"),
	"S": Color("#ffc94f"),
}

const SOURCE_RARITY_WEIGHTS := {
	"normal": [70.0, 22.0, 7.0, 1.0],
	"chest": [55.0, 28.0, 13.0, 4.0],
	"elite": [40.0, 35.0, 18.0, 7.0],
}

const DEFINITIONS := {
	"glintstone": {
		"name": "辉石法杖",
		"texture": "res://assets/weapons/glintstone_staff.png",
		"style": "beam",
		"description": "稳定地向最近目标发射辉石激光。",
		"stats": {
			"damage": [5.0, 7.0, 9.5, 13.0],
			"interval": [0.90, 0.82, 0.72, 0.60],
		},
	},
	"frost": {
		"name": "寒冰法杖",
		"texture": "res://assets/weapons/frost_staff.png",
		"style": "frost",
		"description": "冰锥会降低敌人的移动和攻击速度。",
		"stats": {
			"damage": [4.0, 5.5, 7.5, 10.0],
			"interval": [1.05, 0.98, 0.90, 0.80],
			"slow_multiplier": [0.78, 0.68, 0.58, 0.48],
			"slow_duration": [2.0, 2.6, 3.2, 4.0],
		},
	},
	"ember": {
		"name": "烬火法杖",
		"texture": "res://assets/weapons/ember_staff.png",
		"style": "fire_burst",
		"description": "火球命中后点燃目标附近的一圈敌人。",
		"stats": {
			"damage": [4.5, 6.0, 8.0, 11.0],
			"interval": [1.15, 1.05, 0.95, 0.82],
			"splash_radius": [105.0, 125.0, 150.0, 180.0],
			"burn_damage": [3.0, 5.0, 8.0, 12.0],
			"burn_duration": [2.0, 2.5, 3.0, 3.5],
		},
	},
	"scatter": {
		"name": "星砂霰杖",
		"texture": "res://assets/weapons/scatter_staff.png",
		"style": "scatter",
		"description": "一次发射多枚星砂弹；每颗弹丸命中一个敌人或墙壁后消失。",
		"stats": {
			"damage": [2.2, 2.8, 3.6, 4.8],
			"interval": [1.15, 1.05, 0.92, 0.78],
			"pellet_count": [3, 4, 5, 6],
			"spread_degrees": [24.0, 28.0, 32.0, 36.0],
			"range": [410.0, 440.0, 475.0, 520.0],
			"projectile_speed": [470.0, 505.0, 545.0, 590.0],
		},
	},
	"prism": {
		"name": "棱镜法杖",
		"texture": "res://assets/weapons/prism_staff.png",
		"style": "piercing",
		"description": "激光穿透敌人，并随稀有度提高墙壁反弹次数。",
		"stats": {
			"damage": [4.5, 6.0, 8.0, 11.0],
			"interval": [1.30, 1.20, 1.05, 0.90],
			"bounces": [0, 1, 2, 3],
			"beam_width": [7.2, 8.4, 9.6, 11.4],
		},
	},
	"meteor": {
		"name": "陨星法杖",
		"texture": "res://assets/weapons/meteor_staff.png",
		"style": "meteor",
		"description": "短暂预警后召唤高伤害范围陨星。",
		"stats": {
			"damage": [18.0, 24.0, 33.0, 46.0],
			"interval": [2.60, 2.35, 2.05, 1.75],
			"impact_delay": [0.90, 0.80, 0.68, 0.55],
			"impact_radius": [82.0, 96.0, 112.0, 132.0],
		},
	},
	"familiar": {
		"name": "星灵法杖",
		"texture": "res://assets/weapons/familiar_staff.png",
		"style": "summon",
		"description": "星灵自动攻击，并能代替魔法师承受一次伤害；每20秒补满。",
		"stats": {
			"damage": [2.8, 3.8, 5.2, 7.0],
			"interval": [1.05, 0.92, 0.78, 0.64],
			"familiar_count": [1, 2, 3, 4],
			"orbit_radius": [54.0, 58.0, 64.0, 70.0],
		},
	},
}


func initial_weapon() -> Dictionary:
	return make_weapon(&"glintstone", &"C")


func make_weapon(weapon_id: StringName, rarity: StringName) -> Dictionary:
	var id_key := String(weapon_id)
	if not DEFINITIONS.has(id_key):
		id_key = "glintstone"
	var safe_rarity := rarity if rarity in RARITIES else &"C"
	var rank := RARITIES.find(safe_rarity)
	var definition: Dictionary = DEFINITIONS[id_key]
	var result := {
		"id": StringName(id_key),
		"rarity": safe_rarity,
		"name": String(definition.get("name", "未知法杖")),
		"style": StringName(definition.get("style", "beam")),
		"description": String(definition.get("description", "")),
		"texture_path": String(definition.get("texture", "res://assets/weapons/glintstone_staff.png")),
	}
	var stats: Dictionary = definition.get("stats", {})
	for stat_id in stats.keys():
		var values: Array = stats[stat_id]
		result[stat_id] = values[mini(rank, values.size() - 1)]
	return result


func roll_weapon(source: StringName) -> Dictionary:
	var weapon_id: StringName = WEAPON_IDS[randi_range(0, WEAPON_IDS.size() - 1)]
	return make_weapon(weapon_id, _roll_rarity(source))


func display_label(weapon: Dictionary) -> String:
	return "%s %s" % [String(weapon.get("name", "未知法杖")), String(weapon.get("rarity", "C"))]


func rarity_color(rarity: StringName) -> Color:
	return RARITY_COLORS.get(String(rarity), RARITY_COLORS.C)


func is_valid_weapon(weapon: Dictionary) -> bool:
	return DEFINITIONS.has(String(weapon.get("id", ""))) and StringName(weapon.get("rarity", &"")) in RARITIES


func _roll_rarity(source: StringName) -> StringName:
	var weights: Array = SOURCE_RARITY_WEIGHTS.get(String(source), SOURCE_RARITY_WEIGHTS.normal)
	var total := 0.0
	for value in weights:
		total += float(value)
	var roll := randf() * total
	for index in range(weights.size()):
		roll -= float(weights[index])
		if roll <= 0.0:
			return RARITIES[index]
	return RARITIES[0]
