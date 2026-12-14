class_name TraitData
extends Resource

@export_group("Identity & Unlock")
@export var trait_name: String = "Passive Trait"
@export_multiline var description: String = "Description of what this trait does."
@export var icon: Texture2D
## How many DUPES are required to unlock (0 = Innate on pull #1, 1 = 1st Dupe / 2 pulls, 2 = 2nd Dupe...)
@export var required_dupes: int = 1

func is_unlocked(hunter_pull_count: int) -> bool:
	var dupes: int = max(0, hunter_pull_count - 1)
	return dupes >= required_dupes

# ==============================================================================
# THE 9 MODULAR COMBAT HOOKS (Override only what each Trait needs!)
# ==============================================================================

## 1. Runs once at battle start (great for squad synergies & passive stat boosts)
func on_combat_start(_hunter: Hunter, _squad: Array[Hunter]) -> void:
	pass

## 2. Runs every physics frame (great for Clash Royale Charge timers, evades, decay timers)
func on_physics_process(_hunter: Hunter, _delta: float) -> void:
	pass

## 3. AI Filter: lets a trait remove certain targets (e.g. Hammer ignoring stunned enemies!)
func filter_target_candidates(_hunter: Hunter, candidates: Array[Node2D]) -> Array[Node2D]:
	return candidates

## 4. AI Priority: lets a trait pick a specific enemy from valid candidates (e.g. Lowest HP!)
func pick_preferred_target(_hunter: Hunter, _candidates: Array[Node2D]) -> Node2D:
	return null

## 5. Math Modifier: runs inside DamageCalculator before dealing damage!
func modify_outgoing_damage(_hunter: Hunter, _target: Node2D, _dmg_info: Dictionary) -> void:
	pass

## 6. Runs immediately after landing a hit (great for Combo Star stacks, lifesteal, etc.)
func on_hit_dealt(_hunter: Hunter, _target: Node2D, _dmg_info: Dictionary) -> void:
	pass

## 7. Defensive Interceptor: runs BEFORE taking damage!
## hit_context = { "damage": float, "knockback": float, "attacker_x": float, "is_launch": bool, "is_projectile": bool, "cancelled": bool }
func on_incoming_hit(_hunter: Hunter, _hit_context: Dictionary) -> void:
	pass

## 8. Runs when this hunter faints or revives
func on_faint(_hunter: Hunter, _squad: Array[Hunter]) -> void:
	pass

func on_revive(_hunter: Hunter, _squad: Array[Hunter]) -> void:
	pass

## 9. Runs when a teammate faints (great for Partner Vengeance!)
func on_ally_fainted(_hunter: Hunter, _fainted_ally: Hunter) -> void:
	pass
