class_name ActiveSkillData
extends Resource

@export_group("Identity")
@export var skill_name: String = "Special Move"
@export_multiline var description: String = "Description of the skill."
@export var icon: Texture2D

@export_group("Stats & Timing")
@export var cooldown: float = 8.0
@export var base_damage_multiplier: float = 2.5
@export var stun_multiplier: float = 1.0
@export var bonus_stun_power: float = 0.0
@export var play_cut_in: bool = true
## If true, triggers Bullet-Time Monster Target Selection after the Cut-In
@export var requires_target_selection: bool = false

## Standard untargeted execution
func execute(_hunter: Hunter) -> void:
	pass

## Targeted execution (used when requires_target_selection is true)
func execute_targeted(_hunter: Hunter, _target: Node2D) -> void:
	pass
