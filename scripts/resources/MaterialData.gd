class_name MaterialData
extends Resource

enum Rarity { COMMON, UNCOMMON, RARE, APEX_DROP }

@export var id: String = "mat_dummy_scrap"
@export var material_name: String = "Dummy Scrap"
@export_multiline var description: String = "Battered wood and straw left behind by a defeated dummy."
@export var icon: Texture2D
@export var rarity: Rarity = Rarity.COMMON
@export var sell_value: int = 15
