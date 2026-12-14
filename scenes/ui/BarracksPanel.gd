class_name BarracksPanel
extends Control

signal back_pressed
signal mission_started

@onready var mission_name_label: Label = $Window/Margin/MainVBox/Header/MissionNameLabel
@onready var slots_row: HBoxContainer = $Window/Margin/MainVBox/BodySplit/SquadPanel/SquadMargin/SquadVBox/SlotsRow

# Right-hand Hero Details references
@onready var hero_portrait_rect: TextureRect = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/HeroHeader/HeroPortraitRect
@onready var hero_name_label: Label = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/HeroHeader/HeroNameLabel
@onready var stats_label: RichTextLabel = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/StatsLabel
@onready var btn_full_stats: Button = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/BtnFullStats
@onready var traits_row: HBoxContainer = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/TraitsRow
@onready var skill_label: RichTextLabel = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/SkillLabel
@onready var btn_weapon_slot: Button = $Window/Margin/MainVBox/BodySplit/DetailsPanel/DetMargin/DetVBox/BtnWeaponSlot

# Bottom Bar
@onready var btn_back: Button = $Window/Margin/MainVBox/FooterBar/BtnBack
@onready var btn_optimize: Button = $Window/Margin/MainVBox/FooterBar/BtnOptimize
@onready var btn_start_mission: Button = $Window/Margin/MainVBox/FooterBar/BtnStartMission

# Floating Popups (Children of root BarracksPanel so they overlay cleanly!)
@onready var picker_popup: PanelContainer = $PickerPopup
@onready var picker_title: Label = $PickerPopup/PickerMargin/PickerVBox/PickerTitle
@onready var picker_list: VBoxContainer = $PickerPopup/PickerMargin/PickerVBox/PickerScroll/PickerList
@onready var btn_close_picker: Button = $PickerPopup/PickerMargin/PickerVBox/BtnClosePicker

@onready var full_stats_popup: PanelContainer = $FullStatsPopup
@onready var full_stats_body: RichTextLabel = $FullStatsPopup/StatsMargin/StatsVBox/FullStatsBody
@onready var btn_close_stats: Button = $FullStatsPopup/StatsMargin/StatsVBox/BtnCloseStats

# Slot 0 = SLOT 1 (Vanguard / Rightmost visually), Slot 3 = SLOT 4 (Rearguard / Leftmost)
var squad_slots: Array[String] = ["", "", "", ""]
var selected_slot_index: int = 0

func _ready() -> void:
	picker_popup.visible = false
	full_stats_popup.visible = false
	
	btn_back.pressed.connect(close_panel)
	btn_optimize.pressed.connect(_on_optimize_pressed)
	btn_start_mission.pressed.connect(_on_start_mission_pressed)
	btn_full_stats.pressed.connect(_on_full_stats_pressed)
	btn_weapon_slot.pressed.connect(_on_weapon_slot_pressed)
	btn_close_picker.pressed.connect(func(): picker_popup.visible = false)
	btn_close_stats.pressed.connect(func(): full_stats_popup.visible = false)
	
	load_squad_from_manager()
	refresh_all()

func open_panel() -> void:
	visible = true
	picker_popup.visible = false
	full_stats_popup.visible = false
	load_squad_from_manager()
	refresh_all()

func close_panel() -> void:
	visible = false
	back_pressed.emit()

func load_squad_from_manager() -> void:
	squad_slots = ["", "", "", ""]
	for i in range(min(4, GameManager.active_squad_ids.size())):
		squad_slots[i] = GameManager.active_squad_ids[i]
		
	# Pick first occupied slot to inspect, or slot 0
	selected_slot_index = 0
	for i in range(4):
		if squad_slots[i] != "":
			selected_slot_index = i
			break

func refresh_all() -> void:
	if GameManager.selected_mission:
		mission_name_label.text = "Mission: %s" % GameManager.selected_mission.mission_name
	else:
		mission_name_label.text = "Mission: Sandbox / Skirmish"
		
	build_squad_slots_ui()
	refresh_hero_details()
	validate_start_mission_button()

