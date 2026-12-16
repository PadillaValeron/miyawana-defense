class_name KitchenPanel
extends Control

signal closed

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var active_meal_label: Label = $Window/Margin/MainVBox/Header/ActiveMealLabel
@onready var tab_cook: Button = $Window/Margin/MainVBox/ModeTabs/TabCook
@onready var tab_cookbook: Button = $Window/Margin/MainVBox/ModeTabs/TabCookbook

# View 1: Cooking Pot
@onready var cook_view: HBoxContainer = $Window/Margin/MainVBox/CookView
@onready var ingredients_grid: GridContainer = $Window/Margin/MainVBox/CookView/IngredientsScroll/IngredientsGrid
@onready var btn_slot_a: Button = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/PotSlotsRow/BtnSlotA
@onready var btn_slot_b: Button = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/PotSlotsRow/BtnSlotB
@onready var preview_label: RichTextLabel = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/PreviewLabel
@onready var lucky_label: Label = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/LuckyLabel
@onready var btn_cook: Button = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/BtnCook
@onready var result_label: RichTextLabel = $Window/Margin/MainVBox/CookView/CookingPotPanel/PotMargin/PotVBox/ResultLabel

# View 2: Recipe Codex
@onready var cookbook_view: HBoxContainer = $Window/Margin/MainVBox/CookbookView
@onready var cookbook_grid: GridContainer = $Window/Margin/MainVBox/CookbookView/CookbookScroll/CookbookGrid
@onready var cookbook_detail_body: RichTextLabel = $Window/Margin/MainVBox/CookbookView/CookbookDetailPanel/DetMargin/CookbookDetailBody

var selected_slot_a: MaterialData = null
var selected_slot_b: MaterialData = null

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	tab_cook.pressed.connect(func(): switch_mode(0))
	tab_cookbook.pressed.connect(func(): switch_mode(1))
	
	btn_slot_a.pressed.connect(func():
		selected_slot_a = null
		refresh_cook_view()
	)
	btn_slot_b.pressed.connect(func():
		selected_slot_b = null
		refresh_cook_view()
	)
	btn_cook.pressed.connect(_on_cook_pressed)
	
	open_panel()

func open_panel() -> void:
	visible = true
	selected_slot_a = null
	selected_slot_b = null
	result_label.text = ""
	switch_mode(0)

func close_panel() -> void:
	visible = false
	closed.emit()

func switch_mode(mode: int) -> void:
	cook_view.visible = (mode == 0)
	cookbook_view.visible = (mode == 1)
	tab_cook.modulate = Color("#fde047") if mode == 0 else Color.WHITE
	tab_cookbook.modulate = Color("#fde047") if mode == 1 else Color.WHITE
	
	refresh_header()
	if mode == 0:
		refresh_cook_view()
	else:
		refresh_cookbook_view()

func refresh_header() -> void:
	var active: MealData = GameManager.get_meal_data(GameManager.active_meal_id)
	if active:
		var lucky_tag: String = " [LUCKY x1.5!]" if GameManager.active_meal_is_lucky else ""
		active_meal_label.text = "Active Buff: %s%s" % [active.meal_name, lucky_tag]
		active_meal_label.modulate = Color("#4ade80") if not active.is_bad_dish else Color("#f87171")
	else:
		active_meal_label.text = "Active Buff: None"
		active_meal_label.modulate = Color("#94a3b8")
		
	tab_cookbook.text = "RECIPE CODEX (%d/%d)" % [GameManager.discovered_meals.size(), GameManager.meal_catalog.size()]

# ==============================================================================
# VIEW 1: INGREDIENT PICKER & WOK COOKING
# ==============================================================================

