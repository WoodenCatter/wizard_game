extends Node

## 永久数据的唯一入口。房间编号和当前生命等单局状态不会写入存档。
signal data_changed
signal save_reset
signal settings_changed

const SAVE_VERSION := 4
const SAVE_PATH := "user://save_v1.json"
const SKILL_IDS := [
	&"skill_1",
	&"skill_3",
	&"skill_bloodlust",
	&"skill_companion",
	&"skill_teleport",
	&"skill_harden",
]
const UPGRADE_IDS := [
	&"max_health",
	&"damage_bonus",
	&"move_speed",
	&"crit_chance",
	&"crit_damage",
	&"skill_1",
	&"skill_3",
	&"skill_bloodlust",
	&"skill_companion",
	&"skill_teleport",
	&"skill_harden",
]

var _data: Dictionary = {}
var _test_mode := false


func _ready() -> void:
	_test_mode = OS.get_cmdline_user_args().has("--stage2-test")
	_data = _default_data()
	if not _test_mode:
		_load_save()


func _default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"currencies": {
			"silver": 0,
			"gold": 0,
			"diamond": 0,
		},
		"upgrades": {
			"max_health": 0,
			"damage_bonus": 0,
			"move_speed": 0,
			"crit_chance": 0,
			"crit_damage": 0,
		},
		"skills": {
			"skill_1": {"unlocked": true, "level": 0},
			"skill_3": {"unlocked": true, "level": 0},
			"skill_bloodlust": {"unlocked": false, "level": 0},
			"skill_companion": {"unlocked": false, "level": 0},
			"skill_teleport": {"unlocked": false, "level": 0},
			"skill_harden": {"unlocked": false, "level": 0},
		},
		"loadout": {
			"left": "skill_1",
			"right": "skill_3",
		},
		"progress": {
			"onboarding_completed": false,
			"highest_room": 0,
			"difficulty": "normal",
		},
		"settings": {
			"handedness": "left",
			"input_mode": "two_hands",
			"joystick_scale": 1.0,
			"joystick_deadzone": 0.12,
			"reduce_flashing": false,
			"music_volume": 0.80,
			"sfx_volume": 0.90,
		},
	}


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_save_now()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	_merge_known_values(parsed)
	_repair_loadout()


func _merge_known_values(loaded: Dictionary) -> void:
	var loaded_currencies: Variant = loaded.get("currencies", {})
	if loaded_currencies is Dictionary:
		for currency_id in ["silver", "gold", "diamond"]:
			_data.currencies[currency_id] = maxi(0, int(loaded_currencies.get(currency_id, 0)))

	var loaded_upgrades: Variant = loaded.get("upgrades", {})
	if loaded_upgrades is Dictionary:
		for upgrade_id in _data.upgrades.keys():
			var fallback_value := 0
			# 旧版的普通攻击等级自动迁移为同等级的全局伤害增幅，避免玩家进度丢失。
			if upgrade_id == "damage_bonus":
				fallback_value = int(loaded_upgrades.get("attack_damage", 0))
			_data.upgrades[upgrade_id] = maxi(0, int(loaded_upgrades.get(upgrade_id, fallback_value)))

	var loaded_skills: Variant = loaded.get("skills", {})
	if loaded_skills is Dictionary:
		for skill_id in SKILL_IDS:
			var loaded_skill: Variant = loaded_skills.get(String(skill_id), {})
			if loaded_skill is Dictionary:
				_data.skills[String(skill_id)].level = clampi(int(loaded_skill.get("level", 0)), 0, 10)
				if skill_id not in [&"skill_1", &"skill_3"]:
					_data.skills[String(skill_id)].unlocked = bool(loaded_skill.get("unlocked", false))

	var loaded_loadout: Variant = loaded.get("loadout", {})
	if loaded_loadout is Dictionary:
		_data.loadout.left = String(loaded_loadout.get("left", "skill_1"))
		_data.loadout.right = String(loaded_loadout.get("right", "skill_3"))

	var loaded_progress: Variant = loaded.get("progress", {})
	if loaded_progress is Dictionary and not loaded_progress.is_empty():
		_data.progress.onboarding_completed = bool(loaded_progress.get("onboarding_completed", false))
		_data.progress.highest_room = maxi(0, int(loaded_progress.get("highest_room", 0)))
		_data.progress.difficulty = _validated_choice(String(loaded_progress.get("difficulty", "normal")), ["easy", "normal"], "normal")
	else:
		# 第4版以前已经存在的存档不是“第一次打开游戏”，不强制打断玩家；
		# 玩家重置存档后仍会进入完整引导。
		_data.progress.onboarding_completed = true

	var loaded_settings: Variant = loaded.get("settings", {})
	if loaded_settings is Dictionary:
		_data.settings.handedness = _validated_choice(String(loaded_settings.get("handedness", "left")), ["left", "right"], "left")
		_data.settings.input_mode = _validated_choice(String(loaded_settings.get("input_mode", "two_hands")), ["two_hands", "headset"], "two_hands")
		_data.settings.joystick_scale = clampf(float(loaded_settings.get("joystick_scale", 1.0)), 0.8, 1.4)
		_data.settings.joystick_deadzone = clampf(float(loaded_settings.get("joystick_deadzone", 0.12)), 0.05, 0.30)
		_data.settings.reduce_flashing = bool(loaded_settings.get("reduce_flashing", false))
		_data.settings.music_volume = clampf(float(loaded_settings.get("music_volume", 0.80)), 0.0, 1.0)
		_data.settings.sfx_volume = clampf(float(loaded_settings.get("sfx_volume", 0.90)), 0.0, 1.0)


