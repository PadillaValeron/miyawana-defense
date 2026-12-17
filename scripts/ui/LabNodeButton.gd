class_name LabNodeButton
extends Button

signal node_selected(btn: LabNodeButton)

@export var node_data: LabNodeData

@onready var node_icon: TextureRect = $NodeIcon

func _ready() -> void:
	pressed.connect(func(): node_selected.emit(self))
	refresh_visual_state()

func refresh_visual_state() -> void:
	if not node_data:
		text = "?"
		return
		
	# Bigger visually if Major Keystone node!
	var target_size: Vector2 = Vector2(88, 88) if node_data.is_major_node else Vector2(64, 64)
	custom_minimum_size = target_size
	size = target_size
	
	if node_data.icon:
		node_icon.visible = true
		node_icon.texture = node_data.icon
		text = ""
	else:
		node_icon.visible = false
		text = node_data.node_name.left(6)
		
	# Color coding by Unlock State
	if GameManager.is_lab_node_unlocked(node_data.id):
		modulate = Color("#fbbf24") if node_data.is_major_node else Color("#38bdf8") # Gold / Cyan unlocked!
	elif GameManager.can_research_lab_node(node_data):
		modulate = Color("#4ade80") # Bright Green: Ready to research!
	elif GameManager.are_lab_prerequisites_met(node_data):
		modulate = Color("#e2e8f0") # White: Prerequisites met, need mats/zenny
	else:
		modulate = Color("#475569") # Dark Grey: Locked behind parent node!
