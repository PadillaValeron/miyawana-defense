class_name DamageCalculator
extends RefCounted

## Full Monster Hunter-inspired Damage, Stun & Trait Modifier Formula
static func calculate_hunter_attack(hunter: Hunter, target: Node2D, skill_multiplier: float = 1.0, stun_multiplier: float = 1.0, bonus_stun: float = 0.0) -> Dictionary:
	var hunter_atk: float = hunter.get_effective_base_attack() if hunter else 10.0
	var weapon: WeaponData = hunter.equipped_weapon if hunter else null
	
	var weapon_atk: float = 0.0
	var weapon_stun: float = 0.0
	var sharpness_mult: float = 1.0
	var phys_res: float = 1.0
	var elem_res: float = 1.0
	var elem_power: float = 0.0
	var elem_label: String = ""
	var affinity: float = 0.0
	
	if weapon:
		weapon_atk = weapon.attack_power
		weapon_stun = weapon.stun_power
		sharpness_mult = weapon.get_sharpness_multiplier()
		affinity = weapon.affinity
		elem_power = weapon.element_power
		elem_label = weapon.get_element_label()
		
		if target is Monster and target.data:
			phys_res = target.data.get_physical_resistance(weapon.damage_type)
			if weapon.element_type != WeaponData.ElementType.NONE:
				elem_res = target.data.get_elemental_resistance(weapon.element_type)
				
	var crit_mult: float = 1.0
	var is_crit: bool = false
	var is_feeble: bool = false
	
	var total_affinity: float = affinity + (hunter.bonus_crit_chance if hunter else 0.0)
	if total_affinity > 0.0 and randf() * 100.0 <= total_affinity:
		crit_mult = 1.25
		is_crit = true
	elif total_affinity < 0.0 and randf() * 100.0 <= abs(total_affinity):
		crit_mult = 0.75
		is_feeble = true
		
	var raw_physical: float = (hunter_atk + weapon_atk) * sharpness_mult * phys_res * crit_mult * skill_multiplier
	var raw_elemental: float = elem_power * elem_res * skill_multiplier
	
	var final_physical: int = max(1, roundi(raw_physical))
	var final_elemental: int = roundi(raw_elemental) if elem_power > 0.0 else 0
	var total_stun: float = (weapon_stun + bonus_stun) * stun_multiplier
	
	var effectiveness: String = "normal"
	if phys_res >= 1.2:
		effectiveness = "weak"
	elif phys_res <= 0.7:
		effectiveness = "resist"
		
	var result: Dictionary = {
		"physical": final_physical,
		"elemental": final_elemental,
		"element_type": elem_label,
		"total": float(final_physical + final_elemental),
		"stun": total_stun,
		"effectiveness": effectiveness,
		"is_crit": is_crit,
		"is_feeble": is_feeble
	}
	
	# Let active Hunter Traits modify damage (e.g. Combo Star, Berserker, Brute Weapon, Charge!)
	if hunter:
		for t in hunter.active_traits:
			t.modify_outgoing_damage(hunter, target, result)
		result["total"] = float(result["physical"] + result["elemental"])
		
	return result

static func calculate_damage_to_hunter(raw_damage: float, hunter: Hunter) -> float:
	if raw_damage <= 0.0 or not is_instance_valid(hunter):
		return 0.0
	var total_defense: float = max(-50.0, hunter.get_total_defense())
	var mitigation: float = 100.0 / (100.0 + total_defense)
	var final_damage: float = raw_damage * mitigation
	if hunter.damage_reduction_percent > 0.0:
		final_damage *= clampf(1.0 - hunter.damage_reduction_percent, 0.0, 1.0)
	return max(1.0, final_damage)