# ==============================================================================
# SQUAD 4-SLOT CARDS (RENDERED RIGHT-TO-LEFT: SLOT 4 | SLOT 3 | SLOT 2 | SLOT 1)
# ==============================================================================

func build_squad_slots_ui() -> void:
	for child in slots_row.get_children():
		child.queue_free()
		
	# Display Slot 4 on the Left down to Slot 1 (Vanguard) on the Right!
	var display_order: Array[int] = [3, 2, 1, 0]
	for slot_idx in display_order:
		var h_id: String = squad_slots[slot_idx]
		var card := create_squad_slot_card(slot_idx, h_id)
		slots_row.add_child(card)

func create_squad_slot_card(slot_idx: int, hunter_id: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var is_selected: bool = (slot_idx == selected_slot_index)
	if is_selected:
		panel.self_modulate = Color(1.4, 1.3, 0.7) # Golden selected border glow
		
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	
	# Top header: SLOT X + Remove button (if occupied)
	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)
	
	var slot_lbl := Label.new()
	slot_lbl.text = "SLOT %d" % (slot_idx + 1)
	slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_lbl.modulate = Color("#38bdf8") if slot_idx == 0 else Color.WHITE
	top_row.add_child(slot_lbl)
	
	if hunter_id != "":
		var btn_remove := Button.new()
		btn_remove.text = "X"
		btn_remove.custom_minimum_size = Vector2(26, 26)
		btn_remove.modulate = Color("#f87171")
		btn_remove.pressed.connect(func(): remove_hero_from_slot(slot_idx))
		top_row.add_child(btn_remove)
		
	# Center Hero Visual / "+" Button (Clicking selects this slot for inspection!)
	var center_btn := Button.new()
	center_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_btn.flat = true
	
	if hunter_id == "":
		center_btn.text = "+"
		center_btn.add_theme_font_size_override("font_size", 48)
		center_btn.modulate = Color("#94a3b8")
		center_btn.pressed.connect(func():
			selected_slot_index = slot_idx
			open_hero_picker(slot_idx)
		)
		vbox.add_child(center_btn)
	else:
		var h_data: HunterData = GameManager.get_hunter_data(hunter_id)
		var has_wpn: bool = GameManager.has_weapon_equipped(hunter_id)
		
		var center_vbox := VBoxContainer.new()
		center_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_btn.add_child(center_vbox)
		
		if h_data and h_data.texture_idle:
			var sprite_rect := TextureRect.new()
			sprite_rect.texture = h_data.texture_idle
			sprite_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sprite_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center_vbox.add_child(sprite_rect)
			
		var name_lbl := Label.new()
		name_lbl.text = h_data.hunter_name if h_data else hunter_id
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_vbox.add_child(name_lbl)
		
		if not has_wpn:
			var warn := Label.new()
			warn.text = "NO WEAPON!"
			warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			warn.modulate = Color("#ef4444")
			warn.add_theme_font_size_override("font_size", 12)
			warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center_vbox.add_child(warn)
			
		center_btn.pressed.connect(func():
			selected_slot_index = slot_idx
			refresh_all()
			open_hero_picker(slot_idx)
		)
		vbox.add_child(center_btn)
		
	# Bottom SELECT / CHANGE HERO button
	var btn_select := Button.new()
	btn_select.text = "CHANGE HERO" if hunter_id != "" else "SELECT HERO"
	btn_select.custom_minimum_size = Vector2(0, 34)
	btn_select.pressed.connect(func():
		selected_slot_index = slot_idx
		refresh_all() 
		open_hero_picker(slot_idx)
	)
	vbox.add_child(btn_select)
	
	return panel

# ==============================================================================
# RIGHT-SIDE HERO DETAILS & TRANSPARENT STATS
# ==============================================================================

