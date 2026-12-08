class_name GachaPanel
extends Control

signal closed

enum ViewState { BANNER_SELECT, CONTRACT_SIGN, REVEAL_ANIMATING, REVEAL_SINGLE, REVEAL_SUMMARY }

@onready var btn_close: Button = $Window/Margin/MainVBox/Header/BtnClose
@onready var zenny_display: Label = $Window/Margin/MainVBox/Header/ZennyDisplay

# View 1: Banners
@onready var banner_view: HBoxContainer = $Window/Margin/MainVBox/ViewsContainer/BannerView
@onready var banner_list_vbox: VBoxContainer = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerListScroll/BannerListVBox
@onready var banner_name_label: Label = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerDetailsPanel/DetMargin/DetVBox/BannerNameLabel
@onready var banner_desc_label: RichTextLabel = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerDetailsPanel/DetMargin/DetVBox/BannerDescLabel
@onready var pool_preview_grid: HFlowContainer = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerDetailsPanel/DetMargin/DetVBox/PoolPreviewGrid
@onready var btn_summon_1: Button = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerDetailsPanel/DetMargin/DetVBox/SummonButtons/BtnSummon1
@onready var btn_summon_10: Button = $Window/Margin/MainVBox/ViewsContainer/BannerView/BannerDetailsPanel/DetMargin/DetVBox/SummonButtons/BtnSummon10

# View 2: Interactive Contract Signature Pad
@onready var contract_view: VBoxContainer = $Window/Margin/MainVBox/ViewsContainer/ContractView
@onready var contract_prompt: Label = $Window/Margin/MainVBox/ViewsContainer/ContractView/ContractPrompt
@onready var signature_pad: ColorRect = $Window/Margin/MainVBox/ViewsContainer/ContractView/SignaturePad
@onready var hint_sign_label: Label = $Window/Margin/MainVBox/ViewsContainer/ContractView/SignaturePad/HintSignLabel
@onready var btn_cancel_sign: Button = $Window/Margin/MainVBox/ViewsContainer/ContractView/ContractActions/BtnCancelSign
@onready var btn_clear_sign: Button = $Window/Margin/MainVBox/ViewsContainer/ContractView/ContractActions/BtnClearSign
@onready var btn_submit_sign: Button = $Window/Margin/MainVBox/ViewsContainer/ContractView/ContractActions/BtnSubmitSign

# View 3: Door Dramatic Reveal & Summary
@onready var reveal_view: VBoxContainer = $Window/Margin/MainVBox/ViewsContainer/RevealView
@onready var reveal_status_label: Label = $Window/Margin/MainVBox/ViewsContainer/RevealView/RevealStatusLabel
@onready var door_stage: PanelContainer = $Window/Margin/MainVBox/ViewsContainer/RevealView/DoorStage
@onready var door_overlay: ColorRect = $Window/Margin/MainVBox/ViewsContainer/RevealView/DoorStage/DoorOverlay
@onready var single_reveal_box: VBoxContainer = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox
@onready var pull_counter_label: Label = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox/PullCounterLabel
@onready var reveal_sprite: TextureRect = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox/RevealSprite
@onready var reveal_stars_label: Label = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox/RevealStarsLabel
@onready var reveal_name_label: Label = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox/RevealNameLabel
@onready var reveal_tag_label: Label = $Window/Margin/MainVBox/ViewsContainer/RevealView/SingleRevealBox/RevealTagLabel
@onready var summary_grid: GridContainer = $Window/Margin/MainVBox/ViewsContainer/RevealView/SummaryGrid
@onready var btn_next_reveal: Button = $Window/Margin/MainVBox/ViewsContainer/RevealView/RevealControls/BtnNextReveal
@onready var btn_skip_all: Button = $Window/Margin/MainVBox/ViewsContainer/RevealView/RevealControls/BtnSkipAll
@onready var btn_reveal_done: Button = $Window/Margin/MainVBox/ViewsContainer/RevealView/RevealControls/BtnRevealDone

var current_view: ViewState = ViewState.BANNER_SELECT
var selected_banner: GachaBannerData = null
var pending_pull_count: int = 1

# Signature Drawing state
var is_signing: bool = false
var current_stroke: Line2D = null
var total_signature_points: int = 0

# Pull Results: Array of { "hunter": HunterData, "is_new": bool, "total_copies": int }
var pull_results: Array[Dictionary] = []
var reveal_index: int = 0

