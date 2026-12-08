class_name GachaBannerData
extends Resource

@export_group("Banner Identity")
@export var id: String = "banner_standard"
@export var banner_name: String = "Guild Standard Contract"
@export_multiline var description: String = "Recruit mercenaries from all across the mountains to come help in Miyawana. Multi-summons guarantee at least one 4-Star Hunter!"
@export var accent_color: Color = Color("#f59e0b")

@export_group("Costs & Rates")
@export var single_cost_zenny: int = 100
@export var multi_cost_zenny: int = 900 # 10% discount on 10x!
@export_range(1, 5) var guaranteed_multi_min_rarity: int = 4
@export_range(0.0, 1.0) var rate_5_star: float = 0.08
@export_range(0.0, 1.0) var rate_4_star: float = 0.27

@export_group("Recruitment Pool")
## All hunters available to summon on this banner
@export var hunter_pool: Array[HunterData] = []
## Featured hunters (2.5x higher weight within their star rarity tier!)
@export var featured_hunters: Array[HunterData] = []
