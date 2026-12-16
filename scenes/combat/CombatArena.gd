class_name CombatArena
extends Node2D

enum UIState { IDLE, PICK_HUNTER, PICK_MONSTER, CINEMATIC, GAME_OVER }
enum PendingOrder { NONE, OFFENSE, RETREAT, TARGET, SKILL_TARGET }

@onready var camera: Camera2D = $Camera2D
@onready var ui_root: Control = $HUD/UIRoot
@onready var loot_chest_hud: LootChestHUD = get_node_or_null("HUD/UIRoot/LootChestHUD")

@export_group("Arena & Spawning")
@export var lane_total_width: float = 3000.0
@export var monster_scene: PackedScene
@export var default_monster_data: MonsterData
@export var max_active_monsters: int = 6

@export_group("UI Prefabs")
@export var monster_card_scene: PackedScene
@export var floating_text_scene: PackedScene
@export var loot_drop_scene: PackedScene

@export_group("Squad Prefabs")
@export var hunter_scene: PackedScene
@export var hunter_portrait_scene: PackedScene
@export var skill_button_scene: PackedScene

@onready var hunters_container: Node2D = $Entities/Hunters

# World & Spawner nodes
@onready var world_dark_overlay: ColorRect = $WorldDarkOverlay
@onready var monsters_container: Node2D = $Entities/Monsters
@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint")
@onready var wave_manager: WaveManager = get_node_or_null("WaveManager")
@onready var guild_gate: GuildGate = null

# HUD Overlay & Containers
@onready var input_blocker: ColorRect = $HUD/UIRoot/DarkOverlay
@onready var top_left_hud: MarginContainer = $HUD/UIRoot/TopLeft
@onready var top_right_hud: MarginContainer = $HUD/UIRoot/TopRight
@onready var bottom_left_hud: MarginContainer = $HUD/UIRoot/BottomLeft
@onready var bottom_right_hud: MarginContainer = $HUD/UIRoot/BottomRight

@onready var squad_portraits_container: HBoxContainer = $HUD/UIRoot/TopLeft/SquadPortraits
@onready var monster_cards_container: HBoxContainer = $HUD/UIRoot/TopRight/MonsterCardsContainer
@onready var skills_bar_container: HBoxContainer = $HUD/UIRoot/BottomRight/SkillsBar

# Gate HUD, Warning, Wave Banner & Victory/Defeat
@onready var gate_label: Label = get_node_or_null("HUD/UIRoot/TopCenter/GateStatus/GateLabel")
@onready var gate_health_bar: ProgressBar = get_node_or_null("HUD/UIRoot/TopCenter/GateStatus/GateHealthBar")
@onready var defeat_panel: Panel = get_node_or_null("HUD/UIRoot/DefeatPanel")
@onready var btn_retry: Button = get_node_or_null("HUD/UIRoot/DefeatPanel/VBoxContainer/BtnRetry")
@onready var victory_panel: Panel = get_node_or_null("HUD/UIRoot/VictoryPanel")
@onready var btn_play_again: Button = get_node_or_null("HUD/UIRoot/VictoryPanel/VBoxContainer/BtnPlayAgain")
@onready var btn_defeat_village: Button = get_node_or_null("HUD/UIRoot/DefeatPanel/VBoxContainer/BtnReturnVillage")
@onready var btn_victory_village: Button = get_node_or_null("HUD/UIRoot/VictoryPanel/VBoxContainer/BtnReturnVillage")
@onready var boss_warning_indicator: Panel = get_node_or_null("HUD/UIRoot/BossWarningIndicator")
@onready var boss_warning_label: Label = get_node_or_null("HUD/UIRoot/BossWarningIndicator/WarningLabel")

# Wave Banner UI
@onready var wave_banner: VBoxContainer = get_node_or_null("HUD/UIRoot/WaveBanner")
@onready var wave_title_label: Label = get_node_or_null("HUD/UIRoot/WaveBanner/WaveTitleLabel")
@onready var countdown_label: Label = get_node_or_null("HUD/UIRoot/WaveBanner/CountdownLabel")
@onready var monsters_sub_label: Label = get_node_or_null("HUD/UIRoot/WaveBanner/MonstersSubLabel")
@onready var preview_icons_container: HBoxContainer = get_node_or_null("HUD/UIRoot/WaveBanner/PreviewIcons")
@onready var btn_skip_prep: Button = get_node_or_null("HUD/UIRoot/WaveBanner/BtnSkipPrep")

@onready var btn_offense: Button = $HUD/UIRoot/BottomLeft/CommandBar/BtnOffense
@onready var btn_retreat: Button = $HUD/UIRoot/BottomLeft/CommandBar/BtnRetreat
@onready var btn_target: Button = $HUD/UIRoot/BottomLeft/CommandBar/BtnTarget
@onready var btn_cancel: Button = $HUD/UIRoot/BottomLeft/CommandBar/BtnCancel

# Camera dragging & cinematic state
var is_dragging_camera: bool = false
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_camera_pos: Vector2 = Vector2.ZERO
var camera_focus_tween: Tween
var boss_cam_saved_pos: Vector2 = Vector2.ZERO
var boss_cam_saved_zoom: Vector2 = Vector2(0.5, 0.5)

# Combat & Director state
var active_hunters: Array[Hunter] = []
var active_portraits: Array[HunterPortrait] = []
var active_monster_cards: Array[MonsterCard] = []
var warning_monsters: Array[Monster] = []

var ui_state: UIState = UIState.IDLE
var pending_order: PendingOrder = PendingOrder.NONE
var pending_hunter: Hunter = null

var previewed_hunter: Hunter = null
var previewed_monster: Monster = null
var prep_session_id: int = 0

const DIMMED_COLOR: Color = Color(0.3, 0.3, 0.3, 1.0)
const BRIGHT_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)

func _ready() -> void:
	Engine.time_scale = 1.0
	add_to_group("combat_arena")
	