func _ready() -> void:
	btn_close.pressed.connect(close_panel)
	btn_summon_1.pressed.connect(func(): start_contract_signing(1))
	btn_summon_10.pressed.connect(func(): start_contract_signing(10))
	
	signature_pad.gui_input.connect(_on_signature_pad_gui_input)
	btn_cancel_sign.pressed.connect(func(): show_banner_view())
	btn_clear_sign.pressed.connect(clear_signature)
	btn_submit_sign.pressed.connect(_on_submit_contract_pressed)
	
	btn_next_reveal.pressed.connect(_on_next_reveal_pressed)
	btn_skip_all.pressed.connect(show_summary_grid)
	btn_reveal_done.pressed.connect(show_banner_view)
	
	GameManager.zenny_changed.connect(func(amt): zenny_display.text = "Zenny: %d" % amt)
	open_panel()

func open_panel() -> void:
	visible = true
	zenny_display.text = "Zenny: %d" % GameManager.zenny
	populate_banners()
	show_banner_view()

func close_panel() -> void:
	if current_view == ViewState.REVEAL_ANIMATING:
		return
	visible = false
	closed.emit()

# ==============================================================================
# VIEW 1: BANNER SELECTION
# ==============================================================================

func show_banner_view() -> void:
	current_view = ViewState.BANNER_SELECT
	banner_view.visible = true
	contract_view.visible = false
	reveal_view.visible = false
	btn_close.disabled = false
	zenny_display.text = "Zenny: %d" % GameManager.zenny
	
	if selected_banner:
		select_banner(selected_banner)

func populate_banners() -> void:
	for child in banner_list_vbox.get_children():
		child.queue_free()
		
	for b in GameManager.banner_catalog:
		if not b: continue
		var btn := Button.new()
		btn.text = b.banner_name
		btn.custom_minimum_size = Vector2(0, 50)
		btn.modulate = b.accent_color
		btn.pressed.connect(func(): select_banner(b))
		banner_list_vbox.add_child(btn)
		
	if not selected_banner and GameManager.banner_catalog.size() > 0:
		select_banner(GameManager.banner_catalog[0])

func select_banner(b: GachaBannerData) -> void:
	selected_banner = b
	banner_name_label.text = b.banner_name
	banner_name_label.modulate = b.accent_color
	
	var r5: float = b.rate_5_star * 100.0
	var r4: float = b.rate_4_star * 100.0
	var r3: float = max(0.0, 100.0 - r5 - r4)
	banner_desc_label.text = (
		"%s\n\n[b]Drop Rates:[/b] [color=#fde047]5* %.0f%%[/color] | [color=#c084fc]4* %.0f%%[/color] | [color=#cbd5e1]3* %.0f%%[/color]\n" % [b.description, r5, r4, r3] +
		"[color=#4ade80]10x Bonus: Guarantees at least one %d*+ Hunter![/color]" % b.guaranteed_multi_min_rarity
	)
	
	for child in pool_preview_grid.get_children():
		child.queue_free()
		
	for h in b.hunter_pool:
		if not h: continue
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(70, 82)
		var is_feat: bool = b.featured_hunters.has(h)
		box.modulate = Color("#fde047") if is_feat else Color.WHITE
		
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(vb)
		
		var icon := TextureRect.new()
		icon.texture = h.icon_portrait if h.icon_portrait else h.texture_idle
		icon.custom_minimum_size = Vector2(46, 46)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(icon)
		
		var st := Label.new()
		st.text = "%d*" % h.star_rarity + (" UP!" if is_feat else "")
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.add_theme_font_size_override("font_size", 11)
		vb.add_child(st)
		
		pool_preview_grid.add_child(box)
		
	btn_summon_1.text = "SIGN 1x (%d Zenny)" % b.single_cost_zenny
	btn_summon_10.text = "SIGN 10x (%d Zenny)" % b.multi_cost_zenny
	btn_summon_1.disabled = GameManager.zenny < b.single_cost_zenny
	btn_summon_10.disabled = GameManager.zenny < b.multi_cost_zenny

# ==============================================================================
# VIEW 2: INTERACTIVE CONTRACT SIGNATURE PAD (DRAW WITH MOUSE!)
# ==============================================================================

func start_contract_signing(pull_count: int) -> void:
	if not selected_banner:
		return
	var cost: int = selected_banner.multi_cost_zenny if pull_count == 10 else selected_banner.single_cost_zenny
	if GameManager.zenny < cost:
		return
		
	pending_pull_count = pull_count
	current_view = ViewState.CONTRACT_SIGN
	banner_view.visible = false
	contract_view.visible = true
	reveal_view.visible = false
	
	contract_prompt.text = "SIGN THE %dx MERCENARY CONTRACT! (%d Zenny)" % [pull_count, cost]
	clear_signature()

func clear_signature() -> void:
	is_signing = false
	current_stroke = null
	total_signature_points = 0
	hint_sign_label.visible = true
	btn_submit_sign.disabled = true
	
	for child in signature_pad.get_children():
		if child is Line2D:
			child.queue_free()

