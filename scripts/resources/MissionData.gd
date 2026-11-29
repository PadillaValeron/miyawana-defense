class_name MissionData
extends Resource

@export var mission_name: String = "Outskirts Defense"
@export var prep_countdown_seconds: float = 15.0

@export_group("Horde 1 & 2")
@export var horde_1: HordeData
@export var horde_2: HordeData

@export_group("Horde 3 (Prelude + Apex Boss)")
## Shorter warm-up horde right before the Apex Boss arrives
@export var horde_3_prelude: HordeData
@export var apex_boss_data: MonsterData
## Minions the Apex can summon (max 2 at a time) whenever it ROARS!
@export var apex_summon_pool: Array[WaveSpawnEntry] = []
