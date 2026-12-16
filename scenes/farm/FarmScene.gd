class_name FarmScene
extends Node2D

@export var farm_width: float = 2800.0
@export var village_scene_path: String = "res://scenes/village/Village.tscn"

@onready var camera: Camera2D = $Camera2D
@onready var hud_root: Control = $HUD/UIRoot
@onready var modal_container: Control = $HUD/UIRoot/ModalContainer

# Top Bar
@onready var zenny_label: Label = $HUD/UIRoot/TopBar/HBox/ZennyLabel
@onready var acorns_label: Label = $HUD/UIRoot/TopBar/HBox/AcornsLabel
@onready var mats_label: Label = $HUD/UIRoot/TopBar/HBox/MatsLabel
@onready var btn_collect_all: Button = $HUD/UIRoot/TopBar/HBox/BtnCollectAll
@onready var btn_global_upgrade: Button = $HUD/UIRoot/TopBar/HBox/BtnGlobalUpgrade
@onready var btn_return_village: Button = $HUD/UIRoot/TopBar/HBox/BtnReturnVillage
@onready var toast_label: Label = $HUD/UIRoot/ToastLabel

# World Stations mapped by ID
@onready var station_buttons: Dictionary = {
	"zenny_mill": $Stations/BtnZennyMill,
	"mine":       $Stations/BtnMine,
	"mushrooms":  $Stations/BtnMushrooms,
	"plants":     $Stations/BtnPlants,
	"honey":      $Stations/BtnHoney,
	"fishing":    $Stations/BtnFishing,
	"bugs":       $Stations/BtnBugs,
	"meat":       $Stations/BtnMeat
}
@onready var btn_expeditions: Button = $Stations/BtnExpeditions

# Bottom Navigation
@onready var nav_mill: Button = $HUD/UIRoot/BottomNav/NavMill
@onready var nav_mine: Button = $HUD/UIRoot/BottomNav/NavMine
@onready var nav_mushrooms: Button = $HUD/UIRoot/BottomNav/NavMushrooms
@onready var nav_plants: Button = $HUD/UIRoot/BottomNav/NavPlants
@onready var nav_honey: Button = $HUD/UIRoot/BottomNav/NavHoney
@onready var nav_fishing: Button = $HUD/UIRoot/BottomNav/NavFishing
@onready var nav_expeditions: Button = $HUD/UIRoot/BottomNav/NavExpeditions
@onready var nav_bugs: Button = $HUD/UIRoot/BottomNav/NavBugs
@onready var nav_meat: Button = $HUD/UIRoot/BottomNav/NavMeat

# Station Modal
@onready var station_modal: PanelContainer = $HUD/UIRoot/ModalContainer/StationModal
@onready var station_title: Label = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/StationTitle
@onready var station_info: RichTextLabel = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/StationInfo
@onready var btn_collect_station: Button = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/BtnCollectStation
@onready var btn_boost_station: Button = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/BtnBoostStation
@onready var btn_upgrade_station: Button = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/BtnUpgradeStation
@onready var btn_close_station: Button = $HUD/UIRoot/ModalContainer/StationModal/Margin/VBox/BtnCloseStation

# Global Upgrade Modal
@onready var global_modal: PanelContainer = $HUD/UIRoot/ModalContainer/GlobalUpgradeModal
@onready var global_info: RichTextLabel = $HUD/UIRoot/ModalContainer/GlobalUpgradeModal/Margin/VBox/GlobalInfo
@onready var btn_buy_global: Button = $HUD/UIRoot/ModalContainer/GlobalUpgradeModal/Margin/VBox/BtnBuyGlobal
@onready var btn_close_global: Button = $HUD/UIRoot/ModalContainer/GlobalUpgradeModal/Margin/VBox/BtnCloseGlobal

@onready var expedition_panel: ExpeditionPanel = get_node_or_null("HUD/UIRoot/ModalContainer/ExpeditionPanel")

# Camera Panning
var is_dragging: bool = false
var drag_distance_accumulated: float = 0.0
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_cam_x: float = 0.0
var cam_tween: Tween

var active_station_id: String = ""
var sync_tick_timer: float = 0.0
var toast_tween: Tween

