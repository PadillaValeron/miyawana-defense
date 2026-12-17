extends Node

signal zenny_changed(new_amount: int)
signal acorns_changed(new_amount: int)
signal materials_changed
signal roster_changed
signal weapons_changed
signal farm_updated

const SAVE_PATH: String = "user://savegame.json"

@export_group("Game Catalogs")
@export var hunter_catalog: Array[HunterData] = []
@export var weapon_catalog: Array[WeaponData] = []
@export var material_catalog: Array[MaterialData] = []
@export var monster_catalog: Array[MonsterData] = []
@export var mission_catalog: Array[MissionData] = []
@export var banner_catalog: Array[GachaBannerData] = []
@export var meal_catalog: Array[MealData] = []
## Fallback dish cooked when mixing 2 ingredients without a defined recipe!
@export var fallback_bad_meal: MealData
@export var lab_node_catalog: Array[LabNodeData] = []

var hunters_by_id: Dictionary = {}
var weapons_by_id: Dictionary = {}
var materials_by_id: Dictionary = {}
var monsters_by_id: Dictionary = {}
var missions_by_id: Dictionary = {}
var meals_by_id: Dictionary = {}
var lab_nodes_by_id: Dictionary = {}

# ==============================================================================
# PLAYER SAVE STATE
# ==============================================================================
var zenny: int = 500
var neko_acorns: int = 10
var materials_inventory: Dictionary = {}
var unlocked_hunters: Dictionary = {}

var owned_weapon_instances: Array[Dictionary] = []
var next_weapon_uid_counter: int = 1
var equipped_weapons: Dictionary = {}

var active_squad_ids: Array[String] = []
var completed_missions: Array[String] = []
var last_save_timestamp: int = 0
var selected_mission: MissionData = null

# Kitchen & Permanent Micro-Buffs State
var discovered_meals: Array[String] = []
var active_meal_id: String = ""
var active_meal_is_lucky: bool = false
var lab_lucky_meal_bonus: float = 0.0 # Future Laboratory upgrade!

var perm_bonus_hp: float = 0.0
var perm_bonus_atk: float = 0.0
var perm_bonus_def: float = 0.0

# Laboratory Tech Tree, Gadgets & Structures State
var unlocked_lab_nodes: Array[String] = []
var lab_farm_speed_bonus: float = 0.0
var farm_unlocked_tier: int = 0
var unlocked_gadgets: Array[String] = []
var unlocked_structures: Array[String] = []

# ==============================================================================
# KITCHEN & COOKING SYSTEM
# ==============================================================================

func is_edible_category(cat: int) -> bool:
	return (
		cat == MaterialData.MaterialCategory.MUSHROOM or
		cat == MaterialData.MaterialCategory.PLANT or
		cat == MaterialData.MaterialCategory.HONEY or
		cat == MaterialData.MaterialCategory.FISH or
		cat == MaterialData.MaterialCategory.BUG or
		cat == MaterialData.MaterialCategory.MEAT
	)

func get_lucky_meal_chance() -> float:
	return clampf(0.15 + lab_lucky_meal_bonus, 0.0, 0.95)

func find_meal_recipe(mat_a_id: String, mat_b_id: String) -> MealData:
	for meal in meal_catalog:
		if meal and meal.matches_ingredients(mat_a_id, mat_b_id):
			return meal
	return fallback_bad_meal

func cook_meal(mat_a_id: String, mat_b_id: String) -> Dictionary:
	# 1. Verify player has enough ingredients (if same ID twice, needs >= 2!)
	if mat_a_id == mat_b_id:
		if get_material_count(mat_a_id) < 2: return {}
		consume_recipe(0, { mat_a_id: 2 })
	else:
		if get_material_count(mat_a_id) < 1 or get_material_count(mat_b_id) < 1: return {}
		consume_recipe(0, { mat_a_id: 1, mat_b_id: 1 })
		
	var meal: MealData = find_meal_recipe(mat_a_id, mat_b_id)
	if not meal:
		return {}
		
	# 2. Roll Lucky Meal (only for valid non-bad dishes!)
	var is_lucky: bool = false
	if not meal.is_bad_dish and randf() <= get_lucky_meal_chance():
		is_lucky = true
		
	active_meal_id = meal.id
	active_meal_is_lucky = is_lucky
	
	# 3. Check First-Time Discovery for Permanent Micro-Buff!
	var is_new_discovery: bool = false
	if not discovered_meals.has(meal.id):
		discovered_meals.append(meal.id)
		perm_bonus_hp += meal.perm_hp_flat
		perm_bonus_atk += meal.perm_atk_flat
		perm_bonus_def += meal.perm_def_flat
		is_new_discovery = true
		
	save_game()
	return { "meal": meal, "is_lucky": is_lucky, "is_new_discovery": is_new_discovery }