func _on_signature_pad_gui_input(event: InputEvent) -> void:
	if current_view != ViewState.CONTRACT_SIGN:
		return
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			is_signing = true
			hint_sign_label.visible = false
			current_stroke = Line2D.new()
			current_stroke.default_color = Color("#1e293b") # Dark ink
			current_stroke.width = 4.0
			current_stroke.joint_mode = Line2D.LINE_JOINT_ROUND
			current_stroke.begin_cap_mode = Line2D.LINE_CAP_ROUND
			current_stroke.end_cap_mode = Line2D.LINE_CAP_ROUND
			signature_pad.add_child(current_stroke)
			current_stroke.add_point(event.position)
			total_signature_points += 1
		else:
			is_signing = false
			current_stroke = null
			
	elif event is InputEventMouseMotion and is_signing and is_instance_valid(current_stroke):
		current_stroke.add_point(event.position)
		total_signature_points += 1
		if total_signature_points >= 4:
			btn_submit_sign.disabled = false

# ==============================================================================
# ROLLING LOGIC & VIEW 3: DRAMATIC DOOR REVEAL
# ==============================================================================

func _on_submit_contract_pressed() -> void:
	if not selected_banner:
		return
	var cost: int = selected_banner.multi_cost_zenny if pending_pull_count == 10 else selected_banner.single_cost_zenny
	if not GameManager.spend_zenny(cost):
		show_banner_view()
		return
		
	# 1. Roll the RNG pulls & commit IMMEDIATELY to GameManager + Save!
	var rolled_hunters: Array[HunterData] = execute_banner_rolls(selected_banner, pending_pull_count)
	pull_results.clear()
	var best_rarity: int = 1
	
	for h_data in rolled_hunters:
		var total_copies: int = GameManager.unlock_or_dupe_hunter(h_data.id)
		best_rarity = max(best_rarity, h_data.star_rarity)
		pull_results.append({
			"hunter": h_data,
			"is_new": (total_copies == 1),
			"total_copies": total_copies
		})
	GameManager.save_game()
	
	# 2. Play Dramatic Door Silhouette Tease!
	play_door_reveal_sequence(best_rarity)

func execute_banner_rolls(banner: GachaBannerData, count: int) -> Array[HunterData]:
	var results: Array[HunterData] = []
	if banner.hunter_pool.is_empty():
		return results
		
	var has_hit_guarantee: bool = false
	for i in range(count):
		var target_rarity: int = 3
		var roll: float = randf()
		
		# Multi-pull guarantee on last pull if none met min rarity yet
		if count >= 10 and i == count - 1 and not has_hit_guarantee:
			target_rarity = banner.guaranteed_multi_min_rarity
		elif roll < banner.rate_5_star:
			target_rarity = 5
		elif roll < banner.rate_5_star + banner.rate_4_star:
			target_rarity = 4
		else:
			target_rarity = 3
			
		var chosen: HunterData = pick_hunter_for_rarity(banner, target_rarity)
		if chosen:
			if chosen.star_rarity >= banner.guaranteed_multi_min_rarity:
				has_hit_guarantee = true
			results.append(chosen)
	return results

func pick_hunter_for_rarity(banner: GachaBannerData, rarity: int) -> HunterData:
	var candidates: Array[HunterData] = []
	for h in banner.hunter_pool:
		if h and h.star_rarity == rarity:
			candidates.append(h)
	# Safe fallback if pool doesn't have any hunter of that exact star rarity yet
	if candidates.is_empty():
		candidates = banner.hunter_pool.duplicate()
	if candidates.is_empty():
		return null
		
	# Weighted pick (Featured hunters get 2.5x weight!)
	var total_w: float = 0.0
	for c in candidates:
		total_w += 2.5 if banner.featured_hunters.has(c) else 1.0
	var r: float = randf() * total_w
	var cum: float = 0.0
	for c in candidates:
		cum += 2.5 if banner.featured_hunters.has(c) else 1.0
		if r <= cum:
			return c
	return candidates[0]

