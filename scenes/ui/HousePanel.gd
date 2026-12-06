class_name HousePanel
extends Control

signal closed

enum Tab { MATERIALS, WEAPONS, HUNTERS }

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var tab_materials: Button = $Window/Margin/MainVBox/TabBar/TabMaterials
@onready var tab_weapons: Button = $Window/Margin/MainVBox/TabBar/TabWeapons
@onready var tab_hunters: Button = $Window/Margin/MainVBox/TabBar/TabHunters

@onready var item_grid: GridContainer = $Window/Margin/MainVBox/ContentSplit/ScrollList/ItemGrid
@onready var detail_icon: TextureRect = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailIcon
@onready var detail_title: Label = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailTitle
@onready var detail_subtitle: Label = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailSubtitle
@onready var detail_body: RichTextLabel = $Window/Margin/MainVBox/ContentSplit/DetailPanel/DetailMargin/DetailVBox/DetailBody

var current_tab: Tab = Tab.MATERIALS

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	tab_materials.pressed.connect(func(): switch_tab(Tab.MATERIALS))
	tab_weapons.pressed.connect(func(): switch_tab(Tab.WEAPONS))
	tab_hunters.pressed.connect(func(): switch_tab(Tab.HUNTERS))
	switch_tab(Tab.MATERIALS)

func open_panel() -> void:
	visible = true
	switch_tab(current_tab)

func close_panel() -> void:
	visible = false
	closed.emit()

func switch_tab(tab: Tab) -> void:
	current_tab = tab
	tab_materials.modulate = Color("#fde047") if tab == Tab.MATERIALS else Color.WHITE
	tab_weapons.modulate   = Color("#fde047") if tab == Tab.WEAPONS else Color.WHITE
	tab_hunters.modulate   = Color("#fde047") if tab == Tab.HUNTERS else Color.WHITE
	clear_grid()
	clear_details()
	match tab:
		Tab.MATERIALS: populate_materials()
		Tab.WEAPONS:   populate_weapons()
		Tab.HUNTERS:   populate_hunters()

func clear_grid() -> void:
	for child in item_grid.get_children():
		child.queue_free()

func clear_details() -> void:
	detail_icon.texture = null
	detail_icon.visible = false
	detail_title.text = "Select an item"
	detail_subtitle.text = ""
	detail_body.text = "Click any entry on the left to inspect its stats, lore, or details."

func populate_materials() -> void:
	var has_any: bool = false
	for mat_id in GameManager.materials_inventory.keys():
		var count: int = GameManager.get_material_count(mat_id)
		if count <= 0: continue
		var mat_data: MaterialData = GameManager.get_material_data(mat_id)
		if not mat_data: continue
		has_any = true
		
		var rarity_color: Color = get_rarity_color(mat_data.rarity)
		var slot: Button = create_slot_button(mat_data.material_name, "x%d" % count, mat_data.icon, rarity_color)
		slot.pressed.connect(func(): show_material_details(mat_data, count))
		item_grid.add_child(slot)
		
	if not has_any:
		detail_title.text = "Storage Chest is Empty"
		detail_body.text = "[color=#94a3b8]No monster materials collected yet! Head out to battle to gather Dummy Timber, Apex Cores, and Zenny.[/color]"

func show_material_details(mat: MaterialData, count: int) -> void:
	detail_icon.visible = (mat.icon != null)
	detail_icon.texture = mat.icon
	detail_title.text = mat.material_name
	detail_title.modulate = get_rarity_color(mat.rarity)
	var rarity_name: String = MaterialData.Rarity.keys()[mat.rarity]
	detail_subtitle.text = "Rarity: %s  |  Owned: x%d" % [rarity_name, count]
	detail_body.text = "%s\n\n[color=#fde047]Sell Value:[/color] %d Zenny each" % [mat.description, mat.sell_value]

func populate_weapons() -> void:
	if GameManager.owned_weapon_instances.is_empty():
		detail_title.text = "No Weapons Owned"
		return
		
	for inst in GameManager.owned_weapon_instances:
		var uid: String = inst.get("uid", "")
		var w_data: WeaponData = GameManager.get_weapon_data(inst.get("weapon_id", ""))
		if not w_data:
			continue
		var holder_id: String = GameManager.find_holder_of_instance(uid)
		var holder_name: String = ""
		if holder_id != "":
			var h_data: HunterData = GameManager.get_hunter_data(holder_id)
			holder_name = h_data.hunter_name if h_data else holder_id
			
		var upg: int = int(inst.get("upgrade_level", 0))
		var title_str: String = w_data.weapon_name if upg == 0 else "%s +%d" % [w_data.weapon_name, upg]
		var sub_tag: String = "Equipped" if holder_name != "" else "In Chest"
		var tint: Color = Color("#38bdf8") if holder_name != "" else Color.WHITE
		
		var slot: Button = create_slot_button(title_str, sub_tag, w_data.icon, tint)
		slot.pressed.connect(func(): show_weapon_details(w_data, inst, holder_name))
		item_grid.add_child(slot)