func clear_active_meal() -> void:
	active_meal_id = ""
	active_meal_is_lucky = false

# ==============================================================================
# BAKANEKO FARM & EXPEDITIONS STATE
# ==============================================================================
const FARM_STATIONS_CONFIG: Dictionary = {
	"zenny_mill": { "name": "Bakaneko Coin Mill", "base_rate_min": 18.0, "base_cap": 200, "category": -1 },
	"mine":       { "name": "Quarry Mine",        "base_rate_min": 0.8,  "base_cap": 10,  "category": MaterialData.MaterialCategory.ORE },
	"mushrooms":  { "name": "Mushroom Logs",      "base_rate_min": 0.9,  "base_cap": 10,  "category": MaterialData.MaterialCategory.MUSHROOM },
	"plants":     { "name": "Herb Garden",        "base_rate_min": 0.9,  "base_cap": 10,  "category": MaterialData.MaterialCategory.PLANT },
	"honey":      { "name": "Bakaneko Apiary",    "base_rate_min": 0.7,  "base_cap": 8,   "category": MaterialData.MaterialCategory.HONEY },
	"fishing":    { "name": "Fishing Pier",       "base_rate_min": 0.75, "base_cap": 8,   "category": MaterialData.MaterialCategory.FISH },
	"bugs":       { "name": "Bug Catcher Box",    "base_rate_min": 0.75, "base_cap": 8,   "category": MaterialData.MaterialCategory.BUG },
	"meat":       { "name": "Bakaneko Ranch",     "base_rate_min": 0.65, "base_cap": 8,   "category": MaterialData.MaterialCategory.MEAT }
}

var farm_global_level: int = 1
var farm_station_levels: Dictionary = {
	"zenny_mill": 1, "mine": 1, "mushrooms": 1, "plants": 1, "honey": 1, "fishing": 1, "bugs": 1, "meat": 1
}
var farm_station_stored: Dictionary = {
	"zenny_mill": 0.0, "mine": 0.0, "mushrooms": 0.0, "plants": 0.0, "honey": 0.0, "fishing": 0.0, "bugs": 0.0, "meat": 0.0
}
var farm_last_tick_timestamp: int = 0

## Expeditions state
var available_expedition_paths: Array[Dictionary] = []
var active_expedition: Dictionary = {}

func _ready() -> void:
	build_catalog_indexes()
	load_game()

func build_catalog_indexes() -> void:
	hunters_by_id.clear()
	for h in hunter_catalog:
		if h and h.id != "": hunters_by_id[h.id] = h
	weapons_by_id.clear()
	for w in weapon_catalog:
		if w and w.id != "": weapons_by_id[w.id] = w
	materials_by_id.clear()
	for m in material_catalog:
		if m and m.id != "": materials_by_id[m.id] = m
	monsters_by_id.clear()
	for mon in monster_catalog:
		if mon and mon.id != "": monsters_by_id[mon.id] = mon
	missions_by_id.clear()
	for miss in mission_catalog:
		if miss and miss.id != "": missions_by_id[miss.id] = miss
	meals_by_id.clear()
	for meal in meal_catalog:
		if meal and meal.id != "": meals_by_id[meal.id] = meal
	if fallback_bad_meal and fallback_bad_meal.id != "":
		meals_by_id[fallback_bad_meal.id] = fallback_bad_meal
	lab_nodes_by_id.clear()
	for ln in lab_node_catalog:
		if ln and ln.id != "": lab_nodes_by_id[ln.id] = ln

func get_hunter_data(id: String) -> HunterData: return hunters_by_id.get(id, null)
func get_weapon_data(id: String) -> WeaponData: return weapons_by_id.get(id, null)
func get_material_data(id: String) -> MaterialData: return materials_by_id.get(id, null)
func get_monster_data(id: String) -> MonsterData: return monsters_by_id.get(id, null)
func get_mission_data(id: String) -> MissionData: return missions_by_id.get(id, null)
func get_meal_data(id: String) -> MealData: return meals_by_id.get(id, null)

func get_materials_by_category(cat: int) -> Array[MaterialData]:
	var list: Array[MaterialData] = []
	for m in material_catalog:
		if m and m.category == cat and m.tier <= farm_unlocked_tier:
			list.append(m)
	return list

# ==============================================================================
# CURRENCIES & MATERIALS
# ==============================================================================

func add_zenny(amount: int) -> void:
	if amount <= 0: return
	zenny += amount
	zenny_changed.emit(zenny)

func spend_zenny(amount: int) -> bool:
	if amount < 0 or zenny < amount: return false
	zenny -= amount
	zenny_changed.emit(zenny)
	return true

