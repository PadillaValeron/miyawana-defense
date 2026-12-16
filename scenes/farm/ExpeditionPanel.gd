class_name ExpeditionPanel
extends Control

signal closed

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose

# View 1: Path Selection (PATH 01 - PATH 05)
@onready var selection_view: VBoxContainer = $Window/Margin/MainVBox/SelectionView
@onready var paths_list: VBoxContainer = $Window/Margin/MainVBox/SelectionView/PathsList
@onready var btn_cancel: Button = $Window/Margin/MainVBox/SelectionView/SelectionFooter/BtnCancel
@onready var btn_reroll: Button = $Window/Margin/MainVBox/SelectionView/SelectionFooter/BtnReroll
@onready var btn_confirm: Button = $Window/Margin/MainVBox/SelectionView/SelectionFooter/BtnConfirm

# View 2: Ongoing Expedition Countdown & Rush
@onready var active_view: VBoxContainer = $Window/Margin/MainVBox/ActiveView
@onready var active_path_title: Label = $Window/Margin/MainVBox/ActiveView/ActivePathTitle
@onready var active_nodes_row: HBoxContainer = $Window/Margin/MainVBox/ActiveView/ActiveNodesRow
@onready var active_timer_label: Label = $Window/Margin/MainVBox/ActiveView/ActiveTimerLabel
@onready var btn_rush: Button = $Window/Margin/MainVBox/ActiveView/ActiveActions/BtnRush
@onready var btn_claim: Button = $Window/Margin/MainVBox/ActiveView/ActiveActions/BtnClaim

# View 3: Rewards Summary
@onready var rewards_view: VBoxContainer = $Window/Margin/MainVBox/RewardsView
@onready var rewards_body: RichTextLabel = $Window/Margin/MainVBox/RewardsView/RewardsBody
@onready var btn_rewards_done: Button = $Window/Margin/MainVBox/RewardsView/BtnRewardsDone

var selected_path_index: int = -1

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	btn_cancel.pressed.connect(close_panel)
	btn_reroll.pressed.connect(_on_reroll_pressed)
	btn_confirm.pressed.connect(_on_confirm_pressed)
	btn_rush.pressed.connect(_on_rush_pressed)
	btn_claim.pressed.connect(_on_claim_pressed)
	btn_rewards_done.pressed.connect(refresh_view)
	refresh_view()

func open_panel() -> void:
	visible = true
	selected_path_index = -1
	refresh_view()

func close_panel() -> void:
	visible = false
	closed.emit()

func _process(_delta: float) -> void:
	if visible and active_view.visible and GameManager.has_active_expedition():
		update_active_timer_ui()

func refresh_view() -> void:
	rewards_view.visible = false
	if GameManager.has_active_expedition():
		selection_view.visible = false
		active_view.visible = true
		build_active_expedition_ui()
	else:
		active_view.visible = false
		selection_view.visible = true
		GameManager.ensure_expedition_paths_exist()
		build_paths_list_ui()

# ==============================================================================
# VIEW 1: PATH SELECTION (MATCHING MOCKUP)
# ==============================================================================

func build_paths_list_ui() -> void:
	for child in paths_list.get_children():
		child.queue_free()
		
	var paths: Array[Dictionary] = GameManager.available_expedition_paths
	if selected_path_index < 0 or selected_path_index >= paths.size():
		selected_path_index = 0
		
	for i in range(paths.size()):
		var p: Dictionary = paths[i]
		var row_panel := create_path_row(i, p)
		paths_list.add_child(row_panel)
		
	btn_reroll.disabled = GameManager.neko_acorns < 1
	btn_confirm.disabled = paths.is_empty()

func create_path_row(idx: int, path_data: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var is_selected: bool = (idx == selected_path_index)
	panel.self_modulate = Color(1.6, 1.5, 0.7) if is_selected else Color(0.85, 0.85, 0.9)
	
	# Overlay an invisible button across the row for clean 1-click selection!
	var click_btn := Button.new()
	click_btn.flat = true
	click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	click_btn.pressed.connect(func():
		selected_path_index = idx
		build_paths_list_ui()
	)
	panel.add_child(click_btn)
	
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)
	
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)
	
	# Path Name + Duration
	var info_vbox := VBoxContainer.new()
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vbox.custom_minimum_size = Vector2(120, 0)
	hbox.add_child(info_vbox)
	
	var name_lbl := Label.new()
	name_lbl.text = path_data.get("name", "PATH")
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.modulate = Color("#fde047") if is_selected else Color.WHITE
	info_vbox.add_child(name_lbl)
	
	var mins: int = int(path_data.get("duration_seconds", 900) / 60)
	var dur_lbl := Label.new()
	dur_lbl.text = "%d min" % mins
	dur_lbl.add_theme_font_size_override("font_size", 12)
	dur_lbl.modulate = Color("#94a3b8")
	info_vbox.add_child(dur_lbl)
	
	# The 5 Nodes connected by "->" arrows!
	var nodes: Array = path_data.get("nodes", [])
	for n_i in range(nodes.size()):
		var node_box := create_node_badge(nodes[n_i])
		hbox.add_child(node_box)
		if n_i < nodes.size() - 1:
			var arrow := Label.new()
			arrow.text = "->"
			arrow.add_theme_font_size_override("font_size", 18)
			arrow.modulate = Color("#64748b")
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(arrow)
			
	return panel