# 1. Dynamically spawn the active squad chosen in Barracks (or keep editor fallback)
	spawn_squad_from_manager()
			
	for h in active_hunters:
		if h.data:
			var equipped: WeaponData = GameManager.get_equipped_weapon_for_hunter(h.data.id)
			if equipped:
				h.equip_weapon(equipped)
	
	for node in get_tree().get_nodes_in_group("monsters"):
		if node is Monster:
			register_monster(node)
			
	guild_gate = get_tree().get_first_node_in_group("guild_gate") as GuildGate
	if is_instance_valid(guild_gate):
		guild_gate.health_changed.connect(_on_gate_health_changed)
		guild_gate.gate_destroyed.connect(_on_gate_destroyed)
		_on_gate_health_changed(guild_gate.current_health, guild_gate.max_health)
		
	if defeat_panel: defeat_panel.visible = false
	if victory_panel: victory_panel.visible = false
	if btn_retry: btn_retry.pressed.connect(_on_retry_pressed)
	if btn_play_again: btn_play_again.pressed.connect(_on_retry_pressed)
	if btn_defeat_village: btn_defeat_village.pressed.connect(_on_return_to_village_pressed)
	if btn_victory_village: btn_victory_village.pressed.connect(_on_return_to_village_pressed)
	if boss_warning_indicator: boss_warning_indicator.visible = false
	if wave_banner: wave_banner.visible = false
			
	for child in squad_portraits_container.get_children():
		if child is HunterPortrait:
			active_portraits.append(child)
			child.portrait_clicked.connect(_on_hunter_portrait_clicked)
			child.portrait_hovered.connect(_on_hunter_portrait_hovered)
			child.portrait_unhovered.connect(_on_hunter_portrait_unhovered)
			
	if skills_bar_container:
		for child in skills_bar_container.get_children():
			if child is SkillButton:
				child.skill_button_clicked.connect(_on_skill_button_clicked)
			
	btn_offense.pressed.connect(_on_btn_offense_pressed)
	btn_retreat.pressed.connect(_on_btn_retreat_pressed)
	btn_target.pressed.connect(_on_btn_target_pressed)
	btn_cancel.pressed.connect(cancel_command_mode)
	
	EventBus.damage_text_requested.connect(_on_damage_text_requested)
	EventBus.camera_shake_requested.connect(_on_camera_shake_requested)
	EventBus.boss_warning_changed.connect(_on_boss_warning_changed)
	EventBus.loot_dropped.connect(_on_loot_dropped)
	
	reset_ui_to_idle()
	var half_width: float = get_half_visible_world_width()
	if camera.position.x < half_width:
		camera.position.x = half_width
		
	if wave_manager:
		wave_manager.prep_started.connect(_on_wave_prep_started)
		wave_manager.prep_tick.connect(_on_wave_prep_tick)
		wave_manager.prep_ended.connect(_on_wave_prep_ended)
		wave_manager.banner_announced.connect(_on_wave_banner_announced)
		wave_manager.mission_victory.connect(_on_mission_victory)
		if btn_skip_prep:
			btn_skip_prep.pressed.connect(_on_btn_skip_prep_pressed)
		if GameManager.selected_mission != null:
			wave_manager.mission_data = GameManager.selected_mission
		wave_manager.start_mission(self)

func spawn_squad_from_manager() -> void:
	if hunter_scene and hunter_portrait_scene and skill_button_scene and not GameManager.active_squad_ids.is_empty():
		# Determine exact ground floor Y from GuildGate (or existing static hunter)
		var floor_y: float = 950.0
		var gate_ref: GuildGate = get_tree().get_first_node_in_group("guild_gate") as GuildGate
		if is_instance_valid(gate_ref):
			floor_y = gate_ref.global_position.y
		elif hunters_container.get_child_count() > 0:
			floor_y = hunters_container.get_child(0).global_position.y
			
		# Immediately remove static editor placeholders from SceneTree & Groups
		for child in hunters_container.get_children():
			hunters_container.remove_child(child)
			child.queue_free()
		for child in squad_portraits_container.get_children():
			squad_portraits_container.remove_child(child)
			child.queue_free()
		for child in skills_bar_container.get_children():
			skills_bar_container.remove_child(child)
			child.queue_free()
			
		# Spawn Slot 1 at Vanguard (X=480) down to Slot 4 at Rearguard (X=240)
		for i in range(GameManager.active_squad_ids.size()):
			var h_id: String = GameManager.active_squad_ids[i]
			var h_data: HunterData = GameManager.get_hunter_data(h_id)
			if not h_data:
				continue
				
			# 1. Spawn Hunter entity
			var h: Hunter = hunter_scene.instantiate()
			h.data = h_data
			h.position = Vector2(480.0 - (i * 80.0), floor_y)
			if not h.is_in_group("hunters"):
				h.add_to_group("hunters")
			hunters_container.add_child(h)
			h.equip_weapon(GameManager.get_equipped_weapon_for_hunter(h_id))
			active_hunters.append(h)
			
			# 2. Spawn live Patapon Mirror Portrait
			var portrait: HunterPortrait = hunter_portrait_scene.instantiate()
			portrait.target_hunter = h
			squad_portraits_container.add_child(portrait)
			
			# 3. Spawn Liquid Cooldown Skill Button
			var skill_btn: SkillButton = skill_button_scene.instantiate()
			skill_btn.target_hunter = h
			skills_bar_container.add_child(skill_btn)
		
	else:
		# Fallback for standalone F6 testing without Village
		for node in get_tree().get_nodes_in_group("hunters"):
			if node is Hunter:
				active_hunters.append(node)
		# Initialize all unlocked Traits with full squad visibility!
	for h in active_hunters:
		h.init_traits(active_hunters)
		h.fainted.connect(_on_hunter_fainted)