func add_acorns(amount: int) -> void:
	if amount <= 0: return
	neko_acorns += amount
	acorns_changed.emit(neko_acorns)

func spend_acorns(amount: int) -> bool:
	if amount < 0 or neko_acorns < amount: return false
	neko_acorns -= amount
	acorns_changed.emit(neko_acorns)
	return true

func add_material(mat_id: String, amount: int) -> void:
	if amount <= 0 or mat_id == "": return
	materials_inventory[mat_id] = materials_inventory.get(mat_id, 0) + amount
	materials_changed.emit()

func get_material_count(mat_id: String) -> int:
	return materials_inventory.get(mat_id, 0)

func can_afford_recipe(zenny_cost: int, required_materials: Dictionary) -> bool:
	if zenny < zenny_cost: return false
	for mat_id in required_materials.keys():
		if get_material_count(mat_id) < int(required_materials[mat_id]):
			return false
	return true

func consume_recipe(zenny_cost: int, required_materials: Dictionary) -> bool:
	if not can_afford_recipe(zenny_cost, required_materials): return false
	spend_zenny(zenny_cost)
	for mat_id in required_materials.keys():
		materials_inventory[mat_id] -= int(required_materials[mat_id])
		if materials_inventory[mat_id] <= 0: materials_inventory.erase(mat_id)
	materials_changed.emit()
	return true

# ==============================================================================
# BAKANEKO FARM PASSIVE PRODUCTION
# ==============================================================================

func get_station_rate_per_minute(station_id: String) -> float:
	var cfg: Dictionary = FARM_STATIONS_CONFIG.get(station_id, {})
	if cfg.is_empty(): return 0.0
	var st_lvl: int = int(farm_station_levels.get(station_id, 1))
	var global_mult: float = 1.0 + (float(farm_global_level - 1) * 0.25) + lab_farm_speed_bonus
	var local_mult: float = 1.0 + (float(st_lvl - 1) * 0.35)
	return float(cfg["base_rate_min"]) * local_mult * global_mult

func get_station_max_capacity(station_id: String) -> int:
	var cfg: Dictionary = FARM_STATIONS_CONFIG.get(station_id, {})
	if cfg.is_empty(): return 10
	var st_lvl: int = int(farm_station_levels.get(station_id, 1))
	var global_mult: float = 1.0 + (float(farm_global_level - 1) * 0.2)
	var local_mult: float = 1.0 + (float(st_lvl - 1) * 0.4)
	return roundi(float(cfg["base_cap"]) * local_mult * global_mult)

func sync_farm_production() -> void:
	var now: int = Time.get_unix_time_from_system()
	if farm_last_tick_timestamp <= 0:
		farm_last_tick_timestamp = now
		return
	var elapsed_sec: float = float(max(0, now - farm_last_tick_timestamp))
	if elapsed_sec <= 0.0: return
	farm_last_tick_timestamp = now
	var elapsed_min: float = elapsed_sec / 60.0
	for station_id in FARM_STATIONS_CONFIG.keys():
		var rate_min: float = get_station_rate_per_minute(station_id)
		var cap: float = float(get_station_max_capacity(station_id))
		var current: float = float(farm_station_stored.get(station_id, 0.0))
		farm_station_stored[station_id] = min(cap, current + (elapsed_min * rate_min))
	farm_updated.emit()

func collect_farm_station(station_id: String) -> String:
	sync_farm_production()
	var raw_stored: float = float(farm_station_stored.get(station_id, 0.0))
	var ready_amt: int = int(floor(raw_stored))
	if ready_amt <= 0: return ""
	farm_station_stored[station_id] = raw_stored - float(ready_amt)
	var cfg: Dictionary = FARM_STATIONS_CONFIG.get(station_id, {})
	var cat: int = int(cfg.get("category", -1))
	var summary: String = ""
	if cat == -1:
		add_zenny(ready_amt)
		summary = "+%d Zenny" % ready_amt
	else:
		var pool: Array[MaterialData] = get_materials_by_category(cat)
		if pool.is_empty():
			farm_station_stored[station_id] = raw_stored
			return "No materials configured for this category!"
		var gained_counts: Dictionary = {}
		for i in range(ready_amt):
			var chosen: MaterialData = pick_weighted_material(pool)
			if chosen:
				add_material(chosen.id, 1)
				gained_counts[chosen.material_name] = gained_counts.get(chosen.material_name, 0) + 1
		var parts: Array[String] = []
		for mat_name in gained_counts.keys(): parts.append("%s x%d" % [mat_name, gained_counts[mat_name]])
		summary = ", ".join(parts)
	farm_updated.emit()
	save_game()
	return summary

