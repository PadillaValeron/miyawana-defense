class_name Village
extends Node2D

@export var village_width: float = 2850.0
@export var combat_scene_path: String = "res://scenes/combat/CombatArena.tscn"
@export var farm_scene_path: String = "res://scenes/farm/FarmScene.tscn"

@onready var camera: Camera2D = $Camera2D
@onready var hud_root: Control = $HUD/UIRoot
@onready var modal_container: Control = $HUD/UIRoot/ModalContainer

# World Buildings
@onready var btn_farm: Button = $Buildings/BtnFarm
@onready var btn_forge: Button = $Buildings/BtnForge
@onready var btn_house: Button = $Buildings/BtnHouse
@onready var btn_guild: Button = $Buildings/BtnGuild
@onready var btn_gacha: Button = $Buildings/BtnGacha
@onready var btn_kitchen: Button = get_node_or_null("Buildings/BtnKitchen")
@onready var btn_lab: Button = get_node_or_null("Buildings/BtnLab")

# Top Resource Bar
@onready var zenny_label: Label = $HUD/UIRoot/TopBar/HBox/ZennyLabel
@onready var acorns_label: Label = $HUD/UIRoot/TopBar/HBox/AcornsLabel
@onready var mats_label: Label = $HUD/UIRoot/TopBar/HBox/MatsLabel

# Bottom Quick Navigation
@onready var nav_farm: Button = $HUD/UIRoot/BottomNav/NavFarm
@onready var nav_forge: Button = $HUD/UIRoot/BottomNav/NavForge
@onready var nav_house: Button = $HUD/UIRoot/BottomNav/NavHouse
@onready var nav_guild: Button = $HUD/UIRoot/BottomNav/NavGuild
@onready var nav_gacha: Button = $HUD/UIRoot/BottomNav/NavGacha
@onready var nav_kitchen: Button = get_node_or_null("HUD/UIRoot/BottomNav/NavKitchen")
@onready var nav_lab: Button = get_node_or_null("HUD/UIRoot/BottomNav/NavLab")
@onready var btn_battle: Button = $HUD/UIRoot/BottomNav/BtnBattle


# Modals & Panels
@onready var info_popup: Panel = $HUD/UIRoot/ModalContainer/InfoPopup
@onready var modal_title: Label = $HUD/UIRoot/ModalContainer/InfoPopup/VBox/ModalTitle
@onready var modal_desc: Label = $HUD/UIRoot/ModalContainer/InfoPopup/VBox/ModalDesc
@onready var btn_close_modal: Button = $HUD/UIRoot/ModalContainer/InfoPopup/VBox/BtnClose

@onready var house_panel: HousePanel = get_node_or_null("HUD/UIRoot/ModalContainer/HousePanel")
@onready var forge_panel: ForgePanel = get_node_or_null("HUD/UIRoot/ModalContainer/ForgePanel")
@onready var guild_panel: GuildPanel = get_node_or_null("HUD/UIRoot/ModalContainer/GuildPanel")
@onready var barracks_panel: BarracksPanel = get_node_or_null("HUD/UIRoot/ModalContainer/BarracksPanel")
@onready var gacha_panel: GachaPanel = get_node_or_null("HUD/UIRoot/ModalContainer/GachaPanel")
@onready var kitchen_panel: KitchenPanel = get_node_or_null("HUD/UIRoot/ModalContainer/KitchenPanel")
@onready var lab_panel: LabPanel = get_node_or_null("HUD/UIRoot/ModalContainer/LabPanel")

# Camera Panning
var is_dragging: bool = false
var drag_distance_accumulated: float = 0.0
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_cam_x: float = 0.0
var cam_tween: Tween

func _ready() -> void:
	Engine.time_scale = 1.0
	close_all_modals()
	
	# 1. Connect Top Bar to GameManager
	GameManager.zenny_changed.connect(_on_zenny_changed)
	GameManager.acorns_changed.connect(_on_acorns_changed)
	GameManager.materials_changed.connect(_on_materials_changed)
	refresh_top_bar()
	
	# 2. Connect World Buildings
	btn_farm.pressed.connect(func(): _on_building_clicked("farm"))
	btn_forge.pressed.connect(func(): _on_building_clicked("forge"))
	btn_house.pressed.connect(func(): _on_building_clicked("house"))
	btn_guild.pressed.connect(func(): _on_building_clicked("guild"))
	btn_gacha.pressed.connect(func(): _on_building_clicked("gacha"))
	if btn_kitchen:
		btn_kitchen.pressed.connect(func(): _on_building_clicked("kitchen"))
	if btn_lab:
		btn_lab.pressed.connect(func(): _on_building_clicked("lab"))
	
	
	# 3. Connect Bottom Quick Navigation
	nav_farm.pressed.connect(func(): pan_camera_to(btn_farm.position.x + btn_farm.size.x * 0.5))
	nav_forge.pressed.connect(func(): pan_camera_to(btn_forge.position.x + btn_forge.size.x * 0.5))
	nav_house.pressed.connect(func(): pan_camera_to(btn_house.position.x + btn_house.size.x * 0.5))
	nav_guild.pressed.connect(func(): pan_camera_to(btn_guild.position.x + btn_guild.size.x * 0.5))
	nav_gacha.pressed.connect(func(): pan_camera_to(btn_gacha.position.x + btn_gacha.size.x * 0.5))
	if nav_kitchen and btn_kitchen:
		nav_kitchen.pressed.connect(func(): pan_camera_to(btn_kitchen.position.x + btn_kitchen.size.x * 0.5))
	if nav_lab and btn_lab:
		nav_lab.pressed.connect(func(): pan_camera_to(btn_lab.position.x + btn_lab.size.x * 0.5))
	btn_battle.pressed.connect(_on_deploy_to_battle_pressed)
	btn_close_modal.pressed.connect(close_all_modals)
	
	# 4. Connect Guild -> Barracks -> Combat workflow signals!
	if guild_panel:
		guild_panel.quest_accepted.connect(_on_quest_accepted)
	if barracks_panel:
		barracks_panel.back_pressed.connect(func(): if guild_panel: guild_panel.open_panel())
		barracks_panel.mission_started.connect(_on_deploy_to_battle_pressed)
		
	camera.position.x = clampf(btn_house.position.x + 120.0, get_min_cam_x(), get_max_cam_x())

