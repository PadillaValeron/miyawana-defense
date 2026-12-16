class_name MealData
extends Resource

@export_group("Identity & Recipe")
@export var id: String = "meal_spicy_meat"
@export var meal_name: String = "Spicy Flame Steak"
@export_multiline var description: String = "Blazing herbs seared onto thick meat. Fires up your squad's speed!"
@export var icon: Texture2D
## Check true for failed / comedic dubious dishes (disables Lucky Meal proc)
@export var is_bad_dish: bool = false

## Specific ingredients required (Order-independent: A+B matches B+A!)
@export var ingredient_a: MaterialData
@export var ingredient_b: MaterialData

@export_group("Temporary Next-Mission Buffs (1.5x if Lucky!)")
@export var hp_bonus_pct: float = 0.0
@export var atk_bonus_pct: float = 0.0
@export var def_bonus_flat: float = 0.0
@export var move_speed_pct: float = 0.0
@export var atk_cooldown_reduction_pct: float = 0.0
@export var crit_chance_bonus: float = 0.0
@export var revive_speed_pct: float = 0.0

@export_group("Special Combat Mechanics")
## Chance (0.0 to 0.8) to completely evade an incoming attack!
@export_range(0.0, 0.8) var dodge_chance: float = 0.0
## Survive one lethal hit per mission with 1 HP remaining!
@export var grants_guts: bool = false

@export_group("First-Discovery Permanent Micro-Buff (Once!)")
@export var perm_hp_flat: float = 2.0
@export var perm_atk_flat: float = 0.5
@export var perm_def_flat: float = 0.5

func matches_ingredients(mat_a_id: String, mat_b_id: String) -> bool:
	if not ingredient_a or not ingredient_b:
		return false
	var id_a: String = ingredient_a.id
	var id_b: String = ingredient_b.id
	return (id_a == mat_a_id and id_b == mat_b_id) or (id_a == mat_b_id and id_b == mat_a_id)
