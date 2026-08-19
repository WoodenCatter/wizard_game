class_name EnemyArchetype
extends Resource

@export var display_name := "灰盒史莱姆"
@export var base_health := 15.0
@export var health_per_room := 3.0
@export var base_contact_damage := 1.0
@export var damage_per_room := 0.2
@export var move_speed := 82.0
@export var attack_distance := 31.0
@export var elite_stat_multiplier := 3.0
@export var elite_visual_scale := 1.28


func health_for_room(room_number: int, elite: bool) -> float:
	var value := base_health + health_per_room * float(maxi(0, room_number - 1))
	return value * elite_stat_multiplier if elite else value


func damage_for_room(room_number: int, elite: bool) -> float:
	var value := base_contact_damage + damage_per_room * float(maxi(0, room_number - 1))
	return value * elite_stat_multiplier if elite else value