func _validated_choice(value: String, choices: Array, fallback: String) -> String:
	return value if value in choices else fallback


func _repair_loadout() -> void:
	for slot in ["left", "right"]:
		var skill_id := String(_data.loadout[slot])
		if not is_skill_unlocked(skill_id):
			_data.loadout[slot] = "skill_1" if slot == "left" else "skill_3"
	if _data.loadout.left == _data.loadout.right:
		_data.loadout.right = "skill_3" if _data.loadout.left != "skill_3" else "skill_1"


func _save_now() -> void:
	if _test_mode:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("无法写入存档：%s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(_data, "\t"))


func get_currency(currency_id: StringName) -> int:
	return int(_data.currencies.get(String(currency_id), 0))


func add_currency(currency_id: StringName, amount: int) -> void:
	add_currencies({String(currency_id): amount})


func add_currencies(amounts: Dictionary) -> void:
	var changed := false
	for currency_id in ["silver", "gold", "diamond"]:
		var amount := int(amounts.get(currency_id, 0))
		if amount <= 0:
			continue
		_data.currencies[currency_id] = get_currency(StringName(currency_id)) + amount
		changed = true
	if changed:
		_commit_change()


func can_afford(currency_id: StringName, amount: int) -> bool:
	return get_currency(currency_id) >= amount


func spend_currency(currency_id: StringName, amount: int) -> bool:
	if amount < 0 or not can_afford(currency_id, amount):
		return false
	_data.currencies[String(currency_id)] = get_currency(currency_id) - amount
	_commit_change()
	return true


func get_upgrade_level(upgrade_id: StringName) -> int:
	var key := String(upgrade_id)
	if key.begins_with("skill_"):
		return int(_data.skills.get(key, {}).get("level", 0))
	return int(_data.upgrades.get(key, 0))


func get_upgrade_currency(upgrade_id: StringName) -> StringName:
	return &"silver" if upgrade_id in [&"max_health", &"damage_bonus"] else &"gold"


func get_upgrade_cost(upgrade_id: StringName) -> int:
	var level := get_upgrade_level(upgrade_id)
	return 5 * (level + 1) if get_upgrade_currency(upgrade_id) == &"silver" else 2 * (level + 1)


func is_upgrade_capped(upgrade_id: StringName) -> bool:
	if upgrade_id in SKILL_IDS:
		return get_upgrade_level(upgrade_id) >= 10
	match upgrade_id:
		&"damage_bonus":
			return get_upgrade_level(upgrade_id) >= 80
		&"move_speed":
			return get_upgrade_level(upgrade_id) >= 100
		&"crit_chance":
			return get_upgrade_level(upgrade_id) >= 80
	return false


func purchase_upgrade(upgrade_id: StringName) -> Dictionary:
	if upgrade_id not in UPGRADE_IDS:
		return {"success": false, "message": "未知升级项目。"}
	if String(upgrade_id).begins_with("skill_") and not is_skill_unlocked(upgrade_id):
		return {"success": false, "message": "请先解锁这个技能。"}
	if is_upgrade_capped(upgrade_id):
		return {"success": false, "message": "该属性已经达到上限。"}
	var currency_id := get_upgrade_currency(upgrade_id)
	var cost := get_upgrade_cost(upgrade_id)
	if not can_afford(currency_id, cost):
		return {"success": false, "message": "%s不足。" % currency_display_name(currency_id)}
	_data.currencies[String(currency_id)] = get_currency(currency_id) - cost
	var key := String(upgrade_id)
	if key.begins_with("skill_"):
		_data.skills[key].level = get_upgrade_level(upgrade_id) + 1
	else:
		_data.upgrades[key] = get_upgrade_level(upgrade_id) + 1
	_commit_change()
	return {"success": true, "message": "升级成功！"}


func unlock_skill(skill_id: StringName) -> Dictionary:
	if skill_id not in SKILL_IDS:
		return {"success": false, "message": "未知技能。"}
	if is_skill_unlocked(skill_id):
		return {"success": false, "message": "%s已经解锁。" % skill_display_name(skill_id)}
	if not can_afford(&"diamond", 100):
		return {"success": false, "message": "钻石不足，解锁需要100钻石。"}
	_data.currencies.diamond = get_currency(&"diamond") - 100
	_data.skills[String(skill_id)].unlocked = true
	_commit_change()
	return {"success": true, "message": "已解锁技能：%s！" % skill_display_name(skill_id)}


func is_skill_unlocked(skill_id: StringName) -> bool:
	return bool(_data.skills.get(String(skill_id), {}).get("unlocked", false))


func get_equipped_skill(slot: StringName) -> StringName:
	return StringName(_data.loadout.get(String(slot), "skill_1"))


func cycle_equipped_skill(slot: StringName) -> StringName:
	var slot_key := String(slot)
	var other_slot := "right" if slot_key == "left" else "left"
	var current := get_equipped_skill(slot)
	var unlocked: Array[StringName] = []
	for skill_id in SKILL_IDS:
		if is_skill_unlocked(skill_id):
			unlocked.append(skill_id)
	if unlocked.size() < 2:
		return current
	var current_index := unlocked.find(current)
	for offset in range(1, unlocked.size() + 1):
		var candidate := unlocked[(current_index + offset) % unlocked.size()]
		if candidate != get_equipped_skill(other_slot):
			_data.loadout[slot_key] = String(candidate)
			_commit_change()
			return candidate
	return current


func reset_save_data() -> void:
	_data = _default_data()
	_save_now()
	data_changed.emit()
	settings_changed.emit()
	save_reset.emit()


func needs_onboarding() -> bool:
	return not bool(_data.get("progress", {}).get("onboarding_completed", false))


func is_test_mode() -> bool:
	return _test_mode


func get_highest_room() -> int:
	return maxi(0, int(_data.get("progress", {}).get("highest_room", 0)))


func get_difficulty() -> StringName:
	return StringName(_data.get("progress", {}).get("difficulty", "normal"))


func record_room_reached(room_number: int) -> void:
	var safe_room := maxi(0, room_number)
	if safe_room <= get_highest_room():
		return
	_data.progress.highest_room = safe_room
	_commit_change()


func complete_onboarding(handedness: String, input_mode: String, difficulty: String) -> void:
	_data.settings.handedness = _validated_choice(handedness, ["left", "right"], "left")
	_data.settings.input_mode = _validated_choice(input_mode, ["two_hands", "headset"], "two_hands")
	_data.progress.difficulty = _validated_choice(difficulty, ["easy", "normal"], "normal")
	_data.progress.onboarding_completed = true
	if _data.progress.difficulty == "easy":
		_apply_easy_starting_progress()
	_repair_loadout()
	_save_now()
	data_changed.emit()
	settings_changed.emit()


func _apply_easy_starting_progress() -> void:
	# 简单难度只在首次引导完成时发放这套起步成长，之后切换设置不会重复领取。
	for upgrade_id in _data.upgrades.keys():
		_data.upgrades[upgrade_id] = maxi(int(_data.upgrades[upgrade_id]), 5)
	for skill_id in SKILL_IDS:
		_data.skills[String(skill_id)].unlocked = true
		_data.skills[String(skill_id)].level = maxi(int(_data.skills[String(skill_id)].level), 3)


func get_setting(setting_id: StringName, fallback: Variant = null) -> Variant:
	return _data.get("settings", {}).get(String(setting_id), fallback)


func set_setting(setting_id: StringName, value: Variant) -> void:
	var key := String(setting_id)
	if not _data.settings.has(key):
		return
	var validated: Variant = value
	match key:
		"handedness": validated = _validated_choice(String(value), ["left", "right"], "left")
		"input_mode": validated = _validated_choice(String(value), ["two_hands", "headset"], "two_hands")
		"joystick_scale": validated = clampf(float(value), 0.8, 1.4)
		"joystick_deadzone": validated = clampf(float(value), 0.05, 0.30)
		"reduce_flashing": validated = bool(value)
		"music_volume", "sfx_volume": validated = clampf(float(value), 0.0, 1.0)
	if _data.settings[key] == validated:
		return
	_data.settings[key] = validated
	_save_now()
	settings_changed.emit()


func _commit_change() -> void:
	_save_now()
	data_changed.emit()


func get_max_health() -> float:
	return 10.0 + 2.0 * get_upgrade_level(&"max_health")


func get_damage_multiplier() -> float:
	return minf(5.0, 1.0 + 0.05 * get_upgrade_level(&"damage_bonus"))


func apply_damage_bonus(base_damage: float) -> float:
	return base_damage * get_damage_multiplier()


func get_attack_damage() -> float:
	# 兼容旧测试与外部调用；新武器请使用自身基础伤害再调用 apply_damage_bonus。
	return apply_damage_bonus(5.0)


func get_move_speed() -> float:
	return 240.0 * minf(2.0, 1.0 + 0.01 * get_upgrade_level(&"move_speed"))


func get_crit_chance() -> float:
	return minf(1.0, 0.2 + 0.01 * get_upgrade_level(&"crit_chance"))


func get_crit_damage() -> float:
	return 2.0 + 0.1 * get_upgrade_level(&"crit_damage")


func get_skill_one_damage() -> float:
	return 15.0 + 3.0 * get_upgrade_level(&"skill_1")


func get_skill_three_duration() -> float:
	return 6.0 + float(get_upgrade_level(&"skill_3"))


func get_bloodlust_heal_fraction() -> float:
	return minf(0.08, 0.02 + 0.006 * get_upgrade_level(&"skill_bloodlust"))


func get_companion_max_health() -> float:
	return 10.0 + 1.5 * get_upgrade_level(&"skill_companion")


func get_companion_damage() -> float:
	return 8.0 + 1.2 * get_upgrade_level(&"skill_companion")


func get_teleport_cooldown() -> float:
	return maxf(8.0, 15.0 - 0.7 * get_upgrade_level(&"skill_teleport"))


func get_harden_shield_health() -> float:
	return 10.0 + float(get_upgrade_level(&"skill_harden"))


func skill_display_name(skill_id: StringName) -> String:
	match skill_id:
		&"skill_1": return "闪电"
		&"skill_3": return "狂暴"
		&"skill_bloodlust": return "嗜血"
		&"skill_companion": return "仆从"
		&"skill_teleport": return "瞬移"
		&"skill_harden": return "硬化"
	return "未知技能"


func currency_display_name(currency_id: StringName) -> String:
	match currency_id:
		&"silver": return "银币"
		&"gold": return "金币"
		&"diamond": return "钻石"
	return "货币"
