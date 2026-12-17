class_name LabPanel
extends Control

signal closed

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var zenny_label: Label = $Window/Margin/MainVBox/Header/ZennyLabel
@onready var tab_tree: Button = $Window/Margin/MainVBox/TabBar/TabTree
@onready var tab_gadgets: Button = $Window/Margin/MainVBox/TabBar/TabGadgets
@onready var tab_structures: Button = $Window/Margin/MainVBox/TabBar/TabStructures

@onready var tree_view: HBoxContainer = $Window/Margin/MainVBox/TreeView
@onready var lines_layer: LabTreeLines = $Window/Margin/MainVBox/TreeView/TreeScroll/TreeCanvas/LinesLayer
@onready var nodes_layer: Control = $Window/Margin/MainVBox/TreeView/TreeScroll/TreeCanvas/NodesLayer

@onready var node_icon: TextureRect = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/NodeIcon
@onready var node_title: Label = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/NodeTitle
@onready var node_tag: Label = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/NodeTag
@onready var node_desc: RichTextLabel = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/NodeDesc
@onready var node_recipe: RichTextLabel = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/NodeRecipe
@onready var btn_research: Button = $Window/Margin/MainVBox/TreeView/InspectorPanel/InspMargin/InspVBox/BtnResearch

@onready var gadgets_view: Control = $Window/Margin/MainVBox/GadgetsView
@onready var structures_view: Control = $Window/Margin/MainVBox/StructuresView

var selected_button: LabNodeButton = null
var tree_buttons: Array[LabNodeButton] = []

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	tab_tree.pressed.connect(func(): switch_tab(0))
	tab_gadgets.pressed.connect(func(): switch_tab(1))
	tab_structures.pressed.connect(func(): switch_tab(2))
	btn_research.pressed.connect(_on_research_pressed)
	
	# Discover and wire all LabNodeButtons placed visually inside NodesLayer
	tree_buttons.clear()
	for child in nodes_layer.get_children():
		if child is LabNodeButton:
			tree_buttons.append(child)
			child.node_selected.connect(_on_tree_node_selected)
			
	switch_tab(0)

func open_panel() -> void:
	visible = true
	switch_tab(0)

func close_panel() -> void:
	visible = false
	closed.emit()

func switch_tab(idx: int) -> void:
	tree_view.visible = (idx == 0)
	gadgets_view.visible = (idx == 1)
	structures_view.visible = (idx == 2)
	
	tab_tree.modulate       = Color("#fde047") if idx == 0 else Color.WHITE
	tab_gadgets.modulate    = Color("#fde047") if idx == 1 else Color.WHITE
	tab_structures.modulate = Color("#fde047") if idx == 2 else Color.WHITE
	
	zenny_label.text = "Zenny: %d" % GameManager.zenny
	if idx == 0:
		refresh_tree_state()

func refresh_tree_state() -> void:
	zenny_label.text = "Zenny: %d" % GameManager.zenny
	for btn in tree_buttons:
		btn.refresh_visual_state()
		
	# Wait 1 layout frame cleanly so button positions/sizes are finalized before drawing lines!
	rebuild_tree_lines.call_deferred()
	
	if selected_button:
		show_node_details(selected_button.node_data)
	elif not tree_buttons.is_empty() and tree_buttons[0].node_data:
		selected_button = tree_buttons[0]
		show_node_details(selected_button.node_data)
	else:
		clear_details()

## Automatically draws clean Obelisk-Miner-style orthogonal elbow pipes between parents and children!
func rebuild_tree_lines() -> void:
	var btn_by_id: Dictionary = {}
	for btn in tree_buttons:
		if btn.node_data and btn.node_data.id != "":
			btn_by_id[btn.node_data.id] = btn
			
	var conns: Array[Dictionary] = []
	for child_btn in tree_buttons:
		var nd: LabNodeData = child_btn.node_data
		if not nd: continue
		
		var child_unlocked: bool = GameManager.is_lab_node_unlocked(nd.id)
		var end_pt: Vector2 = child_btn.position + (child_btn.custom_minimum_size * 0.5)
		
		for prereq in nd.prerequisites:
			if prereq and btn_by_id.has(prereq.id):
				var parent_btn: LabNodeButton = btn_by_id[prereq.id]
				var parent_unlocked: bool = GameManager.is_lab_node_unlocked(prereq.id)
				var start_pt: Vector2 = parent_btn.position + (parent_btn.custom_minimum_size * 0.5)
				
				# Color code wire by unlock state
				var wire_color: Color = Color("#334155") # Dark locked
				if parent_unlocked and child_unlocked:
					wire_color = Color("#fbbf24") # Bright Gold completed path!
				elif parent_unlocked:
					wire_color = Color("#e2e8f0") # Bright White available path!
					
				# Orthogonal right-angle elbow path
				var mid_y: float = (start_pt.y + end_pt.y) * 0.5
				var pts := PackedVector2Array([
					start_pt,
					Vector2(start_pt.x, mid_y),
					Vector2(end_pt.x, mid_y),
					end_pt
				])
				conns.append({ "points": pts, "color": wire_color })
				
	lines_layer.set_connections(conns)

