class_name MissionData
extends Resource

@export_group("Quest Identity & Client")
@export var id: String = "mission_01"
@export var mission_name: String = "Straw Uprising at Dawn"
@export_range(1, 5) var difficulty_stars: int = 1
@export var client_name: String = "Anxious Guild Receptionist"
@export_multiline var client_request_text: String = "Someone forgot to tie down the training dummies last night and now they are marching toward the gate! Please whack them back into pieces before lunch. (P.S. Look out for the angry big one!)"

@export_group("Completion Rewards (Separate from Monster Drops)")
@export var reward_zenny: int = 300
@export var reward_acorns: int = 5
## Guaranteed bonus materials upon clearing the mission: { "mat_id": amount }
@export var reward_materials: Dictionary = {}

@export_group("Horde Configuration")
@export var prep_countdown_seconds: float = 15.0
@export var horde_1: HordeData
@export var horde_2: HordeData
@export var horde_3_prelude: HordeData
@export var apex_boss_data: MonsterData
@export var apex_summon_pool: Array[WaveSpawnEntry] = []