func pick_weighted_material(pool: Array[MaterialData]) -> MaterialData:
	var total_w: float = 0.0
	for m in pool:
		var w: float = 10.0
		if m.rarity == MaterialData.Rarity.UNCOMMON: w = 4.0
		elif m.rarity == MaterialData.Rarity.RARE: w = 1.5
		total_w += w
	var r: float = randf() * total_w
	var cum: float = 0.0
	for m in pool:
		var w: float = 10.0
		if m.rarity == MaterialData.Rarity.UNCOMMON: w = 4.0
		elif m.rarity == MaterialData.Rarity.RARE: w = 1.5
		cum += w
		if r <= cum: return m
	return pool[0]

func collect_all_farm_stations() -> Array[String]:
	sync_farm_production()
	var results: Array[String] = []
	for station_id in FARM_STATIONS_CONFIG.keys():
		var res: String = collect_farm_station(station_id)
		if res != "" and not res.begins_with("No materials"): results.append(res)
	return results

func boost_station_with_acorns(station_id: String, acorn_cost: int = 1, minutes_simulated: float = 15.0) -> bool:
	if not spend_acorns(acorn_cost): return false
	var rate_min: float = get_station_rate_per_minute(station_id)
	var cap: float = float(get_station_max_capacity(station_id))
	var current: float = float(farm_station_stored.get(station_id, 0.0))
	farm_station_stored[station_id] = min(cap, current + (rate_min * minutes_simulated))
	farm_updated.emit()
	save_game()
	return true

func get_station_upgrade_cost(station_id: String) -> Dictionary:
	var lvl: int = int(farm_station_levels.get(station_id, 1))
	return { "zenny": 150 * lvl, "acorns": 2 * lvl }

func upgrade_farm_station(station_id: String) -> bool:
	var cost: Dictionary = get_station_upgrade_cost(station_id)
	if zenny < cost["zenny"] or neko_acorns < cost["acorns"]: return false
	spend_zenny(cost["zenny"])
	spend_acorns(cost["acorns"])
	farm_station_levels[station_id] = int(farm_station_levels.get(station_id, 1)) + 1
	farm_updated.emit()
	save_game()
	return true

func get_global_farm_upgrade_cost() -> Dictionary:
	return { "zenny": 400 * farm_global_level, "acorns": 5 * farm_global_level }

func upgrade_global_farm() -> bool:
	var cost: Dictionary = get_global_farm_upgrade_cost()
	if zenny < cost["zenny"] or neko_acorns < cost["acorns"]: return false
	spend_zenny(cost["zenny"])
	spend_acorns(cost["acorns"])
	farm_global_level += 1
	farm_updated.emit()
	save_game()
	return true

# ==============================================================================
# BAKANEKO 5-NODE EXPEDITIONS (WITH MONSTER THREAT LEVEL <= 3 FILTER)
# ==============================================================================

func ensure_expedition_paths_exist() -> void:
	if available_expedition_paths.is_empty():
		generate_expedition_paths()

func generate_expedition_paths(path_count: int = 5) -> void:
	available_expedition_paths.clear()
	var gather_types: Array[String] = ["ore", "fish", "plant", "mushroom", "honey", "bug", "meat"]
	
	for p in range(path_count):
		var nodes: Array[Dictionary] = []
		var has_monster: bool = false
		
		for n in range(5):
			# Node 5 (index 4) has higher chance (40%) of monster encounter; nodes 0-3 have 10% (max 2 per path)
			var monster_chance: float = 0.40 if n == 4 else 0.10
			var allow_monster: bool = (not has_monster or n == 4)
			
			if allow_monster and randf() <= monster_chance:
				var mon: MonsterData = pick_expedition_monster()
				if mon:
					nodes.append({ "type": "monster", "monster_id": mon.id })
					has_monster = true
					continue
					
			nodes.append({ "type": gather_types.pick_random() })
			
		# Monster expeditions take 20 min (1200s), pure gathering takes 15 min (900s)
		var duration_sec: int = 1200 if has_monster else 900
		available_expedition_paths.append({
			"name": "PATH %02d" % (p + 1),
			"duration_seconds": duration_sec,
			"nodes": nodes
		})
	save_game()

func pick_expedition_monster() -> MonsterData:
	var tier_1: Array[MonsterData] = []
	var tier_2: Array[MonsterData] = []
	var tier_3: Array[MonsterData] = []
	
	for m in monster_catalog:
		if not m: continue
		if m.threat_level <= 1:   tier_1.append(m)
		elif m.threat_level == 2: tier_2.append(m)
		elif m.threat_level == 3: tier_3.append(m)
		# Threat >= 4 is NEVER allowed in cat expeditions!
		
	var weighted_buckets: Array[Dictionary] = []
	if not tier_1.is_empty(): weighted_buckets.append({ "list": tier_1, "w": 65.0 })
	if not tier_2.is_empty(): weighted_buckets.append({ "list": tier_2, "w": 30.0 })
	if not tier_3.is_empty(): weighted_buckets.append({ "list": tier_3, "w": 5.0 }) # Very rare!
	
	if weighted_buckets.is_empty():
		return null
		
	var total_w: float = 0.0
	for b in weighted_buckets: total_w += b["w"]
	var r: float = randf() * total_w
	var cum: float = 0.0
	for b in weighted_buckets:
		cum += b["w"]
		if r <= cum:
			return b["list"].pick_random()
	return weighted_buckets[0]["list"].pick_random()

