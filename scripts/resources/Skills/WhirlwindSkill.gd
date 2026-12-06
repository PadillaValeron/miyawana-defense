class_name WhirlwindSkill
extends ActiveSkillData

@export_group("Whirlwind Properties")
@export var spin_duration: float = 2.4
@export var hit_interval: float = 0.16
@export var spin_radius: float = 150.0
@export var knockback_per_hit: float = 8.0
@export var drift_speed: float = 45.0

func execute(hunter: Hunter) -> void:
	hunter.current_state = Hunter.State.ACTING
	hunter.stop_walking_animation()
	
	var dir: int = hunter.facing_direction
	var f_scale: float = hunter.get_facing_scale_x()
	
	var center_offset: float = 192.0
	if hunter.sprite.texture:
		center_offset = float(hunter.sprite.texture.get_height()) * 0.5
		
	var original_sprite_y: float = hunter.default_sprite_y
	
	# 1. Hover & Spin using TRACKED tween so kill_all_tweens() always catches it!
	hunter.sprite.position.y = original_sprite_y + center_offset
	hunter.visual_root.position.y = -center_offset - 25.0
	hunter.sprite.modulate = Color(1.3, 1.8, 2.6)
	
	var spin_tween: Tween = hunter.create_tracked_tween().set_loops()
	spin_tween.tween_property(hunter.visual_root, "rotation_degrees", 360.0 * dir, 0.18).from(0.0).set_trans(Tween.TRANS_LINEAR)
	
	# 2. Multi-hit shredder loop
	var elapsed: float = 0.0
	while elapsed < spin_duration:
		if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
			break
			
		var monsters = hunter.get_tree().get_nodes_in_group("monsters")
		for m in monsters:
			if m is Node2D and hunter.is_valid_target(m):
				if abs(m.global_position.x - hunter.global_position.x) <= spin_radius:
					if m.has_method("receive_hit"):
						var dmg_info: Dictionary = DamageCalculator.calculate_hunter_attack(hunter, m, base_damage_multiplier, stun_multiplier, bonus_stun_power)
						m.receive_hit(dmg_info, knockback_per_hit, hunter.global_position.x)
		
		if hunter.is_valid_target(hunter.current_target):
			var dir_to_target: int = 1 if hunter.current_target.global_position.x > hunter.global_position.x else -1
			hunter.position.x += dir_to_target * drift_speed * hit_interval
		else:
			hunter.position.x += dir * drift_speed * hit_interval
			
		await hunter.get_tree().create_timer(hit_interval).timeout
		elapsed += hit_interval
		
	# 3. Clean up spin tween
	if spin_tween and spin_tween.is_valid():
		spin_tween.kill()
		
	# CRITICAL: If she fainted or started celebrating victory mid-spin, DO NOT touch her rotation or position!
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		return
		
	# Restore feet pivot & normal color cleanly
	hunter.sprite.position.y = original_sprite_y
	hunter.sprite.modulate = Color(1.0, 1.0, 1.0)
	hunter.visual_root.rotation_degrees = wrapf(hunter.visual_root.rotation_degrees, -180.0, 180.0)
	
	var land_tween: Tween = hunter.create_tracked_tween().set_parallel(true)
	land_tween.tween_property(hunter.visual_root, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	land_tween.tween_property(hunter.visual_root, "rotation_degrees", 0.0, 0.15)
	land_tween.tween_property(hunter.visual_root, "scale", Vector2(1.0 * f_scale, 1.0), 0.15)
	await land_tween.finished
	
	if is_instance_valid(hunter) and hunter.current_state == Hunter.State.ACTING:
		hunter.current_state = Hunter.State.IDLE_WALK
		hunter.start_walking_animation()
