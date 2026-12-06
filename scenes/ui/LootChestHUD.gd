class_name LootChestHUD
extends Control

@export var texture_chest_closed: Texture2D
@export var texture_chest_open: Texture2D

@onready var loot_list: VBoxContainer = $LootList
@onready var chest_wrapper: Control = $ChestWrapper
@onready var chest_icon: TextureRect = $ChestWrapper/ChestIcon

var chest_rest_pos_x: float = 295.0
var chest_hidden_pos_x: float = 420.0

var is_chest_shown: bool = false
var is_chest_open: bool = false
var is_text_fading: bool = false
var inactivity_timer: float = 0.0

const TEXT_FADE_DELAY: float = 2.2  # Text fades out first
const CHEST_HIDE_DELAY: float = 3.0 # Closed chest slides away cleanly after closing!

# Tracks live accumulated entries: { "zenny": { "count": 45, "label": Label } }
var active_rows: Dictionary = {}

func _ready() -> void:
	chest_rest_pos_x = chest_wrapper.position.x
	chest_hidden_pos_x = chest_rest_pos_x + 130.0
	chest_wrapper.position.x = chest_hidden_pos_x
	chest_wrapper.modulate.a = 0.0
	
	# Start strictly closed
	is_chest_open = false
	if chest_icon and texture_chest_closed:
		chest_icon.texture = texture_chest_closed

func _process(delta: float) -> void:
	if not is_chest_shown:
		return
		
	inactivity_timer += delta
	
	# Step 1: Fade out ticker list and snap chest shut
	if inactivity_timer >= TEXT_FADE_DELAY and not is_text_fading:
		fade_out_ticker_list()
		
	# Step 2: Slide closed chest off-screen & save JSON
	if inactivity_timer >= CHEST_HIDE_DELAY:
		hide_chest()

func get_chest_target_screen_pos() -> Vector2:
	return global_position + Vector2(chest_rest_pos_x + (chest_wrapper.size.x * 0.5), chest_wrapper.position.y + (chest_wrapper.size.y * 0.5))

func set_chest_open(open: bool) -> void:
	if is_chest_open == open:
		return
	is_chest_open = open
	if chest_icon:
		chest_icon.texture = texture_chest_open if open else texture_chest_closed

func wake_up_chest() -> void:
	inactivity_timer = 0.0
	is_text_fading = false
	loot_list.modulate.a = 1.0
	
	if not is_chest_shown:
		is_chest_shown = true
		set_chest_open(false) # Slides in closed first!
		var tween: Tween = create_tween().set_parallel(true)
		tween.set_ignore_time_scale(true)
		tween.tween_property(chest_wrapper, "position:x", chest_rest_pos_x, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(chest_wrapper, "modulate:a", 1.0, 0.18)

func collect_loot_item(payload: Dictionary) -> void:
	wake_up_chest()
	
	# Open the chest the moment materials arrive!
	set_chest_open(true)
	
	# Commit immediately to GameManager
	LootDrop.deposit_directly_to_manager(payload)
	
	# Juicy bounce upon receiving an item
	var bounce: Tween = create_tween()
	bounce.set_ignore_time_scale(true)
	bounce.tween_property(chest_wrapper, "scale", Vector2(1.22, 0.82), 0.07)
	bounce.tween_property(chest_wrapper, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	
	# Update live accumulating ticker list
	var key: String = ""
	var display_name: String = ""
	var text_color: Color = Color("#f8fafc")
	var amount: int = payload.get("amount", 0)
	
	if payload.get("type", "") == "zenny":
		key = "zenny"
		display_name = "Zenny"
		text_color = Color("#fde047")
	elif payload.get("type", "") == "material":
		var mat: MaterialData = payload.get("material", null)
		if not mat: return
		key = mat.id
		display_name = mat.material_name
		match mat.rarity:
			MaterialData.Rarity.UNCOMMON:  text_color = Color("#4ade80")
			MaterialData.Rarity.RARE:      text_color = Color("#38bdf8")
			MaterialData.Rarity.APEX_DROP: text_color = Color("#c084fc")
			_:                             text_color = Color("#f8fafc")
			
	if active_rows.has(key):
		active_rows[key]["count"] += amount
		var lbl: Label = active_rows[key]["label"]
		if is_instance_valid(lbl):
			lbl.text = "%s x%d" % [display_name, active_rows[key]["count"]]
			var pop: Tween = lbl.create_tween()
			pop.set_ignore_time_scale(true)
			lbl.scale = Vector2(1.18, 1.18)
			pop.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.12)
	else:
		var lbl := Label.new()
		lbl.text = "%s x%d" % [display_name, amount]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_constant_override("outline_size", 5)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.modulate = text_color
		
		loot_list.add_child(lbl)
		loot_list.move_child(lbl, 0)
		lbl.pivot_offset = Vector2(280.0, 14.0)
		
		active_rows[key] = { "count": amount, "label": lbl }

func fade_out_ticker_list() -> void:
	is_text_fading = true
	var tween: Tween = create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(loot_list, "modulate:a", 0.0, 0.30)
	await tween.finished
	
	# Safety check: Only clear & shut lid if no new loot arrived while fading!
	if is_text_fading:
		clear_ticker_list()
		set_chest_open(false)
		
		# Satisfying snap-shut bounce right before sliding off-screen!
		var shut_bounce: Tween = create_tween()
		shut_bounce.set_ignore_time_scale(true)
		shut_bounce.tween_property(chest_wrapper, "scale", Vector2(1.12, 0.86), 0.06)
		shut_bounce.tween_property(chest_wrapper, "scale", Vector2(1.0, 1.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func clear_ticker_list() -> void:
	active_rows.clear()
	for child in loot_list.get_children():
		child.queue_free()

func hide_chest() -> void:
	is_chest_shown = false
	set_chest_open(false)
	clear_ticker_list()
	
	var tween: Tween = create_tween().set_parallel(true)
	tween.set_ignore_time_scale(true)
	tween.tween_property(chest_wrapper, "position:x", chest_hidden_pos_x, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(chest_wrapper, "modulate:a", 0.0, 0.25)
	
	GameManager.save_game()