func clear_details() -> void:
	node_icon.visible = false
	node_title.text = "Select a Tech Node"
	node_tag.text = ""
	node_desc.text = "Scroll down to preview future breakthroughs and click any node to inspect!"
	node_recipe.text = ""
	btn_research.disabled = true
	btn_research.text = "SELECT NODE"

func _on_tree_node_selected(btn: LabNodeButton) -> void:
	selected_button = btn
	show_node_details(btn.node_data)

func show_node_details(nd: LabNodeData) -> void:
	if not nd:
		clear_details()
		return
		
	node_icon.visible = (nd.icon != null)
	node_icon.texture = nd.icon
	node_title.text = nd.node_name
	
	var is_unlocked: bool = GameManager.is_lab_node_unlocked(nd.id)
	var prereqs_met: bool = GameManager.are_lab_prerequisites_met(nd)
	
	if is_unlocked:
		node_tag.text = "[RESEARCHED]"
		node_tag.modulate = Color("#38bdf8")
	elif nd.is_major_node:
		node_tag.text = "[MAJOR KEYSTONE BREAKTHROUGH]"
		node_tag.modulate = Color("#fbbf24")
	else:
		node_tag.text = "[PASSIVE RESEARCH]"
		node_tag.modulate = Color("#94a3b8")
		
	node_desc.text = nd.description
	
	# Cost & Prerequisites display
	if is_unlocked:
		node_recipe.text = "[color=#38bdf8][b]Bonus permanently active across your Guild![/b][/color]"
		btn_research.disabled = true
		btn_research.text = "ALREADY RESEARCHED"
	else:
		var rec_text: String = ""
		if not prereqs_met:
			var req_names: Array[String] = []
			for p in nd.prerequisites:
				if p and not GameManager.is_lab_node_unlocked(p.id):
					req_names.append(p.node_name)
			rec_text += "[color=#f87171][b]Requires:[/b] %s[/color]\n\n" % ", ".join(req_names)
			
		var z_col: String = "#4ade80" if GameManager.zenny >= nd.zenny_cost else "#ef4444"
		rec_text += "[b]RESEARCH COST:[/b]\n[color=%s]• Zenny: %d / %d[/color]\n" % [z_col, GameManager.zenny, nd.zenny_cost]
		
		for mat_id in nd.required_materials.keys():
			var req: int = int(nd.required_materials[mat_id])
			var owned: int = GameManager.get_material_count(mat_id)
			var m_data: MaterialData = GameManager.get_material_data(mat_id)
			var m_name: String = m_data.material_name if m_data else mat_id
			var m_col: String = "#4ade80" if owned >= req else "#ef4444"
			rec_text += "[color=%s]• %s: %d / %d[/color]\n" % [m_col, m_name, owned, req]
			
		node_recipe.text = rec_text
		var can_buy: bool = GameManager.can_research_lab_node(nd)
		btn_research.disabled = not can_buy
		if not prereqs_met:
			btn_research.text = "LOCKED (PREREQ)"
		elif can_buy:
			btn_research.text = "RESEARCH!"
		else:
			btn_research.text = "NEED MATERIALS"

func _on_research_pressed() -> void:
	if not selected_button or not selected_button.node_data:
		return
	if GameManager.research_lab_node(selected_button.node_data):
		# Satisfying flash on unlock!
		var pop := create_tween()
		selected_button.scale = Vector2(1.25, 1.25)
		pop.tween_property(selected_button, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		refresh_tree_state()