func has_active_expedition() -> bool:
	return not active_expedition.is_empty()

func get_expedition_remaining_seconds() -> int:
	if active_expedition.is_empty(): return 0
	var end_ts: int = int(active_expedition.get("end_timestamp", 0))
	return max(0, end_ts - Time.get_unix_time_from_system())

func is_expedition_finished() -> bool:
	return has_active_expedition() and get_expedition_remaining_seconds() <= 0

func start_expedition(path_dict: Dictionary) -> void:
	var now: int = Time.get_unix_time_from_system()
	var dur: int = int(path_dict.get("duration_seconds", 900))
	active_expedition = {
		"name": path_dict.get("name", "PATH 01"),
		"nodes": path_dict.get("nodes", []).duplicate(true),
		"duration_seconds": dur,
		"start_timestamp": now,
		"end_timestamp": now + dur
	}
	save_game()

func rush_expedition_with_acorns(acorn_cost: int = 1, seconds_reduced: int = 600) -> bool:
	if not has_active_expedition() or is_expedition_finished():
		return false
	if not spend_acorns(acorn_cost):
		return false
	active_expedition["end_timestamp"] = int(active_expedition.get("end_timestamp", 0)) - seconds_reduced
	save_game()
	return true

func claim_expedition_rewards() -> Dictionary:
	if not is_expedition_finished():
		return {}
		
	var total_zenny: int = randi_range(60, 120)
	var total_acorns: int = 1 if randf() <= 0.35 else 0
	var gained_materials: Dictionary = {} # { "mat_id": count }
	var bonus_mult: float = 1.0 + (float(farm_global_level - 1) * 0.25)
	
	var nodes: Array = active_expedition.get("nodes", [])
	for n in nodes:
		var node_type: String = n.get("type", "ore")
		if node_type == "monster":
			var mon: MonsterData = get_monster_data(n.get("monster_id", ""))
			if mon:
				total_zenny += mon.zenny_drop_max * 2
				if mon.threat_level >= 2:
					total_acorns += 1
				# Roll 3 times from monster's non-apex material drops!
				for roll_i in range(3):
					for entry in mon.material_drops:
						if entry and entry.material and not entry.apex_only and randf() <= entry.drop_chance:
							var qty: int = randi_range(entry.min_amount, entry.max_amount)
							gained_materials[entry.material.id] = gained_materials.get(entry.material.id, 0) + qty
		else:
			var cat: int = _node_type_to_material_category(node_type)
			var pool: Array[MaterialData] = get_materials_by_category(cat)
			if not pool.is_empty():
				var rolls: int = roundi(float(randi_range(2, 4)) * bonus_mult)
				for r_i in range(rolls):
					var chosen: MaterialData = pick_weighted_material(pool)
					if chosen:
						gained_materials[chosen.id] = gained_materials.get(chosen.id, 0) + 1
						
	# Deposit rewards to GameManager
	add_zenny(total_zenny)
	add_acorns(total_acorns)
	for mat_id in gained_materials.keys():
		add_material(mat_id, gained_materials[mat_id])
		
	# Clear expedition and generate 5 fresh paths!
	active_expedition = {}
	generate_expedition_paths(5)
	save_game()
	
	return {
		"zenny": total_zenny,
		"acorns": total_acorns,
		"materials": gained_materials
	}

func _node_type_to_material_category(node_type: String) -> int:
	match node_type:
		"ore":      return MaterialData.MaterialCategory.ORE
		"fish":     return MaterialData.MaterialCategory.FISH
		"plant":    return MaterialData.MaterialCategory.PLANT
		"mushroom": return MaterialData.MaterialCategory.MUSHROOM
		"honey":    return MaterialData.MaterialCategory.HONEY
		"bug":      return MaterialData.MaterialCategory.BUG
		"meat":     return MaterialData.MaterialCategory.MEAT
	return MaterialData.MaterialCategory.ORE

# ==============================================================================
# WEAPON INSTANCES, HUNTERS & MISSIONS
# ==============================================================================

