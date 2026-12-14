class_name PrinceChargeTrait
extends TraitData

@export var walk_time_to_charge: float = 1.5
@export var charge_speed_mult: float = 1.75
@export var charge_damage_mult: float = 1.8

var walk_timer: float = 0.0
var is_charged: bool = false

func on_physics_process(hunter: Hunter, delta: float) -> void:
	if hunter.current_state == Hunter.State.IDLE_WALK and hunter.walk_tween != null and hunter.walk_tween.is_valid():
		if not is_charged:
			walk_timer += delta
			if walk_timer >= walk_time_to_charge:
				is_charged = true
				hunter.speed_multiplier *= charge_speed_mult
				hunter.sprite.modulate = Color(1.5, 1.3, 0.7) # Golden charge sprint glow!
	else:
		# Reset charge if stopped, knocked back, fainted, etc.
		if hunter.current_state != Hunter.State.IDLE_WALK and hunter.current_state != Hunter.State.ATTACKING:
			reset_charge(hunter)

func modify_outgoing_damage(hunter: Hunter, _target: Node2D, dmg_info: Dictionary) -> void:
	if is_charged:
		dmg_info["physical"] = roundi(float(dmg_info["physical"]) * charge_damage_mult)
		dmg_info["is_crit"] = true
		reset_charge(hunter)

func reset_charge(hunter: Hunter) -> void:
	walk_timer = 0.0
	if is_charged:
		is_charged = false
		hunter.speed_multiplier /= charge_speed_mult
		hunter.sprite.modulate = Color.WHITE
