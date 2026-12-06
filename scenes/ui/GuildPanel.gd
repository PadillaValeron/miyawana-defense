class_name GuildPanel
extends Control

signal closed
signal quest_accepted(mission: MissionData)

@export var monster_card_scene: PackedScene

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var quest_list_vbox: VBoxContainer = $Window/Margin/MainVBox/ContentSplit/QuestListScroll/QuestListVBox

# Left Card references
@onready var quest_name_label: Label = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/CardTopBar/QuestNameLabel
@onready var btn_prev_page: Button = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/CardTopBar/PageNav/BtnPrevPage
@onready var page_indicator: Label = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/CardTopBar/PageNav/PageIndicator
@onready var btn_next_page: Button = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/CardTopBar/PageNav/BtnNextPage
@onready var stars_label: Label = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/StarsLabel

# The 3 Pages (MHGU Style!)
@onready var page_waves: VBoxContainer = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageWaves
@onready var rampage_row: HBoxContainer = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageWaves/RampageRow
@onready var page_rewards: RichTextLabel = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageRewards
@onready var page_client: VBoxContainer = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageClient
@onready var client_name_label: Label = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageClient/ClientNameLabel
@onready var client_request_body: RichTextLabel = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/PagesContainer/PageClient/ClientRequestBody

@onready var btn_accept_quest: Button = $Window/Margin/MainVBox/ContentSplit/QuestCardPanel/CardMargin/CardVBox/BtnAcceptQuest

var selected_mission: MissionData = null
var current_page: int = 0 # 0 = Waves (Rampage), 1 = Rewards, 2 = Client Request

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	btn_prev_page.pressed.connect(func(): change_page(-1))
	btn_next_page.pressed.connect(func(): change_page(1))
	btn_accept_quest.pressed.connect(_on_accept_quest_pressed)
	
	populate_quest_list()
	if GameManager.mission_catalog.size() > 0:
		select_mission(GameManager.mission_catalog[0])
	else:
		clear_card()

func open_panel() -> void:
	visible = true
	populate_quest_list()
	if selected_mission:
		select_mission(selected_mission)
	elif GameManager.mission_catalog.size() > 0:
		select_mission(GameManager.mission_catalog[0])

func close_panel() -> void:
	visible = false
	closed.emit()

func clear_card() -> void:
	selected_mission = null
	quest_name_label.text = "No Quests Available"
	stars_label.text = ""
	btn_accept_quest.disabled = true
	update_page_visibility()

# ==============================================================================
# QUEST LIST (RIGHT SIDE)
# ==============================================================================

func populate_quest_list() -> void:
	for child in quest_list_vbox.get_children():
		child.queue_free()
		
	for m in GameManager.mission_catalog:
		if not m: continue
		var is_cleared: bool = GameManager.is_mission_completed(m.id)
		var status_badge: String = "[CLEAR]" if is_cleared else "[NEW!]"
		var stars_str: String = "*".repeat(m.difficulty_stars)
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 52)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = " %s  %s  (%s)" % [status_badge, m.mission_name, stars_str]
		btn.modulate = Color("#4ade80") if is_cleared else Color("#fde047")
		
		btn.pressed.connect(func(): select_mission(m))
		quest_list_vbox.add_child(btn)

func select_mission(mission: MissionData) -> void:
	selected_mission = mission
	quest_name_label.text = mission.mission_name
	stars_label.text = "Difficulty: " + "* ".repeat(mission.difficulty_stars)
	btn_accept_quest.disabled = false
	
	# Build all 3 pages cleanly for this mission!
	build_rampage_waves_page(mission)
	build_rewards_page(mission)
	build_client_page(mission)
	
	current_page = 0
	update_page_visibility()

# ==============================================================================
# 3-PAGE CARD FLIPPING (1: RAMPAGE WAVES | 2: REWARDS | 3: CLIENT LORE)
# ==============================================================================

func change_page(delta: int) -> void:
	current_page = wrapi(current_page + delta, 0, 3)
	update_page_visibility()

func update_page_visibility() -> void:
	page_indicator.text = "%d / 3" % (current_page + 1)
	page_waves.visible = (current_page == 0)
	page_rewards.visible = (current_page == 1)
	page_client.visible = (current_page == 2)

