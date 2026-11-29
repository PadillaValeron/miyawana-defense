class_name HordeData
extends Resource

@export var horde_title: String = "FIRST HORDE"
## How long monsters keep spawning in this horde (seconds)
@export var spawn_duration: float = 35.0
## Seconds between each monster spawn
@export var spawn_interval: float = 5.5
## How many monsters spawn right at second 0 so action starts immediately
@export var initial_spawn_count: int = 2
@export var max_simultaneous: int = 6
@export var spawn_pool: Array[WaveSpawnEntry] = []
