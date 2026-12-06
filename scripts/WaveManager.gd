class_name WaveManager
extends Node

enum Phase { SANDBOX, PREP_COUNTDOWN, HORDE_SPAWNING, HORDE_CLEARING, HORDE_TRANSITION, BOSS_PHASE, VICTORY }

signal prep_started(title_text: String, preview_entries: Array[WaveSpawnEntry])
signal prep_tick(seconds_left: int)
signal prep_ended
signal banner_announced(text: String, duration: float)
signal mission_victory

@export var mission_data: MissionData

var current_phase: Phase = Phase.SANDBOX
var current_horde_index: int = 0
var active_horde: HordeData = null

var prep_timer: float = 0.0
var horde_duration_timer: float = 0.0
var spawn_tick_timer: float = 0.0

var arena: CombatArena = null
var active_apex: Monster = null

func start_mission(combat_arena: CombatArena) -> void:
	arena = combat_arena
	if not mission_data:
		current_phase = Phase.SANDBOX
		return
		
	EventBus.boss_roar_summon_requested.connect(_on_boss_roar_summon_requested)
	begin_prep_for_horde(1)

func _physics_process(delta: float) -> void:
	if not arena or current_phase == Phase.SANDBOX or current_phase == Phase.VICTORY or current_phase == Phase.HORDE_TRANSITION:
		return
	if arena.ui_state == CombatArena.UIState.GAME_OVER:
		return
		
	match current_phase:
		Phase.PREP_COUNTDOWN:
			prep_timer -= delta
			prep_tick.emit(ceili(max(0.0, prep_timer)))
			if prep_timer <= 0.0:
				start_current_horde()
				
		Phase.HORDE_SPAWNING:
			horde_duration_timer -= delta
			spawn_tick_timer -= delta
			
			if spawn_tick_timer <= 0.0 and active_horde:
				spawn_tick_timer = active_horde.spawn_interval
				spawn_weighted_from_pool(active_horde.spawn_pool)
				
			if horde_duration_timer <= 0.0:
				current_phase = Phase.HORDE_CLEARING
				
		Phase.HORDE_CLEARING:
			if get_alive_monster_count() == 0:
				on_horde_cleared()

func get_alive_monster_count() -> int:
	return get_tree().get_nodes_in_group("monsters").size()

func skip_prep() -> void:
	if current_phase == Phase.PREP_COUNTDOWN:
		prep_timer = 0.0
		start_current_horde()

# ==============================================================================
# HORDE PROGRESSION & ANNOUNCEMENTS
# ==============================================================================

func begin_prep_for_horde(horde_num: int) -> void:
	current_horde_index = horde_num
	current_phase = Phase.PREP_COUNTDOWN
	prep_timer = mission_data.prep_countdown_seconds
	
	var title: String = "Next horde incoming!"
	var preview_list: Array[WaveSpawnEntry] = []
	
	match horde_num:
		1:
			active_horde = mission_data.horde_1
			if active_horde: preview_list = active_horde.spawn_pool
		2:
			active_horde = mission_data.horde_2
			if active_horde: preview_list = active_horde.spawn_pool
		3:
			title = "Final horde incoming!"
			active_horde = mission_data.horde_3_prelude
			if active_horde: preview_list = active_horde.spawn_pool.duplicate()
			if mission_data.apex_boss_data:
				var apex_preview := WaveSpawnEntry.new()
				apex_preview.monster_data = mission_data.apex_boss_data
				apex_preview.role = Monster.Role.APEX
				preview_list.append(apex_preview)
				
	prep_started.emit(title, preview_list)
	prep_tick.emit(ceili(prep_timer))