func _ready() -> void:
	Engine.time_scale = 1.0
	close_all_modals()
	
	# Sync offline earnings immediately upon entering Farm!
	GameManager.sync_farm_production()
	
	GameManager.zenny_changed.connect(func(_v): refresh_top_bar())
	GameManager.acorns_changed.connect(func(_v): refresh_top_bar())
	GameManager.materials_changed.connect(refresh_top_bar)
	GameManager.farm_updated.connect(refresh_station_displays)
	
	# Connect world station clicks
	for s_id in station_buttons.keys():
		var btn: Button = station_buttons[s_id]
		btn.pressed.connect(func(): _on_station_clicked(s_id))
		
	btn_expeditions.pressed.connect(_on_expeditions_clicked)
	
	# Bottom Quick Navigation
	nav_mill.pressed.connect(func(): pan_to_node(station_buttons["zenny_mill"]))
	nav_mine.pressed.connect(func(): pan_to_node(station_buttons["mine"]))
	nav_mushrooms.pressed.connect(func(): pan_to_node(station_buttons["mushrooms"]))
	nav_plants.pressed.connect(func(): pan_to_node(station_buttons["plants"]))
	nav_honey.pressed.connect(func(): pan_to_node(station_buttons["honey"]))
	nav_fishing.pressed.connect(func(): pan_to_node(station_buttons["fishing"]))
	nav_expeditions.pressed.connect(func(): pan_to_node(btn_expeditions))
	nav_bugs.pressed.connect(func(): pan_to_node(station_buttons["bugs"]))
	nav_meat.pressed.connect(func(): pan_to_node(station_buttons["meat"]))
	
	# Top Bar Actions
	btn_collect_all.pressed.connect(_on_collect_all_pressed)
	btn_global_upgrade.pressed.connect(open_global_upgrade_modal)
	btn_return_village.pressed.connect(_on_return_village_pressed)
	
	# Modals Actions
	btn_collect_station.pressed.connect(_on_collect_station_pressed)
	btn_boost_station.pressed.connect(_on_boost_station_pressed)
	btn_upgrade_station.pressed.connect(_on_upgrade_station_pressed)
	btn_close_station.pressed.connect(close_all_modals)
	
	btn_buy_global.pressed.connect(_on_buy_global_pressed)
	btn_close_global.pressed.connect(close_all_modals)
	
	camera.position.x = get_min_cam_x()
	refresh_top_bar()
	refresh_station_displays()

func _process(delta: float) -> void:
	sync_tick_timer += delta
	if sync_tick_timer >= 1.0:
		sync_tick_timer = 0.0
		GameManager.sync_farm_production()
		refresh_expedition_button_display()

func refresh_top_bar() -> void:
	zenny_label.text = "Zenny: %d" % GameManager.zenny
	acorns_label.text = "Acorns: %d" % GameManager.neko_acorns
	var total_mats: int = 0
	for q in GameManager.materials_inventory.values():
		total_mats += int(q)
	mats_label.text = "Mats: %d" % total_mats

func refresh_station_displays() -> void:
	for s_id in station_buttons.keys():
		var btn: Button = station_buttons[s_id]
		var cfg: Dictionary = GameManager.FARM_STATIONS_CONFIG[s_id]
		var lvl: int = int(GameManager.farm_station_levels.get(s_id, 1))
		var stored: int = int(floor(float(GameManager.farm_station_stored.get(s_id, 0.0))))
		var cap: int = GameManager.get_station_max_capacity(s_id)
		var rate: float = GameManager.get_station_rate_per_minute(s_id)
		btn.text = "%s\nLv.%d  (%.1f/min)\nStored: %d / %d" % [cfg["name"], lvl, rate, stored, cap]
		
	if station_modal.visible and active_station_id != "":
		refresh_station_modal()
	if global_modal.visible:
		refresh_global_modal()
	refresh_expedition_button_display()

func refresh_expedition_button_display() -> void:
	if not GameManager.has_active_expedition():
		btn_expeditions.text = "BAKANEKO EXPEDITIONS\n(5 Paths Available)"
		btn_expeditions.modulate = Color.WHITE
	elif GameManager.is_expedition_finished():
		btn_expeditions.text = "EXPEDITION COMPLETE!\n[CLICK TO CLAIM!]"
		btn_expeditions.modulate = Color("#4ade80")
	else:
		var rem: int = GameManager.get_expedition_remaining_seconds()
		btn_expeditions.text = "EXPEDITION IN PROGRESS\n%02d:%02d left" % [int(rem / 60), rem % 60]
		btn_expeditions.modulate = Color("#38bdf8")

# ==============================================================================
# STATION & GLOBAL UPGRADE MODALS
# ==============================================================================

func _on_station_clicked(station_id: String) -> void:
	if drag_distance_accumulated > 12.0 or is_any_modal_open():
		return
	active_station_id = station_id
	station_modal.visible = true
	refresh_station_modal()