func show_weapon_details(w: WeaponData, inst: Dictionary, holder_name: String) -> void:
	detail_icon.visible = (w.icon != null)
	detail_icon.texture = w.icon
	var upg: int = int(inst.get("upgrade_level", 0))
	detail_title.text = w.weapon_name if upg == 0 else "%s +%d" % [w.weapon_name, upg]
	detail_title.modulate = Color.WHITE
	
	var dmg_type: String = WeaponData.DamageType.keys()[w.damage_type]
	var sharp_name: String = WeaponData.Sharpness.keys()[w.sharpness]
	var cat_name: String = WeaponData.WeaponCategory.keys()[w.category]
	detail_subtitle.text = "%s (%s)  |  %s" % [cat_name, dmg_type, ("Equipped by " + holder_name) if holder_name != "" else "Stored in Chest"]
	
	var total_atk: float = w.attack_power + float(inst.get("bonus_attack", 0.0))
	var total_aff: float = w.affinity + float(inst.get("bonus_affinity", 0.0))
	var elem_str: String = "None"
	if w.element_type != WeaponData.ElementType.NONE and w.element_power > 0.0:
		elem_str = "%s (+%.0f)" % [w.get_element_label(), w.element_power]
		
	detail_body.text = (
		"[b]Attack Power:[/b] %.0f   [b]Sharpness:[/b] %s (x%.2f)\n" % [total_atk, sharp_name, w.get_sharpness_multiplier()] +
		"[b]Element:[/b] %s   [b]Affinity:[/b] %.0f%%\n" % [elem_str, total_aff] +
		"[b]Defense Bonus:[/b] +%.0f   [b]Stun Power:[/b] %.0f" % [w.defense_bonus, w.stun_power]
	)

func populate_hunters() -> void:
	for h_id in GameManager.unlocked_hunters.keys():
		var pulls: int = GameManager.get_hunter_pull_count(h_id)
		var h_data: HunterData = GameManager.get_hunter_data(h_id)
		if not h_data or pulls <= 0: continue
		var portrait: Texture2D = h_data.icon_portrait if h_data.icon_portrait else h_data.texture_idle
		var in_squad: bool = GameManager.active_squad_ids.has(h_id)
		var sub_tag: String = "IN SQUAD" if in_squad else ("Dupes: %d" % (pulls - 1))
		var tint: Color = Color("#fde047") if in_squad else Color.WHITE
		var slot: Button = create_slot_button(h_data.hunter_name, sub_tag, portrait, tint)
		slot.pressed.connect(func(): show_hunter_details(h_data, pulls))
		item_grid.add_child(slot)

func show_hunter_details(h: HunterData, pulls: int) -> void:
	var portrait: Texture2D = h.icon_portrait if h.icon_portrait else h.texture_idle
	detail_icon.visible = (portrait != null)
	detail_icon.texture = portrait
	detail_title.text = h.hunter_name
	detail_title.modulate = Color("#fde047")
	
	var equipped: WeaponData = GameManager.get_equipped_weapon_for_hunter(h.id)
	var weapon_name: String = equipped.weapon_name if equipped else "None"
	var skill_name: String = h.active_skill.skill_name if h.active_skill else "None"
	detail_subtitle.text = "Copies Pulled: %d (Dupes: %d)  |  Weapon: %s" % [pulls, max(0, pulls - 1), weapon_name]
	
	detail_body.text = (
		"[color=#cbd5e1][i]\"%s\"[/i][/color]\n\n" % h.lore_description +
		"[b]Max HP:[/b] %.0f   [b]Base ATK:[/b] %.0f   [b]Base DEF:[/b] %.0f\n" % [h.max_health, h.base_attack, h.base_defense] +
		"[b]Speed:[/b] %.0f   [b]Range:[/b] %.0f - %.0f\n\n" % [h.move_speed, h.min_attack_range, h.max_attack_range] +
		"[color=#38bdf8][b]Active Skill:[/b] %s[/color]\n" % skill_name +
		(h.active_skill.description if h.active_skill else "")
	)

func create_slot_button(title_text: String, badge_text: String, icon_tex: Texture2D, tint_color: Color) -> Button:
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
		color_box.custom_minimum_size = Vector2(40.0, 40.0)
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
	badge_lbl.modulate = Color("#94a3b8")
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge_lbl)
	return btn

func get_rarity_color(rarity: MaterialData.Rarity) -> Color:
	match rarity:
		MaterialData.Rarity.UNCOMMON:  return Color("#4ade80")
		MaterialData.Rarity.RARE:      return Color("#38bdf8")
		MaterialData.Rarity.APEX_DROP: return Color("#c084fc")
	return Color("#f8fafc")