func add_owned_weapon(weapon_id: String) -> String:
	var uid: String = "wpn_%d" % next_weapon_uid_counter
	next_weapon_uid_counter += 1
	owned_weapon_instances.append({
		"uid": uid, "weapon_id": weapon_id, "upgrade_level": 0, "bonus_attack": 0.0, "bonus_affinity": 0.0
	})
	weapons_changed.emit()
	return uid

func get_weapon_instance(uid: String) -> Dictionary:
	for inst in owned_weapon_instances:
		if inst.get("uid", "") == uid: return inst
	return {}

func get_owned_count_of_weapon(weapon_id: String) -> int:
	var count: int = 0
	for inst in owned_weapon_instances:
		if inst.get("weapon_id", "") == weapon_id: count += 1
	return count

func find_holder_of_instance(uid: String) -> String:
	for h_id in equipped_weapons.keys():
		if equipped_weapons[h_id] == uid: return h_id
	return ""

func equip_weapon_instance_to_hunter(hunter_id: String, uid: String) -> void:
	if get_weapon_instance(uid).is_empty(): return
	var previous_holder: String = find_holder_of_instance(uid)
	if previous_holder != "" and previous_holder != hunter_id:
		equipped_weapons.erase(previous_holder)
	equipped_weapons[hunter_id] = uid
	roster_changed.emit()
	weapons_changed.emit()

func has_weapon_equipped(hunter_id: String) -> bool:
	var uid: String = equipped_weapons.get(hunter_id, "")
	return uid != "" and not get_weapon_instance(uid).is_empty()

func get_equipped_weapon_instance(hunter_id: String) -> Dictionary:
	var uid: String = equipped_weapons.get(hunter_id, "")
	return get_weapon_instance(uid) if uid != "" else {}

func get_equipped_weapon_for_hunter(hunter_id: String) -> WeaponData:
	var uid: String = equipped_weapons.get(hunter_id, "")
	if uid != "":
		var inst: Dictionary = get_weapon_instance(uid)
		var base_w: WeaponData = get_weapon_data(inst.get("weapon_id", ""))
		if base_w:
			var b_atk: float = float(inst.get("bonus_attack", 0.0))
			var b_aff: float = float(inst.get("bonus_affinity", 0.0))
			if b_atk != 0.0 or b_aff != 0.0:
				var modded: WeaponData = base_w.duplicate()
				modded.attack_power += b_atk
				modded.affinity += b_aff
				return modded
			return base_w
	var h_data: HunterData = get_hunter_data(hunter_id)
	return h_data.default_weapon if h_data else null

func optimize_squad_equipment(squad_ids: Array[String]) -> void:
	for h_id in squad_ids:
		if h_id != "": equipped_weapons.erase(h_id)
	for h_id in squad_ids:
		if h_id == "": continue
		var h_data: HunterData = get_hunter_data(h_id)
		if not h_data or not h_data.default_weapon: continue
		var target_cat: WeaponData.WeaponCategory = h_data.default_weapon.category
		var best_uid: String = ""
		var best_score: float = -1.0
		for inst in owned_weapon_instances:
			var uid: String = inst.get("uid", "")
			if find_holder_of_instance(uid) != "": continue
			var w_data: WeaponData = get_weapon_data(inst.get("weapon_id", ""))
			if w_data and w_data.category == target_cat:
				var raw: float = (w_data.attack_power + float(inst.get("bonus_attack", 0.0))) * w_data.get_sharpness_multiplier()
				var score: float = raw + w_data.element_power
				if score > best_score:
					best_score = score
					best_uid = uid
		if best_uid != "":
			equipped_weapons[h_id] = best_uid
	roster_changed.emit()
	weapons_changed.emit()
	save_game()

func unlock_or_dupe_hunter(hunter_id: String) -> int:
	var new_count: int = unlocked_hunters.get(hunter_id, 0) + 1
	unlocked_hunters[hunter_id] = new_count
	if new_count == 1:
		var h_data: HunterData = get_hunter_data(hunter_id)
		if h_data and h_data.default_weapon and h_data.default_weapon.id != "":
			var uid: String = add_owned_weapon(h_data.default_weapon.id)
			equipped_weapons[hunter_id] = uid
	roster_changed.emit()
	return new_count

func get_hunter_pull_count(hunter_id: String) -> int:
	return unlocked_hunters.get(hunter_id, 0)

func is_mission_completed(mission_id: String) -> bool:
	return completed_missions.has(mission_id)

func mark_mission_completed(mission: MissionData) -> void:
	if not mission: return
	if not completed_missions.has(mission.id):
		completed_missions.append(mission.id)
	add_zenny(mission.reward_zenny)
	add_acorns(mission.reward_acorns)
	for mat_id in mission.reward_materials.keys():
		add_material(str(mat_id), int(mission.reward_materials[mat_id]))

