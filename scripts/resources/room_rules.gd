class_name RoomRules
extends Resource

@export_range(0.0, 1.0, 0.01) var chest_chance := 0.30
@export_range(0.0, 1.0, 0.01) var elite_chance := 0.10
@export var base_enemy_count := 3
@export var rooms_per_extra_enemy := 3
@export var maximum_normal_enemies := 8
@export var enemy_rows := 2
@export var enemy_spacing_x := 120.0


func normal_enemy_count(room_number: int) -> int:
	var extra := int(floor(float(maxi(0, room_number - 1)) / float(maxi(1, rooms_per_extra_enemy))))
	return mini(base_enemy_count + extra, maximum_normal_enemies)