func start_current_horde() -> void:
	if current_phase != Phase.PREP_COUNTDOWN:
		return
		
	prep_ended.emit()
	
	if not active_horde:
		if current_horde_index < 3:
			begin_prep_for_horde(current_horde_index + 1)
		else:
			spawn_apex_boss_phase()
		return
		
	current_phase = Phase.HORDE_SPAWNING
	arena.max_active_monsters = active_horde.max_simultaneous
	horde_duration_timer = active_horde.spawn_duration
	spawn_tick_timer = active_horde.spawn_interval
	
	for i in range(active_horde.initial_spawn_count):
		spawn_weighted_from_pool(active_horde.spawn_pool)

func on_horde_cleared() -> void:
	if current_phase != Phase.HORDE_CLEARING:
		return
	# CRITICAL LOCK: Prevent re-running every frame while waiting 2.2s!
	current_phase = Phase.HORDE_TRANSITION
	
	match current_horde_index:
		1:
			banner_announced.emit("FIRST HORDE REPELLED!", 2.2)
			await get_tree().create_timer(2.2).timeout
			if is_instance_valid(arena) and arena.ui_state != CombatArena.UIState.GAME_OVER:
				begin_prep_for_horde(2)
		2:
			banner_announced.emit("SECOND HORDE REPELLED!", 2.2)
			await get_tree().create_timer(2.2).timeout
			if is_instance_valid(arena) and arena.ui_state != CombatArena.UIState.GAME_OVER:
				begin_prep_for_horde(3)
		3:
			spawn_apex_boss_phase()

# ==============================================================================
# PHASE 3 SPECIAL: APEX BOSS & ROAR REINFORCEMENTS (MAX 3 MONSTERS)
# ==============================================================================

func spawn_apex_boss_phase() -> void:
	current_phase = Phase.BOSS_PHASE
	arena.max_active_monsters = 3
	
	banner_announced.emit("WARNING: APEX APPROACHING!", 2.0)
	await get_tree().create_timer(1.8).timeout
	
	if not is_instance_valid(arena) or arena.ui_state == CombatArena.UIState.GAME_OVER:
		return
		
	if mission_data.apex_boss_data:
		active_apex = arena.spawn_monster(mission_data.apex_boss_data, Monster.Role.APEX, true)
		if is_instance_valid(active_apex):
			active_apex.died.connect(_on_apex_died)

func _on_boss_roar_summon_requested(_boss: Node2D, count: int) -> void:
	if current_phase != Phase.BOSS_PHASE or mission_data.apex_summon_pool.is_empty():
		return
		
	var current_count: int = get_alive_monster_count()
	var slots_free: int = max(0, 3 - current_count)
	var to_spawn: int = min(count, slots_free)
	
	for i in range(to_spawn):
		var entry: WaveSpawnEntry = mission_data.apex_summon_pool[i % mission_data.apex_summon_pool.size()]
		if entry and entry.monster_data:
			arena.spawn_monster(entry.monster_data, entry.role, true)

func _on_apex_died(boss: Monster) -> void:
	if current_phase == Phase.VICTORY:
		return
	current_phase = Phase.VICTORY
	
	# Auto-slay any remaining summoned minions cleanly
	for m in get_tree().get_nodes_in_group("monsters"):
		if m is Monster and is_instance_valid(m) and m != boss:
			m.die()
			
	if is_instance_valid(arena):
		await arena.play_boss_victory_cinematic(boss)
		
	mission_victory.emit()

# ==============================================================================
# WEIGHTED RANDOM SPAWNER
# ==============================================================================

func spawn_weighted_from_pool(pool: Array[WaveSpawnEntry], bypass_limit: bool = false) -> void:
	if pool.is_empty():
		return
		
	var total_weight: float = 0.0
	for entry in pool:
		if entry and entry.monster_data:
			total_weight += max(0.01, entry.spawn_weight)
			
	if total_weight <= 0.0:
		return
		
	var roll: float = randf() * total_weight
	var cumulative: float = 0.0
	for entry in pool:
		if entry and entry.monster_data:
			cumulative += max(0.01, entry.spawn_weight)
			if roll <= cumulative:
				arena.spawn_monster(entry.monster_data, entry.role, bypass_limit)
				return
