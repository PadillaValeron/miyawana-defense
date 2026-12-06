class_name DropEntry
extends Resource

@export var material: MaterialData
@export_range(0.0, 1.0) var drop_chance: float = 0.75
@export var min_amount: int = 1
@export var max_amount: int = 2
## If true, only drops when this monster spawns with the APEX role!
@export var apex_only: bool = false
