class_name LabNodeData
extends Resource

enum EffectType {
	PERM_STATS,       # Permanent HP / ATK / DEF to all hunters
	LUCKY_MEAL_RATE,  # Increases Kitchen Lucky Meal proc chance!
	FARM_SPEED,       # Increases Farm production speed!
	FARM_TIER_UNLOCK, # Unlocks higher Tier materials in Farm & Expeditions!
	UNLOCK_GADGET,    # Unlocks a Lab Active Skill ID (Part 2)
	UNLOCK_STRUCTURE  # Unlocks a Defensive Structure ID (Part 2)
}

@export_group("Identity & Tree Visuals")
@export var id: String = "lab_root"
@export var node_name: String = "Bakaneko Research Grant"
@export_multiline var description: String = "Permanently increases all Hunters' base stats."
@export var icon: Texture2D
## If true, renders larger with an ornate golden frame (for major milestones!)
@export var is_major_node: bool = false
## Drag parent LabNodeData(s) required before this node can be researched!
@export var prerequisites: Array[LabNodeData] = []

@export_group("Research Cost")
@export var zenny_cost: int = 100
@export var required_materials: Dictionary = {} # e.g. {"mat_iron_ore": 3}

@export_group("Effect Configuration")
@export var effect_type: EffectType = EffectType.PERM_STATS
## Generic numeric value: e.g. 0.10 for +10% Lucky Meal / +20% Farm Speed, or Tier number (1, 2)
@export var effect_value: float = 0.0
## Used if effect_type == PERM_STATS
@export var perm_hp: float = 0.0
@export var perm_atk: float = 0.0
@export var perm_def: float = 0.0
## Used if effect_type == UNLOCK_GADGET or UNLOCK_STRUCTURE
@export var unlock_target_id: String = ""
