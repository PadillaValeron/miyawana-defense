class_name ImpactCraterSkill
extends ActiveSkillData

@export_group("Core Slam (Small AoE + Massive Stun)")
## How far in front of the hunter the hammer impacts
@export var forward_slam_offset: float = 70.0
@export var inner_radius: float = 120.0
@export var inner_knockback: float = 20.0

@export_group("Delayed Shockwave (Large AoE + Lighter Damage)")
@export var outer_radius: float = 270.0
@export var shockwave_delay: float = 0.18
@export var shockwave_damage_multiplier: float = 0.85
@export var shockwave_stun_multiplier: float = 0.5
@export var outer_knockback: float = 55.0

func execute(hunter: Hunter) -> void:
	hunter.current_state = Hunter.State.ACTING
	hunter.stop_walking_animation()
	
	# Face closest/current target before leaping
	if hunter.is_valid_target(hunter.current_target):
		var dir_to_target: int = 1 if hunter.current_target.global_position.x > hunter.global_position.x else -1
		hunter.set_facing_direction(dir_to_target)
		
	var dir: int = hunter.facing_direction
	var f_scale: float = hunter.get_facing_scale_x()
	
	# =========================================================================
	# PHASE 1: OVERHEAD LEAP & WIND-UP (0.30s)
	# =========================================================================
	hunter.sprite.modulate = Color(2.2, 1.8, 0.7) # Golden impact charge glow
	var tween_up: Tween = hunter.create_tween().set_parallel(true)
	tween_up.tween_property(hunter.visual_root, "position:y", -115.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_up.tween_property(hunter.visual_root, "rotation_degrees", -18.0 * dir, 0.30)
	tween_up.tween_property(hunter.visual_root, "scale", Vector2(0.85 * f_scale, 1.25), 0.30)
	
	var hop_target_x: float = hunter.clamp_x_to_arena(hunter.position.x + (dir * 30.0))
	tween_up.tween_property(hunter, "position:x", hop_target_x, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	await tween_up.finished
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		if is_instance_valid(hunter):
			hunter.visual_root.position.y = 0.0
		return
		
	# =========================================================================
	# PHASE 2: CRUSHING SLAM DOWN (0.12s)
	# =========================================================================
	var tween_slam: Tween = hunter.create_tween().set_parallel(true)
	tween_slam.tween_property(hunter.visual_root, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween_slam.tween_property(hunter.visual_root, "rotation_degrees", 14.0 * dir, 0.12)
	tween_slam.tween_property(hunter.visual_root, "scale", Vector2(1.38 * f_scale, 0.65), 0.12)
	
	await tween_slam.finished
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		if is_instance_valid(hunter):
			hunter.visual_root.position.y = 0.0
		return
		
	# =========================================================================
	# PHASE 3: CORE IMPACT (Small AoE + HUGE Stun Buildup)
	# =========================================================================
	var slam_center_x: float = hunter.global_position.x + (dir * forward_slam_offset)
	var ground_y: float = hunter.global_position.y
	
	hunter.sprite.modulate = Color(3.5, 3.0, 1.5)
	spawn_crater_core_vfx(hunter, Vector2(slam_center_x, ground_y))
	EventBus.camera_shake_requested.emit(14.0, 0.22)
	
	var monsters: Array[Node] = hunter.get_tree().get_nodes_in_group("monsters")
	for m in monsters:
		if m is Node2D and hunter.is_valid_target(m):
			if abs(m.global_position.x - slam_center_x) <= inner_radius:
				if m.has_method("receive_hit"):
					var dmg_info: Dictionary = DamageCalculator.calculate_hunter_attack(
						hunter, m, base_damage_multiplier, stun_multiplier, bonus_stun_power
					)
					m.receive_hit(dmg_info, inner_knockback, slam_center_x)
					
	# =========================================================================
	# PHASE 4: DELAYED OUTER SHOCKWAVE (Wide AoE + Lighter Damage)
	# =========================================================================
	await hunter.get_tree().create_timer(shockwave_delay).timeout
	if not is_instance_valid(hunter) or hunter.current_state != Hunter.State.ACTING:
		if is_instance_valid(hunter):
			hunter.sprite.modulate = Color(1.0, 1.0, 1.0)
		return
		
	spawn_shockwave_ring_vfx(hunter, Vector2(slam_center_x, ground_y))
	EventBus.camera_shake_requested.emit(8.0, 0.18)
	
	monsters = hunter.get_tree().get_nodes_in_group("monsters")
	for m in monsters:
		if m is Node2D and hunter.is_valid_target(m):
			if abs(m.global_position.x - slam_center_x) <= outer_radius:
				if m.has_method("receive_hit"):
					var wave_dmg: Dictionary = DamageCalculator.calculate_hunter_attack(
						hunter, m, shockwave_damage_multiplier, shockwave_stun_multiplier, 0.0
					)
					m.receive_hit(wave_dmg, outer_knockback, slam_center_x)
					
	# =========================================================================
	# PHASE 5: RECOVERY
	# =========================================================================
	var tween_rec: Tween = hunter.create_tween().set_parallel(true)
	tween_rec.tween_property(hunter.sprite, "modulate", Color(1.0, 1.0, 1.0), 0.22)
	tween_rec.tween_property(hunter.visual_root, "scale", Vector2(1.0 * f_scale, 1.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_rec.tween_property(hunter.visual_root, "rotation_degrees", 0.0, 0.24)
	await tween_rec.finished
	
	if is_instance_valid(hunter) and hunter.current_state == Hunter.State.ACTING:
		hunter.current_state = Hunter.State.IDLE_WALK
		hunter.start_walking_animation()

func spawn_crater_core_vfx(hunter: Hunter, impact_pos: Vector2) -> void:
	var burst := ColorRect.new()
	burst.color = Color(1.0, 0.78, 0.15, 0.9) # Bright golden crater burst
	burst.size = Vector2(inner_radius * 2.0, 140.0)
	burst.pivot_offset = Vector2(inner_radius, 140.0)
	burst.z_index = 4
	
	hunter.get_tree().current_scene.add_child(burst)
	burst.global_position = impact_pos - Vector2(inner_radius, 140.0)
	
	var tween: Tween = burst.create_tween().set_parallel(true)
	tween.tween_property(burst, "scale", Vector2(1.15, 1.3), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(burst, "modulate:a", 0.0, 0.22)
	await tween.finished
	if is_instance_valid(burst):
		burst.queue_free()

func spawn_shockwave_ring_vfx(hunter: Hunter, impact_pos: Vector2) -> void:
	var wave := ColorRect.new()
	wave.color = Color(1.0, 0.55, 0.1, 0.8) # Wide amber ground shockwave
	wave.size = Vector2(60.0, 26.0)
	wave.pivot_offset = Vector2(30.0, 13.0)
	wave.z_index = 4
	
	hunter.get_tree().current_scene.add_child(wave)
	wave.global_position = impact_pos - Vector2(30.0, 13.0)
	
	var target_scale_x: float = (outer_radius * 2.0) / 60.0
	var tween: Tween = wave.create_tween().set_parallel(true)
	tween.tween_property(wave, "scale", Vector2(target_scale_x, 1.4), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(wave, "modulate:a", 0.0, 0.28)
	await tween.finished
	if is_instance_valid(wave):
		wave.queue_free()