func refresh_cook_view() -> void:
	refresh_header()
	lucky_label.text = "Lucky Meal Chance: %.0f%%" % (GameManager.get_lucky_meal_chance() * 100.0)
	
	# 1. Populate ONLY edible materials owned (No Ores, no Monster Parts!)
	for child in ingredients_grid.get_children():
		child.queue_free()
		
	for mat_id in GameManager.materials_inventory.keys():
		var count: int = GameManager.get_material_count(mat_id)
		if count <= 0: continue
		var mat: MaterialData = GameManager.get_material_data(mat_id)
		if not mat or not GameManager.is_edible_category(mat.category):
			continue
			
		# Account for how many are currently sitting inside Slot A or Slot B!
		var reserved: int = 0
		if selected_slot_a == mat: reserved += 1
		if selected_slot_b == mat: reserved += 1
		var available: int = count - reserved
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(130, 88)
		btn.disabled = (available <= 0)
		btn.text = "%s\nx%d" % [mat.material_name, available]
		if mat.icon:
			btn.icon = mat.icon
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.pressed.connect(func(): on_ingredient_clicked(mat))
		ingredients_grid.add_child(btn)
		
	# 2. Update Pot Slots A & B
	update_pot_slot_btn(btn_slot_a, selected_slot_a, "SLOT 1")
	update_pot_slot_btn(btn_slot_b, selected_slot_b, "SLOT 2")
	
	# 3. Update Recipe Forecast & Cook Button
	if selected_slot_a and selected_slot_b:
		btn_cook.disabled = false
		var match_meal: MealData = GameManager.find_meal_recipe(selected_slot_a.id, selected_slot_b.id)
		if match_meal and GameManager.discovered_meals.has(match_meal.id):
			preview_label.text = "[b]Forecast:[/b] [color=#fde047]%s[/color]\n%s" % [match_meal.meal_name, format_meal_stats(match_meal, false)]
		else:
			preview_label.text = "[b]Forecast:[/b] [color=#c084fc]??? (Undiscovered Dish!)[/color]\nCook it to discover the recipe & unlock a Permanent Micro-Buff!"
	else:
		btn_cook.disabled = true
		preview_label.text = "[color=#94a3b8]Pick 2 ingredients from the left to see what cooks![/color]"

func update_pot_slot_btn(btn: Button, mat: MaterialData, empty_text: String) -> void:
	if mat:
		btn.text = mat.material_name
		btn.icon = mat.icon
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.modulate = Color("#fde047")
	else:
		btn.text = empty_text
		btn.icon = null
		btn.modulate = Color.WHITE

func on_ingredient_clicked(mat: MaterialData) -> void:
	if not selected_slot_a:
		selected_slot_a = mat
	elif not selected_slot_b:
		selected_slot_b = mat
	else:
		# Replace Slot B if both already full
		selected_slot_b = mat
	result_label.text = ""
	refresh_cook_view()