func _on_hunter_fainted(fainted_hunter: Hunter) -> void:
	for h in active_hunters:
		if is_instance_valid(h):
			h.notify_ally_fainted(fainted_hunter)

func _physics_process(_delta: float) -> void:
	sort_monster_cards_by_distance()
	refresh_all_target_badges()
	update_offscreen_boss_warning()
	
	# Safety: If all monsters die while player was picking a target, auto-cancel cleanly!
	if ui_state == UIState.PICK_MONSTER and active_monster_cards.is_empty():
		cancel_command_mode()

# ==============================================================================
# WAVE BANNER UI & VICTORY HANDLERS
# ==============================================================================

func _on_wave_prep_started(title_text: String, preview_entries: Array[WaveSpawnEntry]) -> void:
	if not wave_banner:
		return
	prep_session_id += 1
	var current_session: int = prep_session_id
	
	wave_banner.visible = true
	if wave_title_label: wave_title_label.text = title_text
	if countdown_label: countdown_label.visible = true
	if monsters_sub_label: monsters_sub_label.visible = true
	
	if preview_icons_container and monster_card_scene:
		preview_icons_container.visible = true
		for child in preview_icons_container.get_children():
			child.queue_free()
		for entry in preview_entries:
			if entry and entry.monster_data:
				var preview_card: MonsterCard = monster_card_scene.instantiate()
				preview_icons_container.add_child(preview_card)
				preview_card.setup_preview(entry.monster_data, entry.role)
				
	if btn_skip_prep:
		btn_skip_prep.visible = true
		btn_skip_prep.disabled = true
		btn_skip_prep.text = "WAIT..."
		await get_tree().create_timer(2.0).timeout
		if current_session == prep_session_id and is_instance_valid(btn_skip_prep) and wave_manager and wave_manager.current_phase == WaveManager.Phase.PREP_COUNTDOWN:
			btn_skip_prep.disabled = false
			btn_skip_prep.text = "SKIP >>"

func _on_btn_skip_prep_pressed() -> void:
	if btn_skip_prep:
		btn_skip_prep.disabled = true
		btn_skip_prep.release_focus()
	if wave_manager:
		wave_manager.skip_prep()

func _on_wave_prep_tick(seconds_left: int) -> void:
	if countdown_label:
		countdown_label.text = "%d seconds left" % seconds_left

func _on_wave_prep_ended() -> void:
	if wave_banner:
		wave_banner.visible = false

func _on_wave_banner_announced(text: String, duration: float) -> void:
	if not wave_banner:
		return
	wave_banner.visible = true
	if wave_title_label: wave_title_label.text = text
	if countdown_label: countdown_label.visible = false
	if monsters_sub_label: monsters_sub_label.visible = false
	if preview_icons_container: preview_icons_container.visible = false
	if btn_skip_prep: btn_skip_prep.visible = false
	
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(wave_banner) and wave_manager and wave_manager.current_phase != WaveManager.Phase.PREP_COUNTDOWN:
		wave_banner.visible = false

func _on_mission_victory() -> void:
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
		
	# Grant Quest Completion Rewards separately from dropped monster loot!
	var active_mission: MissionData = wave_manager.mission_data if wave_manager else GameManager.selected_mission
	if active_mission:
		GameManager.mark_mission_completed(active_mission)
		if victory_panel and victory_panel.has_node("VBoxContainer/Label"):
			var v_lbl: Label = victory_panel.get_node("VBoxContainer/Label")
			v_lbl.text = "VICTORY! QUEST CLEARED!\nReward: +%d Zenny | +%d Neko Acorns" % [active_mission.reward_zenny, active_mission.reward_acorns]
			
	GameManager.clear_active_meal()
	flush_pending_loot_and_save()
	reset_ui_to_idle()
	ui_state = UIState.GAME_OVER
	if wave_banner: wave_banner.visible = false
	if victory_panel: victory_panel.visible = true

# ==============================================================================
# OFF-SCREEN BOSS WARNING TELEGRAPH (!!)
# ==============================================================================

func _on_boss_warning_changed(monster: Node2D, is_warning: bool) -> void:
	if monster is Monster:
		if is_warning and not warning_monsters.has(monster):
			warning_monsters.append(monster)
		elif not is_warning:
			warning_monsters.erase(monster)

func update_offscreen_boss_warning() -> void:
	if not boss_warning_indicator:
		return
	warning_monsters = warning_monsters.filter(func(m): return is_instance_valid(m) and m.current_state != Monster.State.DEAD)
	if warning_monsters.is_empty() or ui_state == UIState.CINEMATIC or ui_state == UIState.GAME_OVER:
		boss_warning_indicator.visible = false
		return
		
	var boss: Monster = warning_monsters[0]
	var screen_pos: Vector2 = boss.get_global_transform_with_canvas().origin
	var view_size: Vector2 = get_viewport_rect().size
	
	if screen_pos.x > view_size.x:
		boss_warning_indicator.visible = true
		boss_warning_indicator.position.x = view_size.x - boss_warning_indicator.size.x - 16.0
		boss_warning_indicator.position.y = clampf(screen_pos.y - 160.0, 90.0, view_size.y - 110.0)
		if boss_warning_label: boss_warning_label.text = "!! APEX >>"
	elif screen_pos.x < 0.0:
		boss_warning_indicator.visible = true
		boss_warning_indicator.position.x = 16.0
		boss_warning_indicator.position.y = clampf(screen_pos.y - 160.0, 90.0, view_size.y - 110.0)
		if boss_warning_label: boss_warning_label.text = "<< APEX !!"
	else:
		boss_warning_indicator.visible = false
		
	if boss_warning_indicator.visible:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		boss_warning_indicator.modulate.a = lerpf(0.45, 1.0, pulse)

# ==============================================================================
# BOSS MASSIVE ATTACK CINEMATIC
# ==============================================================================