func refresh_hero_details() -> void:
	for child in traits_row.get_children():
		child.queue_free()
		
	var h_id: String = squad_slots[selected_slot_index]
	var h_data: HunterData = GameManager.get_hunter_data(h_id) if h_id != "" else null
	
	if not h_data:
		hero_portrait_rect.visible = false
		hero_name_label.text = "Empty Slot %d" % (selected_slot_index + 1)
		stats_label.text = "[color=#94a3b8]Select or assign a Hunter to inspect stats and customize equipment.[/color]"
		btn_full_stats.disabled = true
		skill_label.text = ""
		btn_weapon_slot.disabled = true
		btn_weapon_slot.text = "NO HERO SELECTED"
		btn_weapon_slot.icon = null
		return
		
	var portrait: Texture2D = h_data.icon_portrait if h_data.icon_portrait else h_data.texture_idle
	hero_portrait_rect.visible = (portrait != null)
	hero_portrait_rect.texture = portrait
	hero_name_label.text = h_data.hunter_name
	
	# Check strictly if a physical weapon instance is equipped
	var has_wpn: bool = GameManager.has_weapon_equipped(h_id)
	var weapon: WeaponData = GameManager.get_equipped_weapon_for_hunter(h_id) if has_wpn else null
	var w_inst: Dictionary = GameManager.get_equipped_weapon_instance(h_id) if has_wpn else {}
	
	if has_wpn and weapon:
		var total_atk_raw: float = (h_data.base_attack + weapon.attack_power + float(w_inst.get("bonus_attack", 0.0))) * weapon.get_sharpness_multiplier()
		var elem_text: String = ""
		if weapon.element_type != WeaponData.ElementType.NONE and weapon.element_power > 0.0:
			elem_text = " + %.0f %s" % [weapon.element_power, weapon.get_element_label()]
			
		var total_def: float = h_data.base_defense + weapon.defense_bonus
		var mitigation_pct: float = (1.0 - (100.0 / (100.0 + max(-50.0, total_def)))) * 100.0
		
		stats_label.text = (
			"[b]HP:[/b] %.0f   [b]ATK:[/b] %.0f%s\n" % [h_data.max_health, total_atk_raw, elem_text] +
			"[b]DEF:[/b] %.0f (%.0f%% Red.)   [b]CRIT:[/b] %.0f%%\n" % [total_def, mitigation_pct, weapon.affinity + float(w_inst.get("bonus_affinity", 0.0))] +
			"[b]ATK SPD:[/b] %.2fs   [b]MOVE SPD:[/b] %.0f" % [h_data.attack_cooldown, h_data.move_speed]
		)
		btn_full_stats.disabled = false
		
		btn_weapon_slot.disabled = false
		btn_weapon_slot.text = "%s\n(%s | ATK %.0f)" % [weapon.weapon_name, WeaponData.Sharpness.keys()[weapon.sharpness], weapon.attack_power]
		btn_weapon_slot.icon = weapon.icon
		btn_weapon_slot.expand_icon = true
		btn_weapon_slot.modulate = Color.WHITE
	else:
		stats_label.text = "[color=#ef4444][b]NO WEAPON EQUIPPED![/b]\nEquip a weapon below to calculate combat stats and deploy.[/color]"
		btn_full_stats.disabled = true
		btn_weapon_slot.disabled = false
		btn_weapon_slot.text = "CLICK TO EQUIP WEAPON!"
		btn_weapon_slot.icon = null
		btn_weapon_slot.modulate = Color("#f87171")
		
# Populate Trait Slots with real unlocked/locked status + hover tooltips!
	var pulls: int = GameManager.get_hunter_pull_count(h_id)
	for i in range(h_data.traits.size()):
		var t_res: TraitData = h_data.traits[i]
		if not t_res: continue
		var is_unlocked: bool = t_res.is_unlocked(pulls)
		
		var badge := Button.new()
		badge.custom_minimum_size = Vector2(56, 32)
		badge.text = t_res.trait_name.left(6) if is_unlocked else "LOCK(%d)" % t_res.required_dupes
		badge.modulate = Color("#fde047") if is_unlocked else Color("#64748b")
		badge.tooltip_text = "%s (%s)\n%s" % [
			t_res.trait_name,
			"UNLOCKED" if is_unlocked else "Requires %d Dupe(s)" % t_res.required_dupes,
			t_res.description
		]
		traits_row.add_child(badge)
		
	# Active Skill Info
	if h_data.active_skill:
		skill_label.text = "[color=#38bdf8][b]ACTIVE SKILL: %s[/b] (CD: %.0fs)[/color]\n%s" % [
			h_data.active_skill.skill_name, h_data.active_skill.cooldown, h_data.active_skill.description
		]
	else:
		skill_label.text = "[color=#94a3b8]No Active Skill[/color]"