func play_door_reveal_sequence(best_rarity: int) -> void:
	current_view = ViewState.REVEAL_ANIMATING
	btn_close.disabled = true
	contract_view.visible = false
	reveal_view.visible = true
	
	door_stage.visible = true
	single_reveal_box.visible = false
	summary_grid.visible = false
	btn_next_reveal.visible = false
	btn_skip_all.visible = false
	btn_reveal_done.visible = false
	
	reveal_status_label.text = "DELIVERING CONTRACT... SOMEONE IS AT THE DOOR!"
	door_overlay.color = Color("#0f172a")
	door_stage.pivot_offset = door_stage.size * 0.5
	
	# Dramatic Glow Color by Best Rarity pulled!
	var glow_color: Color = Color("#f8fafc") # 3* White
	if best_rarity >= 5:
		glow_color = Color("#fbbf24") # 5* Radiant Gold!
		reveal_status_label.text = "A LEGENDARY SHADOW APPROACHES!!"
	elif best_rarity == 4:
		glow_color = Color("#c084fc") # 4* Dramatic Purple!
		reveal_status_label.text = "A RARE MERCENARY OPENS THE DOOR!"
		
	var door_tween: Tween = create_tween()
	# Knock & shake tension
	for i in range(6):
		door_tween.tween_property(door_stage, "position:x", door_stage.position.x + 8.0, 0.05)
		door_tween.tween_property(door_stage, "position:x", door_stage.position.x - 8.0, 0.05)
	door_tween.tween_property(door_overlay, "color", glow_color, 0.35)
	await door_tween.finished
	
	# Start revealing one by one
	reveal_index = 0
	show_current_reveal()

func show_current_reveal() -> void:
	if reveal_index >= pull_results.size():
		show_summary_grid()
		return
		
	current_view = ViewState.REVEAL_SINGLE
	btn_close.disabled = false
	door_stage.visible = false
	summary_grid.visible = false
	single_reveal_box.visible = true
	
	btn_next_reveal.visible = true
	btn_next_reveal.text = "NEXT RECRUIT >>" if reveal_index < pull_results.size() - 1 else "VIEW SUMMARY >>"
	btn_skip_all.visible = (pull_results.size() > 1)
	btn_reveal_done.visible = false
	
	var entry: Dictionary = pull_results[reveal_index]
	var h: HunterData = entry["hunter"]
	var is_new: bool = entry["is_new"]
	var copies: int = entry["total_copies"]
	
	reveal_status_label.text = "CONTRACT ACCEPTED!"
	pull_counter_label.text = "%d / %d" % [reveal_index + 1, pull_results.size()]
	reveal_sprite.texture = h.texture_idle if h.texture_idle else h.icon_portrait
	reveal_stars_label.text = "* ".repeat(h.star_rarity)
	reveal_name_label.text = h.hunter_name
	
	if h.star_rarity >= 5: reveal_name_label.modulate = Color("#fbbf24")
	elif h.star_rarity == 4: reveal_name_label.modulate = Color("#c084fc")
	else: reveal_name_label.modulate = Color.WHITE
	
	if is_new:
		reveal_tag_label.text = "NEW RECRUIT! (+Starter Weapon)"
		reveal_tag_label.modulate = Color("#4ade80")
	else:
		reveal_tag_label.text = "DUPE! (Total Copies: x%d)" % copies
		reveal_tag_label.modulate = Color("#38bdf8")
		
	# Bounce-in reveal animation
	reveal_sprite.pivot_offset = reveal_sprite.size * 0.5
	reveal_sprite.scale = Vector2(0.3, 0.3)
	var pop: Tween = create_tween()
	pop.tween_property(reveal_sprite, "scale", Vector2(1.0, 1.0), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_next_reveal_pressed() -> void:
	reveal_index += 1
	show_current_reveal()

func show_summary_grid() -> void:
	current_view = ViewState.REVEAL_SUMMARY
	btn_close.disabled = false
	door_stage.visible = false
	single_reveal_box.visible = false
	summary_grid.visible = true
	
	btn_next_reveal.visible = false
	btn_skip_all.visible = false
	btn_reveal_done.visible = true
	reveal_status_label.text = "RECRUITMENT SUMMARY (%d CONTRACTS)" % pull_results.size()
	
	for child in summary_grid.get_children():
		child.queue_free()
		
	for entry in pull_results:
		var h: HunterData = entry["hunter"]
		var is_new: bool = entry["is_new"]
		
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(115, 130)
		if h.star_rarity >= 5: card.modulate = Color("#fde047")
		elif h.star_rarity == 4: card.modulate = Color("#c084fc")
		
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vb)
		
		var icon := TextureRect.new()
		icon.texture = h.icon_portrait if h.icon_portrait else h.texture_idle
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(icon)
		
		var name_l := Label.new()
		name_l.text = h.hunter_name
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD
		name_l.add_theme_font_size_override("font_size", 11)
		vb.add_child(name_l)
		
		var tag_l := Label.new()
		tag_l.text = "NEW!" if is_new else "DUPE"
		tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_l.add_theme_font_size_override("font_size", 11)
		tag_l.modulate = Color("#4ade80") if is_new else Color("#38bdf8")
		vb.add_child(tag_l)
		
		summary_grid.add_child(card)