func begin_boss_massive_cinematic(boss: Monster, gate: GuildGate) -> void:
	reset_ui_to_idle()
	ui_state = UIState.CINEMATIC
	is_dragging_camera = false
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
		
	boss_cam_saved_pos = camera.position
	boss_cam_saved_zoom = camera.zoom
	Engine.time_scale = 0.0
	input_blocker.visible = true
	
	top_left_hud.modulate = DIMMED_COLOR
	top_right_hud.modulate = DIMMED_COLOR
	bottom_left_hud.modulate = DIMMED_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	boss.set_highlight(true)
	if is_instance_valid(gate): gate.z_index = 50
		
	var gate_x: float = gate.get_front_wall_x() if is_instance_valid(gate) else 140.0
	var midpoint_x: float = (gate_x + boss.global_position.x) * 0.5
	var center_y: float = boss.global_position.y - 220.0
	
	world_dark_overlay.modulate.a = 0.0
	world_dark_overlay.visible = true
	
	var tween_in: Tween = create_tween().set_parallel(true)
	tween_in.set_ignore_time_scale(true)
	tween_in.tween_property(world_dark_overlay, "modulate:a", 1.25, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_in.tween_property(camera, "position", Vector2(midpoint_x, center_y), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween_in.tween_property(camera, "zoom", Vector2(0.32, 0.32), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tween_in.finished
	
	if is_instance_valid(boss):
		boss.sprite.modulate = Color(5.0, 1.2, 1.5)
		var f_tween: Tween = create_tween()
		f_tween.set_ignore_time_scale(true)
		f_tween.tween_property(boss.sprite, "modulate", Color(1.4, 0.8, 0.9), 0.22)
		
	await get_tree().create_timer(0.28, true, false, true).timeout

func end_boss_massive_cinematic(boss: Monster, gate: GuildGate) -> void:
	if is_instance_valid(boss): boss.set_highlight(false)
	if is_instance_valid(gate): gate.z_index = 0
		
	if ui_state != UIState.GAME_OVER:
		reset_ui_to_idle()
		var half_w: float = get_viewport_rect().size.x / (2.0 * boss_cam_saved_zoom.x)
		var return_x: float = clampf(boss_cam_saved_pos.x, half_w, max(half_w, lane_total_width - half_w))
		
		if camera_focus_tween and camera_focus_tween.is_valid():
			camera_focus_tween.kill()
		camera_focus_tween = create_tween().set_parallel(true)
		camera_focus_tween.set_ignore_time_scale(true)
		camera_focus_tween.tween_property(camera, "position", Vector2(return_x, boss_cam_saved_pos.y), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		camera_focus_tween.tween_property(camera, "zoom", boss_cam_saved_zoom, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func play_boss_victory_cinematic(boss: Monster) -> void:
	reset_ui_to_idle()
	ui_state = UIState.CINEMATIC
	is_dragging_camera = false
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
		
	var saved_cam_y: float = camera.position.y
	
	# 1. FREEZE WORLD & SOFT KIRBY WHITEOUT (leaving Apex in spotlight!)
	Engine.time_scale = 0.0
	input_blocker.visible = true
	top_left_hud.modulate = DIMMED_COLOR
	top_right_hud.modulate = DIMMED_COLOR
	bottom_left_hud.modulate = DIMMED_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	# Tint WorldDarkOverlay into a soft, non-blinding bright mist
	world_dark_overlay.color = Color(0.92, 0.94, 1.0, 0.78)
	world_dark_overlay.modulate.a = 0.0
	world_dark_overlay.visible = true
	
	var half_h: float = float(boss.data.texture_idle.get_height()) * 0.5 * boss.scale.y if (is_instance_valid(boss) and boss.data and boss.data.texture_idle) else 200.0
	var boss_pos: Vector2 = boss.global_position - Vector2(0.0, half_h) if is_instance_valid(boss) else camera.position
	
	var tween_in: Tween = create_tween().set_parallel(true)
	tween_in.set_ignore_time_scale(true)
	tween_in.tween_property(world_dark_overlay, "modulate:a", 1.0, 0.25)
	tween_in.tween_property(camera, "position", boss_pos, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_in.tween_property(camera, "zoom", Vector2(0.75, 0.75), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# 2. WAIT FOR APEX TO SHAKE & EXPLODE (drops Apex Core!)
	if is_instance_valid(boss) and boss.is_inside_tree():
		await boss.boss_exploded
	else:
		await get_tree().create_timer(1.2, true, false, true).timeout
		
	# 3. BRIEF FULL WHITE FLASH -> TELEPORT & HEAL HUNTERS BEHIND THE CURTAIN!
	var flash_tween: Tween = create_tween()
	flash_tween.set_ignore_time_scale(true)
	flash_tween.tween_property(world_dark_overlay, "color", Color(1.0, 1.0, 1.0, 0.96), 0.12)
	await flash_tween.finished
	
	# Reset and celebrate WHILE world is still at 0.0 (kills all old tweens before time resumes!)
	for i in range(active_hunters.size()):
		if is_instance_valid(active_hunters[i]):
			active_hunters[i].celebrate_victory(240.0 + (i * 95.0))
			
	Engine.time_scale = 1.0
	camera.zoom = Vector2(0.5, 0.5)
	camera.position = Vector2(get_half_visible_world_width(), saved_cam_y)
	
	
	var start_spot_x: float = 240.0
	for i in range(active_hunters.size()):
		if is_instance_valid(active_hunters[i]):
			active_hunters[i].celebrate_victory(start_spot_x + (i * 95.0))
			
	# Restore HUD colors so player sees the Loot Chest clearly!
	top_left_hud.modulate = BRIGHT_COLOR
	top_right_hud.modulate = BRIGHT_COLOR
	bottom_left_hud.modulate = DIMMED_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	# 4. FADE OUT WHITE CURTAIN -> WATCH HUNTERS CHEER & APEX CORE FLY INTO CHEST!
	var fade_out: Tween = create_tween()
	fade_out.set_ignore_time_scale(true)
	fade_out.tween_property(world_dark_overlay, "modulate:a", 0.0, 0.45)
	await fade_out.finished
	
	world_dark_overlay.visible = false
	world_dark_overlay.color = Color(0.0, 0.0, 0.0, 0.70) # Restore dark color for future runs
	world_dark_overlay.modulate.a = 1.0
	
	# Wait 1.6s so you watch the Apex Core & Zenny land cleanly inside the Chest!
	await get_tree().create_timer(1.6, true, false, true).timeout

# ==============================================================================
# GUILD GATE HUD & DEFEAT LOGIC
# ==============================================================================

func _on_gate_health_changed(current_hp: float, max_hp: float) -> void:
	if gate_health_bar:
		gate_health_bar.max_value = max_hp
		gate_health_bar.value = current_hp
		if current_hp < max_hp:
			gate_health_bar.modulate = Color(2.5, 0.4, 0.4)
			var tween: Tween = create_tween()
			tween.set_ignore_time_scale(true)
			tween.tween_property(gate_health_bar, "modulate", Color(1.0, 1.0, 1.0), 0.25)
	if gate_label:
		gate_label.text = "GUILD GATE: %d / %d" % [roundi(current_hp), roundi(max_hp)]

func _on_gate_destroyed() -> void:
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
	reset_ui_to_idle()
	ui_state = UIState.GAME_OVER
	GameManager.clear_active_meal()
	Engine.time_scale = 0.0
	if wave_banner: wave_banner.visible = false
	if defeat_panel: defeat_panel.visible = true

func _on_retry_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

func _on_return_to_village_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/village/Village.tscn")
# ==============================================================================
# MONSTER SPAWNING SYSTEM
# ==============================================================================

func spawn_monster(monster_data: MonsterData, role: Monster.Role, bypass_limit: bool = false) -> Monster:
	if not monster_scene or not monster_data:
		push_warning("Cannot spawn monster: missing monster_scene or monster_data!")
		return null
	if not bypass_limit and active_monster_cards.size() >= max_active_monsters:
		return null
		
	var new_monster: Monster = monster_scene.instantiate()
	new_monster.data = monster_data
	new_monster.role = role
	monsters_container.add_child(new_monster)
	
	var base_spawn_pos: Vector2 = Vector2(lane_total_width - 300.0, 950.0)
	if spawn_point:
		base_spawn_pos = spawn_point.global_position
	elif active_hunters.size() > 0:
		base_spawn_pos = Vector2(lane_total_width - 300.0, active_hunters[0].global_position.y)
		
	new_monster.global_position = base_spawn_pos + Vector2(randf_range(-40.0, 40.0), randf_range(-20.0, 20.0))
	register_monster(new_monster)
	return new_monster

# ==============================================================================
# M.U.G.E.N. STYLE SKILL CUT-IN & TARGETED / UNTARGETED DISPATCHER
# ==============================================================================

func _on_skill_button_clicked(hunter: Hunter) -> void:
	if ui_state != UIState.IDLE:
		return
	trigger_hunter_skill(hunter)

func trigger_hunter_skill(hunter: Hunter) -> bool:
	if ui_state != UIState.IDLE or not is_instance_valid(hunter):
		return false
	if not hunter.can_use_active_skill():
		return false
		
	var skill: ActiveSkillData = hunter.data.active_skill
	
	if skill.requires_target_selection:
		# Do not allow casting a targeted skill if there are zero monsters alive
		if get_tree().get_nodes_in_group("monsters").is_empty():
			print("No valid monsters to target!")
			return false
			
		# Lock hunter WITHOUT consuming cooldown yet (refunded if player cancels!)
		hunter.prepare_active_skill(false)
		if skill.play_cut_in:
			await play_skill_cut_in(hunter, true) # Keep darkness smoothly into Bullet Time!
			
		if is_instance_valid(hunter) and ui_state != UIState.GAME_OVER:
			if get_tree().get_nodes_in_group("monsters").is_empty():
				hunter.cancel_prepared_skill()
				reset_ui_to_idle()
				return false
			pending_order = PendingOrder.SKILL_TARGET
			pending_hunter = hunter
			enter_pick_monster_mode()
	else:
		# Standard untargeted skill: consume cooldown immediately
		hunter.prepare_active_skill(true)
		if skill.play_cut_in:
			await play_skill_cut_in(hunter, false)
		if is_instance_valid(hunter) and ui_state != UIState.GAME_OVER:
			hunter.execute_prepared_skill()
	return true

func play_skill_cut_in(hunter: Hunter, keep_dark_for_targeting: bool = false) -> void:
	ui_state = UIState.CINEMATIC
	is_dragging_camera = false
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
		
	var original_cam_pos: Vector2 = camera.position
	var original_cam_zoom: Vector2 = camera.zoom
	Engine.time_scale = 0.0
	input_blocker.visible = true
	
	top_left_hud.modulate = DIMMED_COLOR
	top_right_hud.modulate = DIMMED_COLOR
	bottom_left_hud.modulate = DIMMED_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	hunter.set_highlight(true)
	var half_h: float = float(hunter.sprite.texture.get_height()) * 0.5 if hunter.sprite.texture else 180.0
	var zoom_target_pos: Vector2 = Vector2(hunter.global_position.x, hunter.global_position.y - half_h)
	
	world_dark_overlay.modulate.a = 0.0
	world_dark_overlay.visible = true
	
	var tween_in: Tween = create_tween().set_parallel(true)
	tween_in.set_ignore_time_scale(true)
	tween_in.tween_property(world_dark_overlay, "modulate:a", 1.2, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_in.tween_property(camera, "position", zoom_target_pos, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween_in.tween_property(camera, "zoom", Vector2(0.92, 0.92), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tween_in.finished
	
	if is_instance_valid(hunter):
		var f_scale: float = hunter.get_facing_scale_x()
		hunter.sprite.modulate = Color(4.5, 4.5, 4.5)
		var tween_flash: Tween = create_tween().set_parallel(true)
		tween_flash.set_ignore_time_scale(true)
		tween_flash.tween_property(hunter.sprite, "modulate", Color(1.0, 1.0, 1.0), 0.25)
		tween_flash.tween_property(hunter.visual_root, "scale", Vector2(1.14 * f_scale, 1.14), 0.1)
		tween_flash.chain().tween_property(hunter.visual_root, "scale", Vector2(1.0 * f_scale, 1.0), 0.14)
	
	await get_tree().create_timer(0.32, true, false, true).timeout
	
	var target_out_x: float = original_cam_pos.x
	if is_instance_valid(hunter) and not keep_dark_for_targeting:
		var half_w: float = get_viewport_rect().size.x / (2.0 * original_cam_zoom.x)
		target_out_x = clampf(hunter.global_position.x, half_w, max(half_w, lane_total_width - half_w))
		
	var tween_out: Tween = create_tween().set_parallel(true)
	tween_out.set_ignore_time_scale(true)
	if keep_dark_for_targeting:
		# Smoothly relax darkness to standard 1.0 opacity for Bullet-Time Target UI
		tween_out.tween_property(world_dark_overlay, "modulate:a", 1.0, 0.16)
	else:
		tween_out.tween_property(world_dark_overlay, "modulate:a", 0.0, 0.16)
	tween_out.tween_property(camera, "position", Vector2(target_out_x, original_cam_pos.y), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween_out.tween_property(camera, "zoom", original_cam_zoom, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween_out.finished
	
	if is_instance_valid(hunter):
		hunter.set_highlight(false)
		
	if not keep_dark_for_targeting:
		bottom_left_hud.modulate = BRIGHT_COLOR
		reset_ui_to_idle()

# ==============================================================================
# GUIDED BULLET-TIME COMMAND WORKFLOW
# ==============================================================================

func _on_btn_offense_pressed() -> void:
	if ui_state == UIState.IDLE:
		enter_pick_hunter_mode(PendingOrder.OFFENSE)
	elif ui_state == UIState.PICK_HUNTER and pending_order == PendingOrder.OFFENSE:
		execute_order_for_target(null)

func _on_btn_retreat_pressed() -> void:
	if ui_state == UIState.IDLE:
		enter_pick_hunter_mode(PendingOrder.RETREAT)
	elif ui_state == UIState.PICK_HUNTER and pending_order == PendingOrder.RETREAT:
		execute_order_for_target(null)

func _on_btn_target_pressed() -> void:
	if ui_state == UIState.IDLE:
		enter_pick_hunter_mode(PendingOrder.TARGET)
	elif ui_state == UIState.PICK_HUNTER and pending_order == PendingOrder.TARGET:
		pending_hunter = null
		clear_hunter_preview()
		enter_pick_monster_mode()

func _on_hunter_portrait_clicked(hunter: Hunter) -> void:
	if not is_instance_valid(hunter):
		return
	if ui_state == UIState.IDLE:
		focus_camera_on_x(hunter.global_position.x)
		return
	if ui_state == UIState.PICK_HUNTER:
		if hunter.current_state == Hunter.State.FAINTED:
			return
		if previewed_hunter != hunter:
			set_hunter_preview(hunter)
			focus_camera_on_x(hunter.global_position.x)
		else:
			clear_hunter_preview()
			if pending_order == PendingOrder.TARGET:
				pending_hunter = hunter
				enter_pick_monster_mode()
			else:
				execute_order_for_target(hunter)

func _on_monster_card_clicked(monster: Monster) -> void:
	if not is_instance_valid(monster):
		return
	if ui_state == UIState.IDLE:
		focus_camera_on_x(monster.global_position.x)
		return
	if ui_state == UIState.PICK_MONSTER:
		if previewed_monster != monster:
			set_monster_preview(monster)
			focus_camera_on_x(monster.global_position.x)
		else:
			clear_monster_preview()
			execute_order_for_target(pending_hunter, monster)

func enter_pick_hunter_mode(order: PendingOrder) -> void:
	ui_state = UIState.PICK_HUNTER
	pending_order = order
	pending_hunter = null
	clear_hunter_preview()
	clear_monster_preview()
	
	Engine.time_scale = 0.2
	is_dragging_camera = false
	
	world_dark_overlay.modulate.a = 1.0
	world_dark_overlay.visible = true
	input_blocker.visible = true
	
	top_left_hud.modulate = BRIGHT_COLOR
	top_right_hud.modulate = DIMMED_COLOR
	bottom_left_hud.modulate = BRIGHT_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	btn_cancel.visible = true
	btn_cancel.modulate = BRIGHT_COLOR
	
	btn_offense.disabled = (order != PendingOrder.OFFENSE)
	btn_retreat.disabled = (order != PendingOrder.RETREAT)
	btn_target.disabled = (order != PendingOrder.TARGET)
	
	btn_offense.modulate = BRIGHT_COLOR if order == PendingOrder.OFFENSE else DIMMED_COLOR
	btn_retreat.modulate = BRIGHT_COLOR if order == PendingOrder.RETREAT else DIMMED_COLOR
	btn_target.modulate = BRIGHT_COLOR if order == PendingOrder.TARGET else DIMMED_COLOR
	
	match order:
		PendingOrder.OFFENSE: btn_offense.text = "⚔️ EVERYONE"
		PendingOrder.RETREAT: btn_retreat.text = "🛡️ EVERYONE"
		PendingOrder.TARGET:  btn_target.text = "🎯 EVERYONE"

func enter_pick_monster_mode() -> void:
	ui_state = UIState.PICK_MONSTER
	clear_monster_preview()
	
	Engine.time_scale = 0.2
	world_dark_overlay.modulate.a = 1.0
	world_dark_overlay.visible = true
	input_blocker.visible = true
	
	top_left_hud.modulate = DIMMED_COLOR
	top_right_hud.modulate = BRIGHT_COLOR
	bottom_left_hud.modulate = BRIGHT_COLOR
	bottom_right_hud.modulate = DIMMED_COLOR
	
	btn_offense.disabled = true
	btn_retreat.disabled = true
	btn_target.disabled = true
	
	btn_offense.modulate = DIMMED_COLOR
	btn_retreat.modulate = DIMMED_COLOR
	btn_target.modulate = DIMMED_COLOR
	btn_target.text = "🎯 TARGET"
	
	btn_cancel.visible = true
	btn_cancel.modulate = BRIGHT_COLOR

func execute_order_for_target(target_hunter: Hunter, target_monster: Monster = null) -> void:
	match pending_order:
		PendingOrder.OFFENSE:
			if target_hunter != null:
				if target_hunter.current_state != Hunter.State.FAINTED:
					target_hunter.order_offensive()
			else:
				for h in active_hunters:
					if h.current_state != Hunter.State.FAINTED:
						h.order_offensive()
		PendingOrder.RETREAT:
			if target_hunter != null:
				if target_hunter.current_state != Hunter.State.FAINTED:
					target_hunter.order_retreat()
			else:
				for h in active_hunters:
					if h.current_state != Hunter.State.FAINTED:
						h.order_retreat()
		PendingOrder.TARGET:
			if is_instance_valid(target_monster):
				if target_hunter != null:
					if target_hunter.current_state != Hunter.State.FAINTED:
						target_hunter.order_focus(target_monster)
				else:
					for h in active_hunters:
						if h.current_state != Hunter.State.FAINTED:
							h.order_focus(target_monster)
		PendingOrder.SKILL_TARGET:
			if is_instance_valid(target_hunter) and is_instance_valid(target_monster):
				var chosen_hunter: Hunter = target_hunter
				var chosen_monster: Monster = target_monster
				chosen_hunter.start_skill_cooldown()
				reset_ui_to_idle()
				chosen_hunter.execute_prepared_skill(chosen_monster)
				return
				
	reset_ui_to_idle()

func cancel_command_mode() -> void:
	# Refund targeted skill preparation if canceled before picking a monster!
	if pending_order == PendingOrder.SKILL_TARGET and is_instance_valid(pending_hunter):
		pending_hunter.cancel_prepared_skill()
	reset_ui_to_idle()

func reset_ui_to_idle() -> void:
	if ui_state == UIState.GAME_OVER:
		return
	ui_state = UIState.IDLE
	pending_order = PendingOrder.NONE
	pending_hunter = null
	clear_hunter_preview()
	clear_monster_preview()
	
	Engine.time_scale = 1.0
	world_dark_overlay.modulate.a = 1.0
	world_dark_overlay.visible = false
	input_blocker.visible = false
	
	top_left_hud.modulate = BRIGHT_COLOR
	top_right_hud.modulate = BRIGHT_COLOR
	bottom_left_hud.modulate = BRIGHT_COLOR
	bottom_right_hud.modulate = BRIGHT_COLOR
	
	btn_cancel.visible = false
	btn_offense.disabled = false
	btn_retreat.disabled = false
	btn_target.disabled = false
	
	btn_offense.modulate = BRIGHT_COLOR
	btn_retreat.modulate = BRIGHT_COLOR
	btn_target.modulate = BRIGHT_COLOR
	
	btn_offense.text = "⚔️ OFFENSE"
	btn_retreat.text = "🛡️ RETREAT"
	btn_target.text = "🎯 TARGET"

# ==============================================================================
# PREVIEW HIGHLIGHTS
# ==============================================================================

func set_hunter_preview(hunter: Hunter) -> void:
	clear_hunter_preview()
	previewed_hunter = hunter
	if is_instance_valid(previewed_hunter):
		previewed_hunter.set_highlight(true)
	for p in active_portraits:
		p.set_preview_selected(p.target_hunter == hunter)

func clear_hunter_preview() -> void:
	if is_instance_valid(previewed_hunter):
		previewed_hunter.set_highlight(false)
	previewed_hunter = null
	for p in active_portraits:
		p.set_preview_selected(false)

func set_monster_preview(monster: Monster) -> void:
	clear_monster_preview()
	previewed_monster = monster
	if is_instance_valid(previewed_monster):
		previewed_monster.set_highlight(true)
	for card in active_monster_cards:
		if is_instance_valid(card):
			card.set_preview_selected(card.target_monster == monster)

func clear_monster_preview() -> void:
	if is_instance_valid(previewed_monster):
		previewed_monster.set_highlight(false)
	previewed_monster = null
	for card in active_monster_cards:
		if is_instance_valid(card):
			card.set_preview_selected(false)

func _on_hunter_portrait_hovered(hunter: Hunter) -> void:
	if ui_state == UIState.PICK_MONSTER or ui_state == UIState.CINEMATIC or ui_state == UIState.GAME_OVER:
		return
	if is_instance_valid(hunter):
		hunter.set_highlight(true)

func _on_hunter_portrait_unhovered(hunter: Hunter) -> void:
	if ui_state == UIState.CINEMATIC or ui_state == UIState.GAME_OVER:
		return
	if is_instance_valid(hunter) and hunter != previewed_hunter:
		hunter.set_highlight(false)

func _on_monster_card_hovered(monster: Monster) -> void:
	if ui_state == UIState.PICK_HUNTER or ui_state == UIState.CINEMATIC or ui_state == UIState.GAME_OVER:
		return
	if is_instance_valid(monster):
		monster.set_highlight(true)

func _on_monster_card_unhovered(monster: Monster) -> void:
	if ui_state == UIState.CINEMATIC or ui_state == UIState.GAME_OVER:
		return
	if is_instance_valid(monster) and monster != previewed_monster:
		monster.set_highlight(false)

# ==============================================================================
# CAMERA & SANDBOX DEBUG INPUTS
# ==============================================================================

func get_half_visible_world_width() -> float:
	var screen_width: float = get_viewport_rect().size.x
	return screen_width / (2.0 * camera.zoom.x)

func is_drag_button(button_index: int) -> bool:
	return button_index == MOUSE_BUTTON_LEFT or button_index == MOUSE_BUTTON_RIGHT or button_index == MOUSE_BUTTON_MIDDLE

func is_any_drag_button_held() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.is_pressed():
		if is_drag_button(event.button_index):
			is_dragging_camera = false
	elif event is InputEventMouseMotion and is_dragging_camera:
		if not is_any_drag_button_held() or ui_state != UIState.IDLE:
			is_dragging_camera = false
			return
		var mouse_delta: Vector2 = event.position - drag_start_mouse_pos
		var target_cam_x: float = drag_start_camera_pos.x - (mouse_delta.x / camera.zoom.x)
		var half_width: float = get_half_visible_world_width()
		camera.position.x = clampf(target_cam_x, half_width, max(half_width, lane_total_width - half_width))
	elif event is InputEventKey and event.is_pressed() and event.keycode == KEY_ESCAPE:
		if ui_state == UIState.PICK_HUNTER or ui_state == UIState.PICK_MONSTER:
			cancel_command_mode()

func _unhandled_input(event: InputEvent) -> void:
	if ui_state != UIState.IDLE:
		return
	if event is InputEventMouseButton and event.is_pressed():
		if is_drag_button(event.button_index):
			is_dragging_camera = true
			drag_start_mouse_pos = event.position
			drag_start_camera_pos = camera.position
			if camera_focus_tween and camera_focus_tween.is_valid():
				camera_focus_tween.kill()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		if wave_manager and wave_manager.current_phase == WaveManager.Phase.SANDBOX:
			match event.keycode:
				KEY_1: spawn_monster(default_monster_data, Monster.Role.INVADER)
				KEY_2: spawn_monster(default_monster_data, Monster.Role.RUSHER)
				KEY_3: spawn_monster(default_monster_data, Monster.Role.TARGETER)
				KEY_4: spawn_monster(default_monster_data, Monster.Role.APEX)

# ==============================================================================
# MONSTER HUD MANAGEMENT, FLOATING TEXT & CAMERA FOCUS
# ==============================================================================

func register_monster(monster: Monster) -> void:
	if not monster_card_scene or not monster_cards_container:
		return
	var card: MonsterCard = monster_card_scene.instantiate()
	monster_cards_container.add_child(card)
	card.setup(monster)
	
	card.card_hovered.connect(_on_monster_card_hovered)
	card.card_unhovered.connect(_on_monster_card_unhovered)
	card.card_clicked.connect(_on_monster_card_clicked)
	
	active_monster_cards.append(card)
	monster.died.connect(func(_m): active_monster_cards.erase(card))

func sort_monster_cards_by_distance() -> void:
	active_monster_cards = active_monster_cards.filter(func(c): return is_instance_valid(c) and is_instance_valid(c.target_monster))
	if active_monster_cards.size() <= 1:
		return
	active_monster_cards.sort_custom(func(a: MonsterCard, b: MonsterCard) -> bool:
		return a.target_monster.global_position.x < b.target_monster.global_position.x
	)
	for i in range(active_monster_cards.size()):
		var card: MonsterCard = active_monster_cards[i]
		if card.get_index() != i:
			monster_cards_container.move_child(card, i)

func refresh_all_target_badges() -> void:
	for card in active_monster_cards:
		if not is_instance_valid(card) or not is_instance_valid(card.target_monster):
			continue
		var focusing_hunters: Array[Hunter] = []
		for h in active_hunters:
			if is_instance_valid(h) and h.current_command == Hunter.CommandState.FOCUS and h.focus_target == card.target_monster:
				focusing_hunters.append(h)
		card.update_target_badges(focusing_hunters)

func focus_camera_on_x(target_x: float) -> void:
	if is_dragging_camera:
		return
	var half_width: float = get_half_visible_world_width()
	var clamped_x: float = clampf(target_x, half_width, max(half_width, lane_total_width - half_width))
	
	if camera_focus_tween and camera_focus_tween.is_valid():
		camera_focus_tween.kill()
		
	camera_focus_tween = create_tween()
	camera_focus_tween.set_ignore_time_scale(true)
	camera_focus_tween.tween_property(camera, "position:x", clamped_x, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_damage_text_requested(world_pos: Vector2, damage_info: Dictionary) -> void:
	if not floating_text_scene:
		return
	var text_node: FloatingText = floating_text_scene.instantiate()
	add_child(text_node)
	text_node.global_position = world_pos
	text_node.setup_and_play(damage_info)

func _on_camera_shake_requested(intensity: float, duration: float) -> void:
	var shake_tween: Tween = create_tween()
	shake_tween.set_ignore_time_scale(true)
	var steps: int = max(1, int(duration / 0.04))
	for i in range(steps):
		var rand_offset := Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
		shake_tween.tween_property(camera, "offset", rand_offset, 0.04)
	shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)

func _on_loot_dropped(world_pos: Vector2, loot_items: Array[Dictionary]) -> void:
	if not loot_drop_scene:
		for item in loot_items:
			LootDrop.deposit_directly_to_manager(item)
		return
	for item in loot_items:
		var drop: LootDrop = loot_drop_scene.instantiate()
		add_child(drop)
		var spawn_start: Vector2 = world_pos + Vector2(0.0, -90.0)
		drop.setup_and_drop(spawn_start, world_pos.y, item, loot_chest_hud, ui_root)

func flush_pending_loot_and_save() -> void:
	for node in get_tree().get_nodes_in_group("pending_loot"):
		if node is LootDrop and is_instance_valid(node):
			node.collect_now()
	GameManager.save_game()