# ==============================================================================
# PICKERS (HERO SELECTOR & WEAPON SELECTOR) & FULL STATS POPUP
# ==============================================================================

func open_hero_picker(slot_idx: int) -> void:
	picker_title.text = "SELECT HERO FOR SLOT %d" % (slot_idx + 1)
	for child in picker_list.get_children():
		child.queue_free()
		
	for h_id in GameManager.unlocked_hunters.keys():
		if GameManager.get_hunter_pull_count(h_id) <= 0:
			continue
		var h_data: HunterData = GameManager.get_hunter_data(h_id)
		if not h_data: continue
		
		var current_slot_of_hero: int = squad_slots.find(h_id)
		var tag: String = " (In Slot %d)" % (current_slot_of_hero + 1) if current_slot_of_hero != -1 else " (Available)"
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.icon = h_data.icon_portrait if h_data.icon_portrait else h_data.texture_idle
		btn.text = "  %s%s" % [h_data.hunter_name, tag]
		btn.pressed.connect(func():
			assign_hero_to_slot(slot_idx, h_id)
			picker_popup.visible = false
		)
		picker_list.add_child(btn)
		
	picker_popup.visible = true

func _on_weapon_slot_pressed() -> void:
	var h_id: String = squad_slots[selected_slot_index]
	var h_data: HunterData = GameManager.get_hunter_data(h_id)
	if not h_data or not h_data.default_weapon:
		return
		
	var allowed_cat: WeaponData.WeaponCategory = h_data.default_weapon.category
	picker_title.text = "EQUIP %s FOR %s" % [WeaponData.WeaponCategory.keys()[allowed_cat], h_data.hunter_name.to_upper()]
	
	for child in picker_list.get_children():
		child.queue_free()
		
	var current_uid: String = GameManager.equipped_weapons.get(h_id, "")
	
	for inst in GameManager.owned_weapon_instances:
		var uid: String = inst.get("uid", "")
		var w_data: WeaponData = GameManager.get_weapon_data(inst.get("weapon_id", ""))
		if not w_data or w_data.category != allowed_cat:
			continue
			
		var holder_id: String = GameManager.find_holder_of_instance(uid)
		var holder_tag: String = ""
		if uid == current_uid:
			holder_tag = " [EQUIPPED]"
		elif holder_id != "":
			var holder_data: HunterData = GameManager.get_hunter_data(holder_id)
			holder_tag = " [Held by %s]" % (holder_data.hunter_name if holder_data else holder_id)
			
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.icon = w_data.icon
		btn.text = "  %s (ATK %.0f | %s)%s" % [w_data.weapon_name, w_data.attack_power, WeaponData.Sharpness.keys()[w_data.sharpness], holder_tag]
		btn.modulate = Color("#fde047") if uid == current_uid else Color.WHITE
		
		btn.pressed.connect(func():
			GameManager.equip_weapon_instance_to_hunter(h_id, uid)
			GameManager.save_game()
			picker_popup.visible = false
			refresh_all()
		)
		picker_list.add_child(btn)
		
	picker_popup.visible = true

