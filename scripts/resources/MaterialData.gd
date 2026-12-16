class_name MaterialData
extends Resource

enum Rarity { COMMON, UNCOMMON, RARE, APEX_DROP }
enum MaterialCategory { MONSTER_PART, ORE, MUSHROOM, PLANT, HONEY, FISH, BUG, MEAT }

@export var id: String = "mat_dummy_scrap"
@export var material_name: String = "Dummy Scrap"
@export var category: MaterialCategory = MaterialCategory.MONSTER_PART
@export var tier: int = 0
@export_multiline var description: String = "Battered wood and straw left behind by a defeated dummy."
@export var icon: Texture2D
@export var rarity: Rarity = Rarity.COMMON
@export var sell_value: int = 15