func _on_cook_pressed() -> void:
	if not selected_slot_a or not selected_slot_b:
		return
	var outcome: Dictionary = GameManager.cook_meal(selected_slot_a.id, selected_slot_b.id)
	if outcome.is_empty():
		return
		
	var meal: MealData = outcome["meal"]
	var is_lucky: bool = outcome["is_lucky"]
	var is_new: bool = outcome["is_new_discovery"]
	
	selected_slot_a = null
	selected_slot_b = null
	
	var msg: String = ""
	if is_lucky:
		msg += "[color=#fde047][b]*** LUCKY MEAL PROC! (x1.5 POWER!) ***[/b][/color]\n"
	elif meal.is_bad_dish:
		msg += "[color=#f87171][b]UH OH... DUBIOUS FOOD![/b][/color]\n"
		
	msg += "[b]%s[/b]\n%s" % [meal.meal_name, format_meal_stats(meal, is_lucky)]
	
	if is_new:
		msg += "\n[color=#4ade80][b]NEW RECIPE DISCOVERED! Permanent Guild Micro-Buff: +%.0f HP, +%.1f ATK, +%.1f DEF![/b][/color]" % [
			meal.perm_hp_flat, meal.perm_atk_flat, meal.perm_def_flat
		]
	result_label.text = msg
	
	# Punchy wok bounce!
	btn_cook.pivot_offset = btn_cook.size * 0.5
	var pop := create_tween()
	btn_cook.scale = Vector2(1.15, 0.85)
	pop.tween_property(btn_cook, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	
	refresh_cook_view()

# ==============================================================================
# VIEW 2: RECIPE CODEX
# ==============================================================================

func refresh_cookbook_view() -> void:
	for child in cookbook_grid.get_children():
		child.queue_free()
		
	cookbook_detail_body.text = "[color=#94a3b8]Select a dish to inspect its recipe and buffs.\n\n[b]Total Permanent Cooking Micro-Buffs:[/b]\n+%.0f HP  |  +%.1f Base ATK  |  +%.1f Base DEF[/color]" % [
		GameManager.perm_bonus_hp, GameManager.perm_bonus_atk, GameManager.perm_bonus_def
	]
	
	for meal in GameManager.meal_catalog:
		if not meal: continue
		var unlocked: bool = GameManager.discovered_meals.has(meal.id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(140, 88)
		btn.text = meal.meal_name if unlocked else "???"
		btn.modulate = Color("#fde047") if unlocked else Color("#64748b")
		if unlocked and meal.icon:
			btn.icon = meal.icon
			btn.expand_icon = true
		btn.pressed.connect(func(): show_cookbook_details(meal, unlocked))
		cookbook_grid.add_child(btn)

func show_cookbook_details(meal: MealData, unlocked: bool) -> void:
	if not unlocked:
		cookbook_detail_body.text = "[b]??? (Undiscovered Recipe)[/b]\n\nExperiment with combinations in the Wok to unlock this dish and gain its permanent Guild Micro-Buff!"
		return
	var ing_a: String = meal.ingredient_a.material_name if meal.ingredient_a else "?"
	var ing_b: String = meal.ingredient_b.material_name if meal.ingredient_b else "?"
	cookbook_detail_body.text = (
		"[color=#fde047][b]%s[/b][/color]\n" % meal.meal_name +
		"[i]\"%s\"[/i]\n\n" % meal.description +
		"[b]Recipe:[/b] %s + %s\n\n" % [ing_a, ing_b] +
		"[b]Next-Mission Effects:[/b]\n%s\n\n" % format_meal_stats(meal, false) +
		"[color=#4ade80][b]Discovery Bonus:[/b] +%.0f HP, +%.1f ATK, +%.1f DEF[/color]" % [meal.perm_hp_flat, meal.perm_atk_flat, meal.perm_def_flat]
	)

func format_meal_stats(meal: MealData, is_lucky: bool) -> String:
	var m: float = 1.5 if is_lucky else 1.0
	var parts: Array[String] = []
	if meal.hp_bonus_pct != 0.0: parts.append("%+.0f%% HP" % (meal.hp_bonus_pct * m * 100.0))
	if meal.atk_bonus_pct != 0.0: parts.append("%+.0f%% ATK" % (meal.atk_bonus_pct * m * 100.0))
	if meal.def_bonus_flat != 0.0: parts.append("%+.0f DEF" % (meal.def_bonus_flat * m))
	if meal.move_speed_pct != 0.0: parts.append("%+.0f%% Move Spd" % (meal.move_speed_pct * m * 100.0))
	if meal.atk_cooldown_reduction_pct != 0.0: parts.append("%+.0f%% Atk Spd" % (meal.atk_cooldown_reduction_pct * m * 100.0))
	if meal.crit_chance_bonus != 0.0: parts.append("%+.0f%% Crit" % (meal.crit_chance_bonus * m))
	if meal.revive_speed_pct != 0.0: parts.append("%+.0f%% Revive Spd" % (meal.revive_speed_pct * m * 100.0))
	if meal.dodge_chance > 0.0: parts.append("%.0f%% Dodge" % (meal.dodge_chance * (1.35 if is_lucky else 1.0) * 100.0))
	if meal.grants_guts: parts.append("GUTS (Survive fatal hit at 1 HP!)")
	return ", ".join(parts)