# ==============================================================================
# LABORATORY TECH TREE
# ==============================================================================

func is_lab_node_unlocked(node_id: String) -> bool:
	return unlocked_lab_nodes.has(node_id)

func are_lab_prerequisites_met(node_data: LabNodeData) -> bool:
	if not node_data: return false
	for prereq in node_data.prerequisites:
		if prereq and not is_lab_node_unlocked(prereq.id):
			return false
	return true

func can_research_lab_node(node_data: LabNodeData) -> bool:
	if not node_data or is_lab_node_unlocked(node_data.id):
		return false
	if not are_lab_prerequisites_met(node_data):
		return false
	return can_afford_recipe(node_data.zenny_cost, node_data.required_materials)

func research_lab_node(node_data: LabNodeData) -> bool:
	if not can_research_lab_node(node_data):
		return false
	if not consume_recipe(node_data.zenny_cost, node_data.required_materials):
		return false
		
	unlocked_lab_nodes.append(node_data.id)
	
	# Apply permanent effect based on node type
	match node_data.effect_type:
		LabNodeData.EffectType.PERM_STATS:
			perm_bonus_hp += node_data.perm_hp
			perm_bonus_atk += node_data.perm_atk
			perm_bonus_def += node_data.perm_def
		LabNodeData.EffectType.LUCKY_MEAL_RATE:
			lab_lucky_meal_bonus += node_data.effect_value
		LabNodeData.EffectType.FARM_SPEED:
			lab_farm_speed_bonus += node_data.effect_value
		LabNodeData.EffectType.FARM_TIER_UNLOCK:
			farm_unlocked_tier = max(farm_unlocked_tier, int(node_data.effect_value))
		LabNodeData.EffectType.UNLOCK_GADGET:
			if node_data.unlock_target_id != "" and not unlocked_gadgets.has(node_data.unlock_target_id):
				unlocked_gadgets.append(node_data.unlock_target_id)
		LabNodeData.EffectType.UNLOCK_STRUCTURE:
			if node_data.unlock_target_id != "" and not unlocked_structures.has(node_data.unlock_target_id):
				unlocked_structures.append(node_data.unlock_target_id)
				
	save_game()
	return true

# ==============================================================================
# PERSISTENCE: JSON SAVE & LOAD
# ==============================================================================

func initialize_new_game_defaults() -> void:
	zenny = 500
	neko_acorns = 10
	materials_inventory.clear()
	unlocked_hunters.clear()
	owned_weapon_instances.clear()
	next_weapon_uid_counter = 1
	equipped_weapons.clear()
	active_squad_ids.clear()
	completed_missions.clear()
	discovered_meals.clear()
	unlocked_lab_nodes.clear()
	unlocked_gadgets.clear()
	unlocked_structures.clear()
	active_meal_id = ""
	active_meal_is_lucky = false
	perm_bonus_hp = 0.0
	perm_bonus_atk = 0.0
	perm_bonus_def = 0.0
	lab_farm_speed_bonus = 0.0
	farm_unlocked_tier = 0
	
	farm_global_level = 1
	farm_station_levels = { "zenny_mill": 1, "mine": 1, "mushrooms": 1, "plants": 1, "honey": 1, "fishing": 1 }
	farm_station_stored = { "zenny_mill": 0.0, "mine": 0.0, "mushrooms": 0.0, "plants": 0.0, "honey": 0.0, "fishing": 0.0 }
	farm_last_tick_timestamp = Time.get_unix_time_from_system()
	active_expedition = {}
	available_expedition_paths.clear()
	last_save_timestamp = Time.get_unix_time_from_system()
	
	for i in range(min(4, hunter_catalog.size())):
		var h: HunterData = hunter_catalog[i]
		if h and h.id != "":
			unlocked_hunters[h.id] = 1
			active_squad_ids.append(h.id)
			if h.default_weapon and h.default_weapon.id != "":
				var uid: String = add_owned_weapon(h.default_weapon.id)
				equipped_weapons[h.id] = uid
	if mission_catalog.size() > 0:
		selected_mission = mission_catalog[0]
	generate_expedition_paths(5)
	save_game()

