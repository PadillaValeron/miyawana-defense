class_name ForgePanel
extends Control

signal closed

var current_filter: int = -1
var selected_weapon: WeaponData = null

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var tab_all: Button = $Window/Margin/MainVBox/TabBar/TabAll
@onready var tab_gs: Button = $Window/Margin/MainVBox/TabBar/TabGS
@onready var tab_db: Button = $Window/Margin/MainVBox/TabBar/TabDB
@onready var tab_hammer: Button = $Window/Margin/MainVBox/TabBar/TabHammer
@onready var tab_bow: Button = $Window/Margin/MainVBox/TabBar/TabBow

@onready var item_grid: GridContainer = $Window/Margin/MainVBox/ContentSplit/ScrollList/ItemGrid
@onready var detail_icon: TextureRect = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailIcon
@onready var detail_title: Label = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailTitle
@onready var detail_subtitle: Label = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailSubtitle
@onready var detail_body: RichTextLabel = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailBody
@onready var recipe_label: RichTextLabel = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/RecipeLabel
@onready var btn_craft: Button = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/ActionButtons/BtnCraft
@onready var btn_equip: Button = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/ActionButtons/BtnEquip

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	tab_all.pressed.connect(func(): switch_filter(-1))
	tab_gs.pressed.connect(func(): switch_filter(WeaponData.WeaponCategory.GREATSWORD))
	tab_db.pressed.connect(func(): switch_filter(WeaponData.WeaponCategory.DUAL_BLADES))
	tab_hammer.pressed.connect(func(): switch_filter(WeaponData.WeaponCategory.HAMMER))
	tab_bow.pressed.connect(func(): switch_filter(WeaponData.WeaponCategory.BOW))
	
	btn_craft.pressed.connect(_on_craft_pressed)
	btn_equip.pressed.connect(_on_equip_pressed)
	
	switch_filter(-1)

func open_panel() -> void:
	visible = true
	switch_filter(current_filter)

func close_panel() -> void:
	visible = false
	closed.emit()

func switch_filter(category_filter: int) -> void:
	current_filter = category_filter
	
	tab_all.modulate    = Color("#fde047") if category_filter == -1 else Color.WHITE
	tab_gs.modulate     = Color("#fde047") if category_filter == WeaponData.WeaponCategory.GREATSWORD else Color.WHITE
	tab_db.modulate     = Color("#fde047") if category_filter == WeaponData.WeaponCategory.DUAL_BLADES else Color.WHITE
	tab_hammer.modulate = Color("#fde047") if category_filter == WeaponData.WeaponCategory.HAMMER else Color.WHITE
	tab_bow.modulate    = Color("#fde047") if category_filter == WeaponData.WeaponCategory.BOW else Color.WHITE
	
	populate_forge_list()
	if selected_weapon and (category_filter == -1 or selected_weapon.category == category_filter):
		show_weapon_details(selected_weapon)
	else:
		clear_details()

func clear_details() -> void:
	selected_weapon = null
	detail_icon.visible = false
	detail_title.text = "Select a Blueprint"
	detail_subtitle.text = ""
	detail_body.text = "Pick any weapon on the left to inspect its combat stats and forging materials."
	recipe_label.text = ""
	btn_craft.disabled = true
	btn_craft.text = "CRAFT"
	btn_equip.disabled = true
	btn_equip.text = "EQUIP"

func populate_forge_list() -> void:
	for child in item_grid.get_children():
		child.queue_free()
		
	for w in GameManager.weapon_catalog:
		if not w:
			continue
		if current_filter != -1 and w.category != current_filter:
			continue
			
		var owned_count: int = GameManager.get_owned_count_of_weapon(w.id)
		var can_craft: bool = GameManager.can_afford_recipe(w.craft_cost_zenny, w.craft_materials)
		
		var status_tag: String = ""
		var tint: Color = Color.WHITE
		
		if owned_count > 0 and can_craft:
			status_tag = "Owned: x%d | Craft!" % owned_count
			tint = Color("#4ade80")
		elif owned_count > 0:
			status_tag = "Owned: x%d" % owned_count
			tint = Color("#38bdf8")
		elif can_craft:
			status_tag = "READY TO CRAFT"
			tint = Color("#4ade80")
		else:
			status_tag = "%d Zenny" % w.craft_cost_zenny
			tint = Color("#94a3b8")
			
		var slot: Button = create_weapon_slot(w.weapon_name, status_tag, w.icon, tint)
		slot.pressed.connect(func(): show_weapon_details(w))
		item_grid.add_child(slot)