func _on_full_stats_pressed() -> void:
	var h_id: String = squad_slots[selected_slot_index]
	var h_data: HunterData = GameManager.get_hunter_data(h_id)
	var w: WeaponData = GameManager.get_equipped_weapon_for_hunter(h_id)
	var inst: Dictionary = GameManager.get_equipped_weapon_instance(h_id)
	if not h_data or not w: return
	
	var b_atk: float = float(inst.get("bonus_attack", 0.0))
	var sharp_m: float = w.get_sharpness_multiplier()
	var final_phys: float = (h_data.base_attack + w.attack_power + b_atk) * sharp_m
	var total_def: float = h_data.base_defense + w.defense_bonus
	var dmg_taken_pct: float = (100.0 / (100.0 + max(-50.0, total_def))) * 100.0
	var revive_time: float = h_data.max_health / max(1.0, h_data.revive_regen_rate)
	
	full_stats_body.text = (
		"[b]PHYSICAL ATTACK FORMULA:[/b]\n" +
		"(Base %.0f + Weapon %.0f) x Sharpness %.2f = [color=#fde047]%.0f Raw[/color]\n" % [h_data.base_attack, w.attack_power + b_atk, sharp_m, final_phys] +
		"Damage Type: %s  |  Stun Power: %.0f\n\n" % [WeaponData.DamageType.keys()[w.damage_type], w.stun_power] +
		"[b]DEFENSE & SURVIVAL:[/b]\n" +
		"Total DEF: %.0f (Base %.0f + Wpn %.0f) -> Takes [color=#38bdf8]%.1f%%[/color] damage\n" % [total_def, h_data.base_defense, w.defense_bonus, dmg_taken_pct] +
		"Revive Time if Fainted: [color=#4ade80]%.1f seconds[/color] (%.0f HP/s)\n\n" % [revive_time, h_data.revive_regen_rate] +
		"[b]RANGE & SPEED:[/b]\n" +
		"Attack Range: %.0f - %.0f px  |  Cooldown: %.2fs" % [h_data.min_attack_range, h_data.max_attack_range, h_data.attack_cooldown]
	)
	full_stats_popup.visible = true

# ==============================================================================
# SQUAD MANIPULATION & DEPLOY VALIDATION
# ==============================================================================

func assign_hero_to_slot(slot_idx: int, hunter_id: String) -> void:
	# If hero was already in another slot, swap cleanly so there are never duplicate hunters in battle!
	var prev_slot: int = squad_slots.find(hunter_id)
	if prev_slot != -1 and prev_slot != slot_idx:
		squad_slots[prev_slot] = squad_slots[slot_idx]
	squad_slots[slot_idx] = hunter_id
	refresh_all()

func remove_hero_from_slot(slot_idx: int) -> void:
	squad_slots[slot_idx] = ""
	refresh_all()

func validate_start_mission_button() -> void:
	var active_count: int = 0
	var missing_weapon_hero: String = ""
	
	for h_id in squad_slots:
		if h_id != "":
			active_count += 1
			if not GameManager.has_weapon_equipped(h_id):
				var hd: HunterData = GameManager.get_hunter_data(h_id)
				missing_weapon_hero = hd.hunter_name if hd else h_id
				break
				
	if active_count == 0:
		btn_start_mission.disabled = true
		btn_start_mission.text = "ADD AT LEAST 1 HERO!"
		btn_start_mission.modulate = Color("#f87171")
	elif missing_weapon_hero != "":
		btn_start_mission.disabled = true
		btn_start_mission.text = "EQUIP %s'S WEAPON!" % missing_weapon_hero.to_upper()
		btn_start_mission.modulate = Color("#f87171")
	else:
		btn_start_mission.disabled = false
		btn_start_mission.text = "START MISSION (%d HEROES)" % active_count
		btn_start_mission.modulate = Color("#4ade80")

func _on_optimize_pressed() -> void:
	GameManager.optimize_squad_equipment(squad_slots)
	refresh_all()

func _on_start_mission_pressed() -> void:
	var final_squad: Array[String] = []
	for h_id in squad_slots:
		if h_id != "":
			final_squad.append(h_id)
			
	if final_squad.is_empty():
		return
		
	GameManager.active_squad_ids = final_squad
	GameManager.save_game()
	visible = false
	mission_started.emit()