## Builds a square node icon matching the Mockup (Monster node shows REAL monster icon!)
func create_node_badge(node_data: Dictionary) -> PanelContainer:
	var n_type: String = node_data.get("type", "ore")
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(62, 56)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vb)
	
	if n_type == "monster":
		box.self_modulate = Color("#ef4444") # Bright Red Monster encounter border!
		var mon: MonsterData = GameManager.get_monster_data(node_data.get("monster_id", ""))
		if mon:
			var icon_tex: Texture2D = mon.icon_portrait if mon.icon_portrait else mon.texture_idle
			if icon_tex:
				var tr := TextureRect.new()
				tr.texture = icon_tex
				tr.custom_minimum_size = Vector2(38, 34)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				vb.add_child(tr)
			var star_lbl := Label.new()
			star_lbl.text = "%d* HUNT" % mon.threat_level
			star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			star_lbl.add_theme_font_size_override("font_size", 10)
			star_lbl.modulate = Color("#fca5a5")
			star_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(star_lbl)
	else:
		var color_tint: Color = Color.WHITE
		var short_tag: String = "ORE"
		var cat: int = MaterialData.MaterialCategory.ORE
		match n_type:
			"ore":      color_tint = Color("#cbd5e1"); short_tag = "ORE";  cat = MaterialData.MaterialCategory.ORE
			"fish":     color_tint = Color("#38bdf8"); short_tag = "FISH"; cat = MaterialData.MaterialCategory.FISH
			"plant":    color_tint = Color("#4ade80"); short_tag = "HERB"; cat = MaterialData.MaterialCategory.PLANT
			"mushroom": color_tint = Color("#c084fc"); short_tag = "SHRM"; cat = MaterialData.MaterialCategory.MUSHROOM
			"honey":    color_tint = Color("#fbbf24"); short_tag = "HNY";  cat = MaterialData.MaterialCategory.HONEY
			"bug":      color_tint = Color("#a3e635"); short_tag = "BUG";  cat = MaterialData.MaterialCategory.BUG
			"meat":     color_tint = Color("#fb7185"); short_tag = "MEAT"; cat = MaterialData.MaterialCategory.MEAT
		box.self_modulate = color_tint
		
		# If a material of this category has a sprite icon, show it! Otherwise show crisp tag
		var pool: Array[MaterialData] = GameManager.get_materials_by_category(cat)
		var sample_icon: Texture2D = pool[0].icon if (not pool.is_empty() and pool[0].icon) else null
		if sample_icon:
			var tr := TextureRect.new()
			tr.texture = sample_icon
			tr.custom_minimum_size = Vector2(36, 36)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tr)
		else:
			var tag_lbl := Label.new()
			tag_lbl.text = short_tag
			tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag_lbl.add_theme_font_size_override("font_size", 14)
			tag_lbl.modulate = color_tint
			tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tag_lbl)
			
	return box

func _on_reroll_pressed() -> void:
	if GameManager.spend_acorns(1):
		selected_path_index = 0
		GameManager.generate_expedition_paths(5)
		build_paths_list_ui()

func _on_confirm_pressed() -> void:
	var paths: Array[Dictionary] = GameManager.available_expedition_paths
	if selected_path_index >= 0 and selected_path_index < paths.size():
		GameManager.start_expedition(paths[selected_path_index])
		refresh_view()

# ==============================================================================
# VIEW 2: ACTIVE EXPEDITION PROGRESS & RUSH
# ==============================================================================

func build_active_expedition_ui() -> void:
	active_path_title.text = "EXPEDITION ACTIVE: %s" % GameManager.active_expedition.get("name", "")
	
	for child in active_nodes_row.get_children():
		child.queue_free()
		
	var nodes: Array = GameManager.active_expedition.get("nodes", [])
	for n_i in range(nodes.size()):
		active_nodes_row.add_child(create_node_badge(nodes[n_i]))
		if n_i < nodes.size() - 1:
			var arrow := Label.new()
			arrow.text = "->"
			arrow.add_theme_font_size_override("font_size", 20)
			active_nodes_row.add_child(arrow)
			
	update_active_timer_ui()

func update_active_timer_ui() -> void:
	var rem: int = GameManager.get_expedition_remaining_seconds()
	if rem <= 0:
		active_timer_label.text = "EXPEDITION COMPLETE!"
		active_timer_label.modulate = Color("#4ade80")
		btn_rush.visible = false
		btn_claim.visible = true
	else:
		var mins: int = int(rem / 60)
		var secs: int = rem % 60
		active_timer_label.text = "Cats returning in: %02d:%02d" % [mins, secs]
		active_timer_label.modulate = Color("#38bdf8")
		btn_rush.visible = true
		btn_rush.disabled = GameManager.neko_acorns < 1
		btn_claim.visible = false

func _on_rush_pressed() -> void:
	if GameManager.rush_expedition_with_acorns(1, 600): # Shaves off 10 minutes per Acorn!
		update_active_timer_ui()

func _on_claim_pressed() -> void:
	var summary: Dictionary = GameManager.claim_expedition_rewards()
	if summary.is_empty(): return
	
	active_view.visible = false
	rewards_view.visible = true
	
	var txt: String = "[color=#fde047]• +%d Zenny[/color]\n" % summary.get("zenny", 0)
	var acorns_gained: int = summary.get("acorns", 0)
	if acorns_gained > 0:
		txt += "[color=#4ade80]• +%d Bonus Neko Acorns![/color]\n" % acorns_gained
	txt += "\n[b]Materials Gathered:[/b]\n"
	
	var mats: Dictionary = summary.get("materials", {})
	if mats.is_empty():
		txt += "[color=#94a3b8]• Only pocket lint this time![/color]"
	else:
		for mat_id in mats.keys():
			var m_data: MaterialData = GameManager.get_material_data(mat_id)
			var m_name: String = m_data.material_name if m_data else mat_id
			txt += "• %s x%d\n" % [m_name, mats[mat_id]]
			
	rewards_body.text = txt
