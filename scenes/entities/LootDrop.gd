class_name LootDrop
extends Node2D

@onready var icon_sprite: Sprite2D = $IconSprite
@onready var fallback_shape: ColorRect = $FallbackShape

var loot_payload: Dictionary = {}
var target_chest: LootChestHUD = null
var hud_layer: Control = null
var is_collected: bool = false

func setup_and_drop(spawn_pos: Vector2, ground_y: float, payload: Dictionary, chest: LootChestHUD, ui_parent: Control) -> void:
	global_position = spawn_pos
	loot_payload = payload
	target_chest = chest
	hud_layer = ui_parent
	
	setup_visual()
	play_drop_and_fly_sequence(spawn_pos, ground_y)

func setup_visual() -> void:
	var loot_type: String = loot_payload.get("type", "zenny")
	
	if loot_type == "zenny":
		icon_sprite.visible = false
		fallback_shape.visible = true
		fallback_shape.color = Color("#facc15") # Gold coin placeholder
		fallback_shape.size = Vector2(24.0, 24.0)
		fallback_shape.position = Vector2(-12.0, -12.0)
		fallback_shape.rotation_degrees = 45.0
	else:
		var mat: MaterialData = loot_payload.get("material", null)
		if mat and mat.icon:
			icon_sprite.visible = true
			fallback_shape.visible = false
			icon_sprite.texture = mat.icon
			var fit: float = 36.0 / max(1.0, float(mat.icon.get_width()))
			icon_sprite.scale = Vector2(fit, fit)
		else:
			icon_sprite.visible = false
			fallback_shape.visible = true
			if mat and mat.rarity == MaterialData.Rarity.APEX_DROP:
				fallback_shape.color = Color("#c084fc") # Vivid purple Apex crystal
				fallback_shape.rotation_degrees = 45.0
			else:
				fallback_shape.color = Color("#d97706") # Timber brown plank
				fallback_shape.size = Vector2(30.0, 18.0)
				fallback_shape.position = Vector2(-15.0, -9.0)

func play_drop_and_fly_sequence(start_pos: Vector2, floor_y: float) -> void:
	# 1. Pop out in a random small arc onto the ground
	var land_x: float = start_pos.x + randf_range(-90.0, 90.0)
	var land_y: float = floor_y + randf_range(-10.0, 15.0)
	var peak_y: float = min(start_pos.y, land_y) - randf_range(70.0, 130.0)
	
	var pop_x: Tween = create_tween()
	pop_x.tween_property(self, "global_position:x", land_x, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	var pop_y: Tween = create_tween()
	pop_y.tween_property(self, "global_position:y", peak_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pop_y.tween_property(self, "global_position:y", land_y, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	
	await pop_y.finished
	if not is_instance_valid(self) or is_collected:
		return
		
	# 2. Rest briefly on the ground (~0.6s -> ~1s total before flying)
	await get_tree().create_timer(randf_range(0.45, 0.65)).timeout
	if not is_instance_valid(self) or is_collected:
		return
		
	# 3. Switch smoothly from World Coordinates to HUD Screen Coordinates!
	if is_instance_valid(target_chest) and is_instance_valid(hud_layer):
		var screen_pos: Vector2 = get_global_transform_with_canvas().origin
		get_parent().remove_child(self)
		hud_layer.add_child(self)
		global_position = screen_pos
		scale = Vector2(0.75, 0.75)
		z_index = 40
		
		# Wake up chest as loot flies toward it
		target_chest.wake_up_chest()
		var chest_dest: Vector2 = target_chest.get_chest_target_screen_pos()
		
		var fly_tween: Tween = create_tween().set_parallel(true)
		fly_tween.set_ignore_time_scale(true)
		fly_tween.tween_property(self, "global_position", chest_dest, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly_tween.tween_property(self, "scale", Vector2(0.35, 0.35), 0.36)
		await fly_tween.finished
		
	collect_now()

## Safely deposits this item into the Chest & GameManager (can also be forced on Victory/Defeat!)
func collect_now() -> void:
	if is_collected:
		return
	is_collected = true
	remove_from_group("pending_loot")
	
	if is_instance_valid(target_chest):
		target_chest.collect_loot_item(loot_payload)
	else:
		# Fallback straight to GameManager
		deposit_directly_to_manager(loot_payload)
		
	queue_free()

static func deposit_directly_to_manager(payload: Dictionary) -> void:
	if payload.get("type", "") == "zenny":
		GameManager.add_zenny(payload.get("amount", 0))
	elif payload.get("type", "") == "material":
		var mat: MaterialData = payload.get("material", null)
		if mat:
			GameManager.add_material(mat.id, payload.get("amount", 0))