func save_game() -> void:
	last_save_timestamp = Time.get_unix_time_from_system()
	var save_dict: Dictionary = {
		"zenny": zenny,
		"neko_acorns": neko_acorns,
		"materials": materials_inventory,
		"unlocked_hunters": unlocked_hunters,
		"owned_weapon_instances": owned_weapon_instances,
		"next_weapon_uid": next_weapon_uid_counter,
		"equipped_weapons": equipped_weapons,
		"active_squad": active_squad_ids,
		"completed_missions": completed_missions,
		"last_timestamp": last_save_timestamp,
		"farm_global_level": farm_global_level,
		"farm_station_levels": farm_station_levels,
		"farm_station_stored": farm_station_stored,
		"farm_last_tick": farm_last_tick_timestamp,
		"active_expedition": active_expedition,
		"available_expedition_paths": available_expedition_paths,
		"discovered_meals": discovered_meals,
		"active_meal_id": active_meal_id,
		"active_meal_is_lucky": active_meal_is_lucky,
		"lab_lucky_meal_bonus": lab_lucky_meal_bonus,
		"perm_bonus_hp": perm_bonus_hp,
		"perm_bonus_atk": perm_bonus_atk,
		"perm_bonus_def": perm_bonus_def,
		"unlocked_lab_nodes": unlocked_lab_nodes,
		"lab_farm_speed_bonus": lab_farm_speed_bonus,
		"farm_unlocked_tier": farm_unlocked_tier,
		"unlocked_gadgets": unlocked_gadgets,
		"unlocked_structures": unlocked_structures
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_dict, "\t"))
		file.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		initialize_new_game_defaults()
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		initialize_new_game_defaults()
		return
	var content: String = file.get_as_text()
	file.close()
	
	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		initialize_new_game_defaults()
		return
		
	var data: Dictionary = parsed
	zenny = int(data.get("zenny", 500))
	neko_acorns = int(data.get("neko_acorns", 10))
	materials_inventory = data.get("materials", {})
	unlocked_hunters = data.get("unlocked_hunters", {})
	next_weapon_uid_counter = int(data.get("next_weapon_uid", 1))
	equipped_weapons = data.get("equipped_weapons", {})
	
	owned_weapon_instances.clear()
	if data.has("owned_weapon_instances"):
		for inst in data["owned_weapon_instances"]:
			if typeof(inst) == TYPE_DICTIONARY: owned_weapon_instances.append(inst)
	elif data.has("owned_weapons"):
		var old_to_uid: Dictionary = {}
		for old_w_id in data["owned_weapons"]:
			var new_uid: String = add_owned_weapon(str(old_w_id))
			old_to_uid[str(old_w_id)] = new_uid
		for h_id in equipped_weapons.keys():
			var eq_val: String = str(equipped_weapons[h_id])
			if old_to_uid.has(eq_val): equipped_weapons[h_id] = old_to_uid[eq_val]
				
	active_squad_ids.clear()
	for h_id in data.get("active_squad", []): active_squad_ids.append(str(h_id))
	completed_missions.clear()
	for m_id in data.get("completed_missions", []): completed_missions.append(str(m_id))
	
	farm_global_level = int(data.get("farm_global_level", 1))
	if data.has("farm_station_levels"):
		for k in data["farm_station_levels"].keys(): farm_station_levels[k] = int(data["farm_station_levels"][k])
	if data.has("farm_station_stored"):
		for k in data["farm_station_stored"].keys(): farm_station_stored[k] = float(data["farm_station_stored"][k])
	farm_last_tick_timestamp = int(data.get("farm_last_tick", Time.get_unix_time_from_system()))
	active_expedition = data.get("active_expedition", {})
	
	available_expedition_paths.clear()
	for p in data.get("available_expedition_paths", []):
		if typeof(p) == TYPE_DICTIONARY: available_expedition_paths.append(p)
	ensure_expedition_paths_exist()
	
	last_save_timestamp = int(data.get("last_timestamp", Time.get_unix_time_from_system()))
	if mission_catalog.size() > 0:
		selected_mission = mission_catalog[0]
		
	sync_farm_production()
	
	discovered_meals.clear()
	for dm in data.get("discovered_meals", []): discovered_meals.append(str(dm))
	active_meal_id = str(data.get("active_meal_id", ""))
	active_meal_is_lucky = bool(data.get("active_meal_is_lucky", false))
	lab_lucky_meal_bonus = float(data.get("lab_lucky_meal_bonus", 0.0))
	perm_bonus_hp = float(data.get("perm_bonus_hp", 0.0))
	perm_bonus_atk = float(data.get("perm_bonus_atk", 0.0))
	perm_bonus_def = float(data.get("perm_bonus_def", 0.0))
	
	unlocked_lab_nodes.clear()
	for ln_id in data.get("unlocked_lab_nodes", []): unlocked_lab_nodes.append(str(ln_id))
	lab_farm_speed_bonus = float(data.get("lab_farm_speed_bonus", 0.0))
	farm_unlocked_tier = int(data.get("farm_unlocked_tier", 0))
	unlocked_gadgets.clear()
	for g_id in data.get("unlocked_gadgets", []): unlocked_gadgets.append(str(g_id))
	unlocked_structures.clear()
	for s_id in data.get("unlocked_structures", []): unlocked_structures.append(str(s_id))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		sync_farm_production()
		save_game()