func show_weapon_details(w: WeaponData) -> void:
	selected_weapon = w
	detail_icon.visible = (w.icon != null)
	detail_icon.texture = w.icon
	detail_title.text = w.weapon_name
	
	var cat_name: String = WeaponData.WeaponCategory.keys()[w.category]
	var dmg_type: String = WeaponData.DamageType.keys()[w.damage_type]
	var sharp_name: String = WeaponData.Sharpness.keys()[w.sharpness]
	var owned_count: int = GameManager.get_owned_count_of_weapon(w.id)
	
	detail_subtitle.text = "%s (%s)  |  Sharpness: %s (x%.2f)  |  Owned: x%d" % [cat_name, dmg_type, sharp_name, w.get_sharpness_multiplier(), owned_count]
	
	var elem_str: String = "None"
	if w.element_type != WeaponData.ElementType.NONE and w.element_power > 0.0:
		elem_str = "%s (+%.0f)" % [w.get_element_label(), w.element_power]
		
	detail_body.text = (
		"[b]Attack Power:[/b] %.0f   [b]Affinity:[/b] %.0f%%\n" % [w.attack_power, w.affinity] +
		"[b]Element:[/b] %s   [b]Defense:[/b] +%.0f   [b]Stun:[/b] %.0f" % [elem_str, w.defense_bonus, w.stun_power]
	)
	
	# Always show recipe so player can craft multiple copies!
	var zenny_color: String = "#4ade80" if GameManager.zenny >= w.craft_cost_zenny else "#ef4444"
	var rec_text: String = "[b]FORGE RECIPE:[/b]\n"
	rec_text += "[color=%s]• Zenny: %d / %d[/color]\n" % [zenny_color, GameManager.zenny, w.craft_cost_zenny]
	
	for mat_id in w.craft_materials.keys():
		var req_amt: int = int(w.craft_materials[mat_id])
		var owned_amt: int = GameManager.get_material_count(mat_id)
		var mat_data: MaterialData = GameManager.get_material_data(mat_id)
		var mat_name: String = mat_data.material_name if mat_data else mat_id
		var mat_color: String = "#4ade80" if owned_amt >= req_amt else "#ef4444"
		rec_text += "[color=%s]• %s: %d / %d[/color]\n" % [mat_color, mat_name, owned_amt, req_amt]
		
	recipe_label.text = rec_text
	
	# Craft button is ALWAYS available if player can afford another copy!
	var can_afford: bool = GameManager.can_afford_recipe(w.craft_cost_zenny, w.craft_materials)
	btn_craft.disabled = not can_afford
	btn_craft.text = "HAMMER & CRAFT!" if can_afford else "MISSING MATS"
	
	update_equip_button_state(w, owned_count)

func update_equip_button_state(w: WeaponData, owned_count: int) -> void:
	if owned_count <= 0:
		btn_equip.disabled = true
		btn_equip.text = "CRAFT FIRST"
		return
		
	var compatible_hunter: HunterData = find_compatible_hunter(w)
	if not compatible_hunter:
		btn_equip.disabled = true
		btn_equip.text = "NO COMPATIBLE HUNTER"
		return
		
	var current_eq: WeaponData = GameManager.get_equipped_weapon_for_hunter(compatible_hunter.id)
	if current_eq and current_eq.id == w.id:
		btn_equip.disabled = true
		btn_equip.text = "EQUIPPED (%s)" % compatible_hunter.hunter_name
	else:
		btn_equip.disabled = false
		btn_equip.text = "EQUIP TO %s" % compatible_hunter.hunter_name.to_upper()

func find_compatible_hunter(w: WeaponData) -> HunterData:
	for h_id in GameManager.unlocked_hunters.keys():
		var h: HunterData = GameManager.get_hunter_data(h_id)
		if h and h.default_weapon and h.default_weapon.category == w.category:
			return h
	return null

func find_free_instance_uid(weapon_id: String) -> String:
	# Prefer an unequipped copy first, otherwise return the first matching copy
	var fallback_uid: String = ""
	for inst in GameManager.owned_weapon_instances:
		if inst.get("weapon_id", "") == weapon_id:
			var uid: String = inst.get("uid", "")
			if fallback_uid == "": fallback_uid = uid
			if GameManager.find_holder_of_instance(uid) == "":
				return uid
	return fallback_uid

func _on_craft_pressed() -> void:
	if not selected_weapon:
		return
	if GameManager.consume_recipe(selected_weapon.craft_cost_zenny, selected_weapon.craft_materials):
		GameManager.add_owned_weapon(selected_weapon.id)
		GameManager.save_game()
		
		var pop: Tween = btn_craft.create_tween()
		detail_title.modulate = Color(3.0, 2.5, 1.0)
		pop.tween_property(detail_title, "modulate", Color.WHITE, 0.3)
		
		populate_forge_list()
		show_weapon_details(selected_weapon)

func _on_equip_pressed() -> void:
	if not selected_weapon:
		return
	var target_hunter: HunterData = find_compatible_hunter(selected_weapon)
	var free_uid: String = find_free_instance_uid(selected_weapon.id)
	if target_hunter and free_uid != "":
		GameManager.equip_weapon_instance_to_hunter(target_hunter.id, free_uid)
		GameManager.save_game()
		populate_forge_list()
		show_weapon_details(selected_weapon)

func create_weapon_slot(title_text: String, badge_text: String, icon_tex: Texture2D, tint_color: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(150.0, 120.0)
	
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vbox)
	
	if icon_tex:
		var tex_rect := TextureRect.new()
		tex_rect.texture = icon_tex
		tex_rect.custom_minimum_size = Vector2(54.0, 54.0)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(tex_rect)
	else:
		var color_box := ColorRect.new()
		color_box.color = tint_color
		color_box.custom_minimum_size = Vector2(38.0, 38.0)
		color_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		color_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(color_box)
		
	var name_lbl := Label.new()
	name_lbl.text = title_text
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.modulate = tint_color
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)
	
	var badge_lbl := Label.new()
	badge_lbl.text = badge_text
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 12)
	badge_lbl.modulate = Color("#cbd5e1")
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge_lbl)
	
	return btn