func refresh_station_modal() -> void:
	var cfg: Dictionary = GameManager.FARM_STATIONS_CONFIG[active_station_id]
	var lvl: int = int(GameManager.farm_station_levels.get(active_station_id, 1))
	var stored_f: float = float(GameManager.farm_station_stored.get(active_station_id, 0.0))
	var ready_int: int = int(floor(stored_f))
	var cap: int = GameManager.get_station_max_capacity(active_station_id)
	var rate: float = GameManager.get_station_rate_per_minute(active_station_id)
	var upg_cost: Dictionary = GameManager.get_station_upgrade_cost(active_station_id)
	
	station_title.text = "%s (Lv.%d)" % [cfg["name"], lvl]
	station_info.text = (
		"[b]Production Rate:[/b] %.2f / min\n" % rate +
		"[b]Stored Ready:[/b] [color=#4ade80]%d[/color] / %d  (Progress: %d%%)\n\n" % [ready_int, cap, int((stored_f - float(ready_int)) * 100.0)] +
		"[b]Next Upgrade Cost:[/b] %d Zenny + %d Neko Acorns" % [upg_cost["zenny"], upg_cost["acorns"]]
	)
	
	btn_collect_station.disabled = (ready_int <= 0)
	btn_collect_station.text = "COLLECT (%d)" % ready_int if ready_int > 0 else "NOTHING READY"
	
	btn_boost_station.disabled = (GameManager.neko_acorns < 1 or ready_int >= cap)
	btn_upgrade_station.disabled = (GameManager.zenny < upg_cost["zenny"] or GameManager.neko_acorns < upg_cost["acorns"])

func _on_collect_station_pressed() -> void:
	var msg: String = GameManager.collect_farm_station(active_station_id)
	if msg != "":
		show_toast("Collected: " + msg)
	refresh_station_modal()

func _on_boost_station_pressed() -> void:
	if GameManager.boost_station_with_acorns(active_station_id, 1, 15.0):
		show_toast("Bakaneko Boost! +15 minutes generated!")
		refresh_station_modal()

func _on_upgrade_station_pressed() -> void:
	if GameManager.upgrade_farm_station(active_station_id):
		show_toast("Station Upgraded!")
		refresh_station_modal()

func _on_collect_all_pressed() -> void:
	var results: Array[String] = GameManager.collect_all_farm_stations()
	if results.is_empty():
		show_toast("Nothing ready to collect yet!")
	else:
		show_toast("Collected All: " + " | ".join(results))

func open_global_upgrade_modal() -> void:
	if is_any_modal_open():
		return
	global_modal.visible = true
	refresh_global_modal()

func refresh_global_modal() -> void:
	var lvl: int = GameManager.farm_global_level
	var cost: Dictionary = GameManager.get_global_farm_upgrade_cost()
	var current_bonus: int = (lvl - 1) * 25
	var next_bonus: int = lvl * 25
	
	global_info.text = (
		"[b]Global Bakaneko Training Lv.%d[/b]\n" % lvl +
		"Current Speed Bonus to ALL Stations: [color=#4ade80]+%d%%[/color]\n" % current_bonus +
		"Next Level Bonus: [color=#fde047]+%d%%[/color]\n\n" % next_bonus +
		"[b]Cost:[/b] %d Zenny + %d Neko Acorns" % [cost["zenny"], cost["acorns"]]
	)
	btn_buy_global.disabled = (GameManager.zenny < cost["zenny"] or GameManager.neko_acorns < cost["acorns"])

func _on_buy_global_pressed() -> void:
	if GameManager.upgrade_global_farm():
		show_toast("Global Farm Upgraded to Lv.%d!" % GameManager.farm_global_level)
		refresh_global_modal()

func _on_expeditions_clicked() -> void:
	if drag_distance_accumulated > 12.0 or is_any_modal_open():
		return
	if expedition_panel:
		expedition_panel.open_panel()

func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	if toast_tween and toast_tween.is_valid():
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.0)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)

# ==============================================================================
# CAMERA PANNING & MODALS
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
	active_station_id = ""

func get_min_cam_x() -> float:
	return get_viewport_rect().size.x / (2.0 * camera.zoom.x)

func get_max_cam_x() -> float:
	return max(get_min_cam_x(), farm_width - get_min_cam_x())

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

func pan_to_node(target_btn: Button) -> void:
	if is_any_modal_open(): return
	var target_x: float = clampf(target_btn.position.x + target_btn.size.x * 0.5, get_min_cam_x(), get_max_cam_x())
	if cam_tween and cam_tween.is_valid(): cam_tween.kill()
	cam_tween = create_tween()
	cam_tween.tween_property(camera, "position:x", target_x, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_return_village_pressed() -> void:
	GameManager.sync_farm_production()
	GameManager.save_game()
	get_tree().change_scene_to_file(village_scene_path)
