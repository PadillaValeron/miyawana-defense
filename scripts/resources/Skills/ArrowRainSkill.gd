class_name ArrowRainSkill
extends ActiveSkillData

@export_group("Arrow Volley Settings")
@export var arrow_count: int = 7
@export var shot_interval: float = 0.075
@export var arrow_speed: float = 1250.0
@export var knockback_per_arrow: float = 6.0
## Optional override projectile scene (uses equipped bow's projectile if left empty)
@export var fallback_arrow_scene: PackedScene

func _init() -> void:
	# Automatically enables Target Selection mode for this skill!
	requires_target_selection = true

func execute_targeted(hunter: Hunter, target: Node2D) -> void:
	hunter.current_state = Hunter.State.ACTING
	hunter.stop_walking_animation()
	
	if not is_instance_valid(target):
		hunter.current_state = Hunter.State.IDLE_WALK
		hunter.start_walking_animation()
		return
		
	# Pick projectile scene from equipped bow or fallback
	var proj_scene: PackedScene = fallback_arrow_scene
	if not proj_scene and hunter.equipped_weapon and hunter.equipped_weapon.projectile_scene:
		proj_scene = hunter.equipped_weapon.projectile_scene
		
	if not proj_scene:
		push_warning("ArrowRainSkill: No projectile_scene found on bow or fallback!")
		hunter.current_state = Hunter.State.IDLE_WALK
		hunter.start_walking_animation()
		return
		
	# Face the chosen target across any distance
	var dir: int = 1 if target.global_position.x > hunter.global_position.x else -1
	hunter.set_facing_direction(dir)
	var f_scale: float = hunter.get_facing_scale_x()
	
	# 1. Aim upward skywards pose!
	var prep_tween: Tween = hunter.create_tween().set_parallel(true)
	prep_tween.tween_property(hunter.visual_root, "rotation_degrees", -22.0 * dir, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	prep_tween.tween_property(hunter.visual_root, "scale", Vector2(1.12 * f_scale, 0.9), 0.15)
	await prep_tween.finished
	
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		return
		
	# 2. Rapid-fire volley into the sky!
	var spawn_height: float = -float(hunter.sprite.texture.get_height()) * 0.6 if hunter.sprite.texture else -180.0
	var dist: float = abs(target.global_position.x - hunter.global_position.x) if is_instance_valid(target) else 500.0
	var base_rain_arc: float = clampf(dist * 0.45, 250.0, 520.0)
	
	for i in range(arrow_count):
		if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
			break
			
		# Quick recoil pop per shot
		hunter.visual_root.scale = Vector2(0.92 * f_scale, 1.12)
		var recoil_tween: Tween = hunter.create_tween()
		recoil_tween.tween_property(hunter.visual_root, "scale", Vector2(1.05 * f_scale, 0.95), shot_interval * 0.9)
		
		# Launch high-arcing arrow!
		if is_instance_valid(target):
			var dmg_info: Dictionary = DamageCalculator.calculate_hunter_attack(
				hunter, target, base_damage_multiplier, stun_multiplier, bonus_stun_power
			)
			var arrow: Projectile = proj_scene.instantiate()
			hunter.get_tree().current_scene.add_child(arrow)
			
			var hand_pos: Vector2 = hunter.global_position + Vector2(20.0 * dir, spawn_height)
			var varied_arc: float = base_rain_arc + randf_range(-40.0, 45.0)
			var varied_speed: float = arrow_speed + randf_range(-100.0, 100.0)
			arrow.launch(hand_pos, target, dmg_info, knockback_per_arrow, hunter.global_position.x, varied_speed, varied_arc)
			
		await hunter.get_tree().create_timer(shot_interval).timeout
		
	# 3. Recover stance
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		return
		
	var rec_tween: Tween = hunter.create_tween().set_parallel(true)
	rec_tween.tween_property(hunter.visual_root, "rotation_degrees", 0.0, 0.2)
	rec_tween.tween_property(hunter.visual_root, "scale", Vector2(1.0 * f_scale, 1.0), 0.2)
	await rec_tween.finished
	
	if is_instance_valid(hunter) and hunter.current_state == Hunter.State.ACTING:
		hunter.current_state = Hunter.State.IDLE_WALK
		hunter.start_walking_animation()