## Page 1: MH Rise Rampage-style 3-Horde Flowchart!
func build_rampage_waves_page(m: MissionData) -> void:
	for child in rampage_row.get_children():
		child.queue_free()
		
	var empty_summons: Array[WaveSpawnEntry] = []
	
	var horde_columns: Array[Dictionary] = [
		{ "label": "HORDE 1", "horde": m.horde_1, "apex": null, "summons": empty_summons },
		{ "label": "HORDE 2", "horde": m.horde_2, "apex": null, "summons": empty_summons },
		{ "label": "HORDE 3 (APEX)", "horde": m.horde_3_prelude, "apex": m.apex_boss_data, "summons": m.apex_summon_pool }
	]
	
	for idx in range(horde_columns.size()):
		var col_data: Dictionary = horde_columns[idx]
		create_rampage_horde_box(
			col_data["label"],
			col_data["horde"],
			col_data["apex"],
			col_data["summons"]
		)
		
		if idx < horde_columns.size() - 1:
			var arrow := Label.new()
			arrow.text = "->"
			arrow.add_theme_font_size_override("font_size", 24)
			arrow.modulate = Color("#ef4444")
			rampage_row.add_child(arrow)

func create_rampage_horde_box(title: String, horde: HordeData, apex_data: MonsterData, summon_pool: Array[WaveSpawnEntry]) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# CRITICAL: Add panel to SceneTree IMMEDIATELY so children's @onready vars initialize!
	rampage_row.add_child(panel)
	
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	
	var hdr := Label.new()
	hdr.text = title
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.modulate = Color("#c084fc") if apex_data != null else Color("#f8fafc")
	vbox.add_child(hdr)
	
	if apex_data and monster_card_scene:
		var apex_card: MonsterCard = monster_card_scene.instantiate()
		apex_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(apex_card)
		apex_card.setup_preview(apex_data, Monster.Role.APEX)
		
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	vbox.add_child(flow)
	
	var added_keys: Array[String] = []
	if horde and monster_card_scene:
		for entry in horde.spawn_pool:
			if entry and entry.monster_data:
				var key := "%s_%d" % [entry.monster_data.id, entry.role]
				if not added_keys.has(key):
					added_keys.append(key)
					var c: MonsterCard = monster_card_scene.instantiate()
					flow.add_child(c)
					c.setup_preview(entry.monster_data, entry.role)
					c.scale = Vector2(0.75, 0.75)
					c.custom_minimum_size = Vector2(54, 54)
					
	if monster_card_scene:
		for entry in summon_pool:
			if entry and entry.monster_data:
				var key := "%s_%d" % [entry.monster_data.id, entry.role]
				if not added_keys.has(key):
					added_keys.append(key)
					var c: MonsterCard = monster_card_scene.instantiate()
					flow.add_child(c)
					c.setup_preview(entry.monster_data, entry.role)
					c.scale = Vector2(0.75, 0.75)
					c.custom_minimum_size = Vector2(54, 54)
					
	if horde:
		var info := Label.new()
		info.text = "Duration: %.0fs | Max: %d" % [horde.spawn_duration, 3 if apex_data else horde.max_simultaneous]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 11)
		info.modulate = Color("#94a3b8")
		vbox.add_child(info)
## Page 2: Mission Completion Rewards (Strictly separate from Monster drops!)
func build_rewards_page(m: MissionData) -> void:
	var txt: String = "[b]COMPLETION REWARDS[/b]\n"
	txt += "[color=#94a3b8][i](Granted upon clearing the Quest. Monster parts looted during battle go straight to your chest separately!)[/i][/color]\n\n"
	txt += "[color=#fde047]• Quest Reward: %d Zenny[/color]\n" % m.reward_zenny
	txt += "[color=#4ade80]• Guild Bonus: %d Neko Acorns[/color]\n\n" % m.reward_acorns
	
	txt += "[b]Guaranteed Bonus Materials:[/b]\n"
	if m.reward_materials.is_empty():
		txt += "[color=#94a3b8]• None (Rely on monster drops!)[/color]\n"
	else:
		for mat_id in m.reward_materials.keys():
			var amt: int = int(m.reward_materials[mat_id])
			var mat_data: MaterialData = GameManager.get_material_data(mat_id)
			var mat_name: String = mat_data.material_name if mat_data else mat_id
			txt += "• %s x%d\n" % [mat_name, amt]
			
	page_rewards.text = txt

## Page 3: Classic Monster Hunter Comedic Client Request!
func build_client_page(m: MissionData) -> void:
	client_name_label.text = "Client: %s" % m.client_name
	client_request_body.text = "[i]\"%s\"[/i]" % m.client_request_text

func _on_accept_quest_pressed() -> void:
	if not selected_mission:
		return
	GameManager.selected_mission = selected_mission
	visible = false
	quest_accepted.emit(selected_mission)
