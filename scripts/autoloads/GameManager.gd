extends Node

signal zenny_changed(new_amount: int)
signal acorns_changed(new_amount: int)
signal materials_changed
signal roster_changed
signal weapons_changed

const SAVE_PATH: String = "user://savegame.json"

@export_group("Game Catalogs")
@export var hunter_catalog: Array[HunterData] = []
@export var weapon_catalog: Array[WeaponData] = []
@export var material_catalog: Array[MaterialData] = []
@export var mission_catalog: Array[MissionData] = []
@export var banner_catalog: Array[GachaBannerData] = []

var hunters_by_id: Dictionary = {}
var weapons_by_id: Dictionary = {}
var materials_by_id: Dictionary = {}
var missions_by_id: Dictionary = {}

# ==============================================================================
# PLAYER SAVE STATE
# ==============================================================================
var zenny: int = 500
var neko_acorns: int = 10
var materials_inventory: Dictionary = {}
var unlocked_hunters: Dictionary = {}

## Array of individual weapon instances:
## { "uid": "wpn_1", "weapon_id": "weapon_dummy_gs", "upgrade_level": 0, "bonus_attack": 0.0, "bonus_affinity": 0.0 }
var owned_weapon_instances: Array[Dictionary] = []
var next_weapon_uid_counter: int = 1

## { "hunter_id": "weapon_uid" } -> Each hunter equips a specific physical copy!
var equipped_weapons: Dictionary = {}

var active_squad_ids: Array[String] = []
var completed_missions: Array[String] = []
var last_save_timestamp: int = 0
var selected_mission: MissionData = null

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
	missions_by_id.clear()
	for miss in mission_catalog:
		if miss and miss.id != "": missions_by_id[miss.id] = miss

func get_hunter_data(id: String) -> HunterData: return hunters_by_id.get(id, null)
func get_weapon_data(id: String) -> WeaponData: return weapons_by_id.get(id, null)
func get_material_data(id: String) -> MaterialData: return materials_by_id.get(id, null)
func get_mission_data(id: String) -> MissionData: return missions_by_id.get(id, null)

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
	if not can_afford_recipe(zenny_cost, required_materials):
		return false
	spend_zenny(zenny_cost)
	for mat_id in required_materials.keys():
		materials_inventory[mat_id] -= int(required_materials[mat_id])
		if materials_inventory[mat_id] <= 0:
			materials_inventory.erase(mat_id)
	materials_changed.emit()
	return true

# ==============================================================================
# WEAPON INSTANCES (MULTIPLE COPIES & FUTURE UPGRADES!)
# ==============================================================================

func add_owned_weapon(weapon_id: String) -> String:
	var uid: String = "wpn_%d" % next_weapon_uid_counter
	next_weapon_uid_counter += 1
	
	var instance_dict: Dictionary = {
		"uid": uid,
		"weapon_id": weapon_id,
		"upgrade_level": 0,
		"bonus_attack": 0.0,
		"bonus_affinity": 0.0
	}
	owned_weapon_instances.append(instance_dict)
	weapons_changed.emit()
	return uid

func get_weapon_instance(uid: String) -> Dictionary:
	for inst in owned_weapon_instances:
		if inst.get("uid", "") == uid:
			return inst
	return {}

func get_owned_count_of_weapon(weapon_id: String) -> int:
	var count: int = 0
	for inst in owned_weapon_instances:
		if inst.get("weapon_id", "") == weapon_id:
			count += 1
	return count

func find_holder_of_instance(uid: String) -> String:
	for h_id in equipped_weapons.keys():
		if equipped_weapons[h_id] == uid:
			return h_id
	return ""

func equip_weapon_instance_to_hunter(hunter_id: String, uid: String) -> void:
	if get_weapon_instance(uid).is_empty():
		return
	# If another hunter was holding this exact copy, unequip it from them first!
	var previous_holder: String = find_holder_of_instance(uid)
	if previous_holder != "" and previous_holder != hunter_id:
		equipped_weapons.erase(previous_holder)
		
	equipped_weapons[hunter_id] = uid
	roster_changed.emit()
	weapons_changed.emit()