# ==============================================================================
# TOP RESOURCE BAR SYNC
# ==============================================================================

func refresh_top_bar() -> void:
	_on_zenny_changed(GameManager.zenny)
	_on_acorns_changed(GameManager.neko_acorns)
	_on_materials_changed()

func _on_zenny_changed(new_amount: int) -> void:
	zenny_label.text = "Zenny: %d" % new_amount

func _on_acorns_changed(new_amount: int) -> void:
	acorns_label.text = "Neko Acorns: %d" % new_amount

func _on_materials_changed() -> void:
	var total_mats: int = 0
	for qty in GameManager.materials_inventory.values():
		total_mats += int(qty)
	mats_label.text = "Materials: %d" % total_mats

# ==============================================================================
# MODALS & HORIZONTAL STREET CAMERA
# ==============================================================================

func is_any_modal_open() -> bool:
	for child in modal_container.get_children():
		if child is Control and child.visible:
			return true
	return false

func close_all_modals() -> void:
	for child in modal_container.get_children():
		if child is Control:
			child.visible = false

func get_min_cam_x() -> float:
	return get_viewport_rect().size.x / (2.0 * camera.zoom.x)

func get_max_cam_x() -> float:
	return max(get_min_cam_x(), village_width - get_min_cam_x())

func is_pointer_over_hud() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	return hovered != null and hud_root.is_ancestor_of(hovered)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and event.keycode == KEY_ESCAPE:
		if is_any_modal_open():
			close_all_modals()
			return
			
	if is_any_modal_open():
		is_dragging = false
		return
		
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			if event.is_pressed():
				if not is_pointer_over_hud():
					is_dragging = true
					drag_distance_accumulated = 0.0
					drag_start_mouse_pos = event.position
					drag_start_cam_x = camera.position.x
					if cam_tween and cam_tween.is_valid():
						cam_tween.kill()
			else:
				is_dragging = false
				
	elif event is InputEventMouseMotion and is_dragging:
		drag_distance_accumulated += event.relative.length()
		if drag_distance_accumulated > 8.0:
			var delta_x: float = event.position.x - drag_start_mouse_pos.x
			var target_x: float = drag_start_cam_x - (delta_x / camera.zoom.x)
			camera.position.x = clampf(target_x, get_min_cam_x(), get_max_cam_x())

func pan_camera_to(target_x: float) -> void:
	if is_any_modal_open():
		return
	var clamped_x: float = clampf(target_x, get_min_cam_x(), get_max_cam_x())
	if cam_tween and cam_tween.is_valid():
		cam_tween.kill()
	cam_tween = create_tween()
	cam_tween.tween_property(camera, "position:x", clamped_x, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ==============================================================================
# ZONE ROUTING & SCENE TRANSITIONS
# ==============================================================================

func _on_building_clicked(zone_id: String) -> void:
	if drag_distance_accumulated > 12.0 or is_any_modal_open():
		return
		
	match zone_id:
		"farm":
			GameManager.save_game()
			get_tree().change_scene_to_file(farm_scene_path)
		"house":
			if house_panel: house_panel.open_panel()
		"forge":
			if forge_panel: forge_panel.open_panel()
		"guild":
			if guild_panel: guild_panel.open_panel()
		"gacha":
			if gacha_panel: gacha_panel.open_panel()
		"kitchen":
			if kitchen_panel: kitchen_panel.open_panel()
		"lab":
			if lab_panel: lab_panel.open_panel()

func open_placeholder_modal(title: String, desc: String) -> void:
	modal_title.text = title
	modal_desc.text = desc
	info_popup.visible = true

func _on_quest_accepted(_mission: MissionData) -> void:
	if barracks_panel:
		barracks_panel.open_panel()
	else:
		_on_deploy_to_battle_pressed()

func _on_deploy_to_battle_pressed() -> void:
	GameManager.save_game()
	get_tree().change_scene_to_file(combat_scene_path)