## Returns a ready-to-use WeaponData (baking in any future upgrade/RNG bonuses!)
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

## Strictly checks if the hunter currently holds a physical weapon instance (no fallback)
func has_weapon_equipped(hunter_id: String) -> bool:
	var uid: String = equipped_weapons.get(hunter_id, "")
	return uid != "" and not get_weapon_instance(uid).is_empty()

## Returns the raw dictionary of the weapon instance currently equipped by this hunter
func get_equipped_weapon_instance(hunter_id: String) -> Dictionary:
	var uid: String = equipped_weapons.get(hunter_id, "")
	if uid != "":
		return get_weapon_instance(uid)
	return {}

## Classic Patapon "Optimize": equips the highest-attack compatible weapons onto the squad
func optimize_squad_equipment(squad_ids: Array[String]) -> void:
	# 1. Temporarily clear squad's equipped weapons so best copies are distributed fairly
	for h_id in squad_ids:
		if h_id != "":
			equipped_weapons.erase(h_id)
			
	# 2. For each hunter in squad, find the strongest unequipped compatible weapon instance
	for h_id in squad_ids:
		if h_id == "": continue
		var h_data: HunterData = get_hunter_data(h_id)
		if not h_data or not h_data.default_weapon: continue
		var target_cat: WeaponData.WeaponCategory = h_data.default_weapon.category
		
		var best_uid: String = ""
		var best_score: float = -1.0
		
		for inst in owned_weapon_instances:
			var uid: String = inst.get("uid", "")
			if find_holder_of_instance(uid) != "":
				continue # Already held by another squad member!
			var w_data: WeaponData = get_weapon_data(inst.get("weapon_id", ""))
			if w_data and w_data.category == target_cat:
				# Score by effective raw + elemental power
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

# ==============================================================================
# HUNTERS & DUPES
# ==============================================================================

func unlock_or_dupe_hunter(hunter_id: String) -> int:
	var new_count: int = unlocked_hunters.get(hunter_id, 0) + 1
	unlocked_hunters[hunter_id] = new_count
	
	# First time pulling this hunter: grant 1 physical copy of their starter weapon & equip it!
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
	if not mission:
		return
	if not completed_missions.has(mission.id):
		completed_missions.append(mission.id)
		
	add_zenny(mission.reward_zenny)
	add_acorns(mission.reward_acorns)
	for mat_id in mission.reward_materials.keys():
		add_material(str(mat_id), int(mission.reward_materials[mat_id]))

# ==============================================================================
# PERSISTENCE: JSON SAVE & LOAD (WITH AUTOMATIC MIGRATION)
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
		"last_timestamp": last_save_timestamp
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
			if typeof(inst) == TYPE_DICTIONARY:
				owned_weapon_instances.append(inst)
	elif data.has("owned_weapons"):
		# Automatic migration from old v1 save format!
		var old_to_uid: Dictionary = {}
		for old_w_id in data["owned_weapons"]:
			var new_uid: String = add_owned_weapon(str(old_w_id))
			old_to_uid[str(old_w_id)] = new_uid
		for h_id in equipped_weapons.keys():
			var eq_val: String = str(equipped_weapons[h_id])
			if old_to_uid.has(eq_val):
				equipped_weapons[h_id] = old_to_uid[eq_val]
				
	active_squad_ids.clear()
	for h_id in data.get("active_squad", []):
		active_squad_ids.append(str(h_id))
		
	completed_missions.clear()
	for m_id in data.get("completed_missions", []):
		completed_missions.append(str(m_id))
		
	last_save_timestamp = int(data.get("last_timestamp", Time.get_unix_time_from_system()))
	if mission_catalog.size() > 0:
		selected_mission = mission_catalog[0]

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()
