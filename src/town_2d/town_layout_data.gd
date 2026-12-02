class_name TownLayoutData
extends RefCounted
## Single source of truth for the 10x expanded 1990s Shuangqiao Town (7040x4096):
## tight wall-to-wall building blocks, unified worn-asphalt roadways, red-brick storefront sidewalks,
## strict sidewalk-only stall validation, and 4-way/T-junction pedestrian routing.

const WORLD_SIZE := Vector2(7040.0, 4096.0)
# Player starts on the broad red-brick storefront sidewalk in front of 双桥镇供销社 near Central Crossroads
const PLAYER_START_POS := Vector2(3280.0, 2402.0)

const CANAL_WALL_Y: float = 2720.0
const CANAL_WATER_TOP: float = 2848.0
const CANAL_WATER_BOTTOM: float = 3044.0
const CANAL_SOUTH_CURB_Y: float = 3044.0
const CANAL_GRASS_TOP: float = 3064.0

const TEX_PATHS := {
	"coop": "res://assets/sprites_2d/town/bldg_supply_coop.png",
	"grocery": "res://assets/sprites_2d/town/bldg_grocery_shop.png",
	"lottery": "res://assets/sprites_2d/town/bldg_lottery_kiosk.png",
	"town_gov": "res://assets/sprites_2d/town/bldg_town_gov.png",
	"school": "res://assets/sprites_2d/town/bldg_school.png",
	"bus_station": "res://assets/sprites_2d/town/bldg_bus_station.png",
	"apartment_brick": "res://assets/sprites_2d/town/bldg_apartment_brick.png",
	"apartment_stucco": "res://assets/sprites_2d/town/bldg_apartment_stucco.png",
	"courtyard_house": "res://assets/sprites_2d/town/bldg_courtyard_house.png",
	"post_office": "res://assets/sprites_2d/town/bldg_post_office.png",
	"clinic": "res://assets/sprites_2d/town/bldg_clinic.png",
	"noodle_shop": "res://assets/sprites_2d/town/bldg_noodle_shop.png",
	"barber_photo": "res://assets/sprites_2d/town/bldg_barber_photo.png",
	"dept_arcade": "res://assets/sprites_2d/town/bldg_dept_arcade.png",
	"factory_gate": "res://assets/sprites_2d/town/bldg_factory_gate.png",
}

const DEFAULT_WEIGHTS := {
	"coop": 310.0,
	"grocery": 285.0,
	"lottery": 245.0,
	"town_gov": 410.0,
	"school": 440.0,
	"bus_station": 420.0,
	"apartment_brick": 295.0,
	"apartment_stucco": 295.0,
	"courtyard_house": 260.0,
	"post_office": 270.0,
	"clinic": 300.0,
	"noodle_shop": 240.0,
	"barber_photo": 285.0,
	"dept_arcade": 350.0,
	"factory_gate": 395.0,
}

# Pure worn-asphalt vehicle roadways (FORBIDDEN for street stalls!)
const ASPHALT_ROADS: Array[Dictionary] = [
	# 5 East-West Roads
	{"id": "rd_north", "name": "振镇北大街", "rect": Rect2(120.0, 555.0, 6800.0, 190.0), "dir": "h", "center": 650.0},
	{"id": "rd_row2", "name": "新村北街", "rect": Rect2(120.0, 1195.0, 6800.0, 190.0), "dir": "h", "center": 1290.0},
	{"id": "rd_mid", "name": "中心中街", "rect": Rect2(120.0, 1835.0, 6800.0, 190.0), "dir": "h", "center": 1930.0},
	{"id": "rd_old", "name": "双桥老街", "rect": Rect2(120.0, 2465.0, 6800.0, 180.0), "dir": "h", "center": 2555.0},
	{"id": "rd_south", "name": "河南街", "rect": Rect2(1816.0, 3545.0, 3388.0, 180.0), "dir": "h", "center": 3635.0},
	# 7 North-South Roads & T-Junction Alleys
	{"id": "rd_v_west", "name": "西厂路", "rect": Rect2(470.0, 555.0, 160.0, 2090.0), "dir": "v", "center": 550.0},
	{"id": "rd_v_wbr", "name": "西桥大街", "rect": Rect2(1880.0, 555.0, 160.0, 3170.0), "dir": "v", "center": 1960.0},
	{"id": "rd_v_aw", "name": "旧宅小巷", "rect": Rect2(2670.0, 1835.0, 120.0, 810.0), "dir": "v", "center": 2730.0},
	{"id": "rd_v_center", "name": "双桥中路", "rect": Rect2(3450.0, 555.0, 160.0, 3170.0), "dir": "v", "center": 3530.0},
	{"id": "rd_v_ae", "name": "书院东巷", "rect": Rect2(4230.0, 555.0, 120.0, 830.0), "dir": "v", "center": 4290.0},
	{"id": "rd_v_ebr", "name": "东桥大街", "rect": Rect2(4980.0, 555.0, 160.0, 3170.0), "dir": "v", "center": 5060.0},
	{"id": "rd_v_east", "name": "车站东路", "rect": Rect2(6390.0, 555.0, 160.0, 2090.0), "dir": "v", "center": 6470.0},
]

const BRIDGES: Array[Dictionary] = [
	{"id": "bridge_west", "x": 1960.0, "y": 2888.0, "walk_rect": Rect2(1886.0, 2640.0, 148.0, 490.0), "scale": Vector2(1.20, 1.48)},
	{"id": "bridge_center", "x": 3530.0, "y": 2888.0, "walk_rect": Rect2(3456.0, 2640.0, 148.0, 490.0), "scale": Vector2(1.26, 1.48)},
	{"id": "bridge_east", "x": 5060.0, "y": 2888.0, "walk_rect": Rect2(4986.0, 2640.0, 148.0, 490.0), "scale": Vector2(1.20, 1.48)},
]

# Storefront & Vertical Flanking Red-Brick Sidewalks (VALID blanket stall placement zones!)
const SIDEWALK_H_BANDS := [
	{"y0": 430.0, "y1": 555.0, "x0": 120.0, "x1": 6920.0},
	{"y0": 1070.0, "y1": 1195.0, "x0": 120.0, "x1": 6920.0},
	{"y0": 1710.0, "y1": 1835.0, "x0": 120.0, "x1": 6920.0},
	{"y0": 2340.0, "y1": 2465.0, "x0": 120.0, "x1": 6920.0},
	{"y0": 2645.0, "y1": 2720.0, "x0": 120.0, "x1": 6920.0},  # Riverside promenade (narrower than 76px blanket footprint -> corner walks keep safe)
	{"y0": 3420.0, "y1": 3545.0, "x0": 1816.0, "x1": 5204.0},
]

# Pedestrian routing graph nodes aligned cleanly to storefront red-brick sidewalk centerlines (y = base_y + 62)
const GRAPH_NODES := {
	# Row 1 sidewalk (y=492)
	"r1_w_end": Vector2(260.0, 492.0), "r1_vlane": Vector2(550.0, 492.0), "r1_wbr": Vector2(1960.0, 492.0),
	"r1_ctr": Vector2(3530.0, 492.0), "r1_ae": Vector2(4290.0, 492.0), "r1_ebr": Vector2(5060.0, 492.0),
	"r1_est": Vector2(6470.0, 492.0), "r1_e_end": Vector2(6770.0, 492.0),
	# Row 2 sidewalk (y=1132)
	"r2_w_end": Vector2(260.0, 1132.0), "r2_vlane": Vector2(550.0, 1132.0), "r2_wbr": Vector2(1960.0, 1132.0),
	"r2_ctr": Vector2(3530.0, 1132.0), "r2_ae": Vector2(4290.0, 1132.0), "r2_ebr": Vector2(5060.0, 1132.0),
	"r2_est": Vector2(6470.0, 1132.0), "r2_e_end": Vector2(6770.0, 1132.0),
	# Row 3 sidewalk (y=1772)
	"r3_w_end": Vector2(260.0, 1772.0), "r3_vlane": Vector2(550.0, 1772.0), "r3_wbr": Vector2(1960.0, 1772.0),
	"r3_aw": Vector2(2730.0, 1772.0), "r3_ctr": Vector2(3530.0, 1772.0), "r3_ebr": Vector2(5060.0, 1772.0),
	"r3_est": Vector2(6470.0, 1772.0), "r3_e_end": Vector2(6770.0, 1772.0),
	# Row 4 Old Street sidewalk (y=2402)
	"r4_w_end": Vector2(260.0, 2402.0), "r4_vlane": Vector2(550.0, 2402.0), "r4_wbr": Vector2(1960.0, 2402.0),
	"r4_aw": Vector2(2730.0, 2402.0), "r4_ctr": Vector2(3530.0, 2402.0), "r4_ebr": Vector2(5060.0, 2402.0),
	"r4_est": Vector2(6470.0, 2402.0), "r4_e_end": Vector2(6770.0, 2402.0),
	# Row 5 South Canal sidewalk (y=3482)
	"r5_wbr": Vector2(1960.0, 3482.0), "r5_ctr": Vector2(3530.0, 3482.0), "r5_ebr": Vector2(5060.0, 3482.0),
}

const GRAPH_EDGES: Array = [
	# Horizontal chains
	["r1_w_end", "r1_vlane"], ["r1_vlane", "r1_wbr"], ["r1_wbr", "r1_ctr"], ["r1_ctr", "r1_ae"], ["r1_ae", "r1_ebr"], ["r1_ebr", "r1_est"], ["r1_est", "r1_e_end"],
	["r2_w_end", "r2_vlane"], ["r2_vlane", "r2_wbr"], ["r2_wbr", "r2_ctr"], ["r2_ctr", "r2_ae"], ["r2_ae", "r2_ebr"], ["r2_ebr", "r2_est"], ["r2_est", "r2_e_end"],
	["r3_w_end", "r3_vlane"], ["r3_vlane", "r3_wbr"], ["r3_wbr", "r3_aw"], ["r3_aw", "r3_ctr"], ["r3_ctr", "r3_ebr"], ["r3_ebr", "r3_est"], ["r3_est", "r3_e_end"],
	["r4_w_end", "r4_vlane"], ["r4_vlane", "r4_wbr"], ["r4_wbr", "r4_aw"], ["r4_aw", "r4_ctr"], ["r4_ctr", "r4_ebr"], ["r4_ebr", "r4_est"], ["r4_est", "r4_e_end"],
	["r5_wbr", "r5_ctr"], ["r5_ctr", "r5_ebr"],
	# Vertical chains (4-way crossings, T-junctions & 3 Canal Bridges)
	["r1_vlane", "r2_vlane"], ["r2_vlane", "r3_vlane"], ["r3_vlane", "r4_vlane"],
	["r1_wbr", "r2_wbr"], ["r2_wbr", "r3_wbr"], ["r3_wbr", "r4_wbr"], ["r4_wbr", "r5_wbr"],
	["r3_aw", "r4_aw"],
	["r1_ctr", "r2_ctr"], ["r2_ctr", "r3_ctr"], ["r3_ctr", "r4_ctr"], ["r4_ctr", "r5_ctr"],
	["r1_ae", "r2_ae"],
	["r1_ebr", "r2_ebr"], ["r2_ebr", "r3_ebr"], ["r3_ebr", "r4_ebr"], ["r4_ebr", "r5_ebr"],
	["r1_est", "r2_est"], ["r2_est", "r3_est"], ["r3_est", "r4_est"],
]

static var _cached_buildings: Array[Dictionary] = []


static func _spec(id: String, tex_key: String, category: String, label: String, interact_id: String = "") -> Dictionary:
	return {"id": id, "tex_key": tex_key, "category": category, "label": label, "interact_id": interact_id}


static func _pack_block_row(
	x_start: float,
	x_end: float,
	base_y: float,
	edge_a: String,
	edge_b: String,
	sidewalk_y: float,
	specs: Array[Dictionary]
) -> Array[Dictionary]:
	# Tightly pack buildings shoulder-to-shoulder (-4px seam overlap) spanning x_start .. x_end with 0 exposed gaps
	var seam_overlap := 4.0
	var total_span := (x_end - x_start) + float(maxi(0, specs.size() - 1)) * seam_overlap
	var raw_sum := 0.0
	for s in specs:
		raw_sum += float(DEFAULT_WEIGHTS.get(str(s["tex_key"]), 280.0))
	var ratio := total_span / maxf(1.0, raw_sum)

	var out: Array[Dictionary] = []
	var cursor_x := x_start
	for i in range(specs.size()):
		var s := specs[i]
		var w := float(DEFAULT_WEIGHTS.get(str(s["tex_key"]), 280.0)) * ratio
		if i == specs.size() - 1:
			w = x_end - cursor_x
		var cx := cursor_x + w * 0.5
		out.append({
			"id": str(s["id"]),
			"tex_key": str(s["tex_key"]),
			"category": str(s["category"]),
			"label": str(s["label"]),
			"pos": Vector2(cx, base_y),
			"target_w": w,
			"door_pos": Vector2(cx, base_y + 24.0),
			"street_pos": Vector2(cx, sidewalk_y),
			"edge_a": edge_a,
			"edge_b": edge_b,
			"interact_id": str(s.get("interact_id", "")),
			"block_span": Vector2(x_start, x_end),
		})
		cursor_x += w - seam_overlap
	return out


static func get_buildings() -> Array[Dictionary]:
	if not _cached_buildings.is_empty():
		return _cached_buildings

	var list: Array[Dictionary] = []

	# === Row 1: North Institutional & Transit Avenue (base_y=430, sidewalk_y=492) ===
	list += _pack_block_row(120.0, 406.0, 430.0, "r1_w_end", "r1_vlane", 492.0, [
		_spec("b_r1_flank_w", "courtyard_house", "home", "城西老宅"),
	])
	list += _pack_block_row(694.0, 1816.0, 430.0, "r1_vlane", "r1_wbr", 492.0, [
		_spec("b_r1_apt_w", "apartment_stucco", "home", "振镇一村"),
		_spec("b_clinic", "clinic", "clinic", "双桥镇卫生院", "clinic"),
		_spec("b_post", "post_office", "post", "中国邮政所", "post_office"),
		_spec("b_r1_house_a", "courtyard_house", "home", "北街宅院"),
	])
	list += _pack_block_row(2104.0, 3386.0, 430.0, "r1_wbr", "r1_ctr", 492.0, [
		_spec("b_r1_apt_b", "apartment_brick", "home", "机关宿舍楼"),
		_spec("b_town_gov", "town_gov", "gov", "双桥镇人民政府", "town_gov"),
		_spec("b_r1_barber", "barber_photo", "shop", "国营照相美发", "barber_photo"),
		_spec("b_r1_noodle_w", "noodle_shop", "shop", "府前早点铺", "noodle_shop"),
	])
	list += _pack_block_row(3674.0, 4180.0, 430.0, "r1_ctr", "r1_ae", 492.0, [
		_spec("b_r1_dept", "dept_arcade", "shop", "双桥百货大楼", "grocery"),
		_spec("b_r1_house_c1", "courtyard_house", "home", "百货巷宅"),
	])
	list += _pack_block_row(4400.0, 4916.0, 430.0, "r1_ae", "r1_ebr", 492.0, [
		_spec("b_school", "school", "school", "双桥镇中心小学", "school"),
	])
	list += _pack_block_row(5204.0, 6326.0, 430.0, "r1_ebr", "r1_est", 492.0, [
		_spec("b_r1_noodle_e", "noodle_shop", "shop", "车站面馆", "noodle_shop"),
		_spec("b_bus_station", "bus_station", "station", "双桥汽车站", "bus_station"),
		_spec("b_r1_grocery", "grocery", "shop", "站前副食", "grocery"),
		_spec("b_r1_apt_e", "apartment_stucco", "home", "车站宿舍"),
	])
	list += _pack_block_row(6614.0, 6920.0, 430.0, "r1_est", "r1_e_end", 492.0, [
		_spec("b_r1_flank_e", "courtyard_house", "home", "东站民居"),
	])

	# === Row 2: Industrial & Residential Street (base_y=1070, sidewalk_y=1132) ===
	list += _pack_block_row(120.0, 406.0, 1070.0, "r2_w_end", "r2_vlane", 1132.0, [
		_spec("b_r2_flank_w", "apartment_brick", "home", "西厂宿舍"),
	])
	list += _pack_block_row(694.0, 1816.0, 1070.0, "r2_vlane", "r2_wbr", 1132.0, [
		_spec("b_factory_gate", "factory_gate", "factory", "双桥纺织厂", "factory_gate"),
		_spec("b_r2_worker_apt", "apartment_brick", "home", "纺织新村1栋"),
		_spec("b_r2_noodle_a", "noodle_shop", "shop", "厂门口面馆", "noodle_shop"),
		_spec("b_r2_clinic_w", "clinic", "clinic", "厂医务室", "clinic"),
	])
	list += _pack_block_row(2104.0, 3386.0, 1070.0, "r2_wbr", "r2_ctr", 1132.0, [
		_spec("b_r2_house_b1", "courtyard_house", "home", "石库门老宅"),
		_spec("b_r2_apt_b1", "apartment_brick", "home", "二厂筒子楼"),
		_spec("b_r2_apt_b2", "apartment_stucco", "home", "中街预制楼"),
		_spec("b_r2_barber_b", "barber_photo", "shop", "新村理发铺", "barber_photo"),
	])
	list += _pack_block_row(3674.0, 4180.0, 1070.0, "r2_ctr", "r2_ae", 1132.0, [
		_spec("b_r2_clinic_c", "clinic", "clinic", "社区卫生站", "clinic"),
		_spec("b_r2_noodle_c", "noodle_shop", "shop", "阿婆馄饨", "noodle_shop"),
	])
	list += _pack_block_row(4400.0, 4916.0, 1070.0, "r2_ae", "r2_ebr", 1132.0, [
		_spec("b_r2_apt_c2", "apartment_stucco", "home", "教师新村楼"),
		_spec("b_r2_house_c2", "courtyard_house", "home", "书院民居"),
	])
	list += _pack_block_row(5204.0, 6326.0, 1070.0, "r2_ebr", "r2_est", 1132.0, [
		_spec("b_r2_apt_e1", "apartment_stucco", "home", "东区1号楼"),
		_spec("b_r2_house_e", "courtyard_house", "home", "白墙农家院"),
		_spec("b_r2_apt_e2", "apartment_brick", "home", "东区筒子楼"),
		_spec("b_r2_post_e", "post_office", "post", "东街邮政亭", "post_office"),
	])
	list += _pack_block_row(6614.0, 6920.0, 1070.0, "r2_est", "r2_e_end", 1132.0, [
		_spec("b_r2_flank_e", "noodle_shop", "shop", "东关面铺", "noodle_shop"),
	])

	# === Row 3: Mid-Town Neighborhood & Mixed Shops (base_y=1710, sidewalk_y=1772) ===
	list += _pack_block_row(120.0, 406.0, 1710.0, "r3_w_end", "r3_vlane", 1772.0, [
		_spec("b_r3_flank_w", "courtyard_house", "home", "西巷民居"),
	])
	list += _pack_block_row(694.0, 1816.0, 1710.0, "r3_vlane", "r3_wbr", 1772.0, [
		_spec("b_r3_apt_w", "apartment_brick", "home", "工农新村"),
		_spec("b_r3_house_w", "courtyard_house", "home", "老周家院"),
		_spec("b_r3_grocery_w", "grocery", "shop", "平价副食", "grocery"),
		_spec("b_r3_noodle_w", "noodle_shop", "shop", "西街烧饼铺", "noodle_shop"),
	])
	list += _pack_block_row(2104.0, 2620.0, 1710.0, "r3_wbr", "r3_aw", 1772.0, [
		_spec("b_r3_b1_house", "courtyard_house", "home", "旧巷西居"),
		_spec("b_r3_b1_apt", "apartment_stucco", "home", "棉纺宿舍"),
	])
	list += _pack_block_row(2840.0, 3386.0, 1710.0, "r3_aw", "r3_ctr", 1772.0, [
		_spec("b_r3_b2_house", "courtyard_house", "home", "陈家院落"),
		_spec("b_r3_b2_barber", "barber_photo", "shop", "老街照相分部", "barber_photo"),
	])
	list += _pack_block_row(3674.0, 4916.0, 1710.0, "r3_ctr", "r3_ebr", 1772.0, [
		_spec("b_r3_c_dept", "dept_arcade", "shop", "光明录像厅", "grocery"),
		_spec("b_r3_c_apt1", "apartment_stucco", "home", "邮电家属楼"),
		_spec("b_r3_c_house", "courtyard_house", "home", "槐树老宅"),
		_spec("b_r3_c_apt2", "apartment_brick", "home", "商业局宿舍"),
	])
	list += _pack_block_row(5204.0, 6326.0, 1710.0, "r3_ebr", "r3_est", 1772.0, [
		_spec("b_r3_e_house1", "courtyard_house", "home", "东巷院落"),
		_spec("b_r3_e_clinic", "clinic", "clinic", "便民诊所", "clinic"),
		_spec("b_r3_e_apt", "apartment_stucco", "home", "东街居民楼"),
		_spec("b_r3_e_noodle", "noodle_shop", "shop", "汤包早茶", "noodle_shop"),
	])
	list += _pack_block_row(6614.0, 6920.0, 1710.0, "r3_est", "r3_e_end", 1772.0, [
		_spec("b_r3_flank_e", "apartment_stucco", "home", "站南公寓"),
	])

	# === Row 4: Old Commercial Market Street along Canal (base_y=2340, sidewalk_y=2402) ===
	list += _pack_block_row(120.0, 406.0, 2340.0, "r4_w_end", "r4_vlane", 2402.0, [
		_spec("b_r4_flank_w", "courtyard_house", "home", "西门老宅"),
	])
	list += _pack_block_row(694.0, 1816.0, 2340.0, "r4_vlane", "r4_wbr", 2402.0, [
		_spec("b_r4_house_w", "courtyard_house", "home", "王大娘家"),
		_spec("b_r4_noodle_w", "noodle_shop", "shop", "西桥早点铺", "noodle_shop"),
		_spec("b_r4_barber_w", "barber_photo", "shop", "红星理发店", "barber_photo"),
		_spec("b_r4_grocery_w", "grocery", "shop", "西市杂货店", "grocery"),
	])
	list += _pack_block_row(2104.0, 2620.0, 2340.0, "r4_wbr", "r4_aw", 2402.0, [
		_spec("b_r4_b1_house", "courtyard_house", "home", "桥西旧居"),
		_spec("b_lottery", "lottery", "lottery", "中国体育彩票", "lottery"),
	])
	list += _pack_block_row(2840.0, 3386.0, 2340.0, "r4_aw", "r4_ctr", 2402.0, [
		_spec("b_r4_b2_barber", "barber_photo", "shop", "红霞照相馆", "barber_photo"),
		_spec("b_coop", "coop", "shop", "双桥镇供销社", "coop"),
	])
	list += _pack_block_row(3674.0, 4916.0, 2340.0, "r4_ctr", "r4_ebr", 2402.0, [
		_spec("b_grocery", "grocery", "shop", "便民副食店", "grocery"),
		_spec("b_noodle", "noodle_shop", "shop", "老桥面馆", "noodle_shop"),
		_spec("b_r4_c_barber", "barber_photo", "shop", "双桥美发照相", "barber_photo"),
		_spec("b_r4_c_dept", "dept_arcade", "shop", "先锋百货录像厅", "grocery"),
	])
	list += _pack_block_row(5204.0, 6326.0, 2340.0, "r4_ebr", "r4_est", 2402.0, [
		_spec("b_r4_e_house1", "courtyard_house", "home", "东桥民居"),
		_spec("b_r4_e_grocery", "grocery", "shop", "利民烟酒铺", "grocery"),
		_spec("b_r4_e_noodle", "noodle_shop", "shop", "夜宵汤面摊", "noodle_shop"),
		_spec("b_r4_e_house2", "courtyard_house", "home", "东街大院"),
	])
	list += _pack_block_row(6614.0, 6920.0, 2340.0, "r4_est", "r4_e_end", 2402.0, [
		_spec("b_r4_flank_e", "apartment_brick", "home", "水运站宿舍"),
	])

	# === Row 5: South Canal Jiangnan Residences (base_y=3420, sidewalk_y=3482) ===
	list += _pack_block_row(2104.0, 3386.0, 3420.0, "r5_wbr", "r5_ctr", 3482.0, [
		_spec("b_r5_w1", "courtyard_house", "home", "河畔白墙宅"),
		_spec("b_r5_w_tea", "noodle_shop", "shop", "南桥茶馆", "noodle_shop"),
		_spec("b_r5_w2", "courtyard_house", "home", "柳荫人家"),
		_spec("b_r5_w_apt", "apartment_stucco", "home", "水乡新居楼"),
	])
	list += _pack_block_row(3674.0, 4916.0, 3420.0, "r5_ctr", "r5_ebr", 3482.0, [
		_spec("b_r5_e1", "courtyard_house", "home", "江南老屋"),
		_spec("b_r5_e_apt", "apartment_brick", "home", "南岸红砖楼"),
		_spec("b_r5_e2", "courtyard_house", "home", "小陈租住屋"),
		_spec("b_r5_e_groc", "grocery", "shop", "河南小卖部", "grocery"),
	])

	_cached_buildings = list
	return _cached_buildings


static func get_building(bldg_id: String) -> Dictionary:
	for b in get_buildings():
		if str(b.get("id", "")) == bldg_id:
			return b
	return {}


static func get_building_block_infill_rects() -> Array[Rect2]:
	# Dark courtyard roof/alley infill behind urban Rows 1–4 (Row 5 south of canal backs onto natural meadow)
	return [
		Rect2(120.0, 0.0, 6800.0, 434.0),
		Rect2(120.0, 745.0, 6800.0, 329.0),
		Rect2(120.0, 1385.0, 6800.0, 329.0),
		Rect2(120.0, 2025.0, 6800.0, 319.0),
	]


static func get_sidewalk_rects() -> Array[Rect2]:
	# Union of horizontal storefront sidewalks + vertical flanking red-brick sidewalks (outside asphalt roadways)
	var list: Array[Rect2] = []
	for hb in SIDEWALK_H_BANDS:
		list.append(Rect2(float(hb["x0"]), float(hb["y0"]), float(hb["x1"]) - float(hb["x0"]), float(hb["y1"]) - float(hb["y0"])))

	# Vertical flanking sidewalks along the 7 vertical asphalt corridors (between road rows, skipping intersections)
	var v_corridors := [
		{"cx": 550.0, "half_a": 80.0, "side_w": 64.0, "y0": 430.0, "y1": 2720.0},
		{"cx": 1960.0, "half_a": 80.0, "side_w": 64.0, "y0": 430.0, "y1": 2720.0},
		{"cx": 1960.0, "half_a": 80.0, "side_w": 64.0, "y0": 3064.0, "y1": 3725.0},
		{"cx": 2730.0, "half_a": 60.0, "side_w": 50.0, "y0": 1710.0, "y1": 2720.0},
		{"cx": 3530.0, "half_a": 80.0, "side_w": 64.0, "y0": 430.0, "y1": 2720.0},
		{"cx": 3530.0, "half_a": 80.0, "side_w": 64.0, "y0": 3064.0, "y1": 3725.0},
		{"cx": 4290.0, "half_a": 60.0, "side_w": 50.0, "y0": 430.0, "y1": 1385.0},
		{"cx": 5060.0, "half_a": 80.0, "side_w": 64.0, "y0": 430.0, "y1": 2720.0},
		{"cx": 5060.0, "half_a": 80.0, "side_w": 64.0, "y0": 3064.0, "y1": 3725.0},
		{"cx": 6470.0, "half_a": 80.0, "side_w": 64.0, "y0": 430.0, "y1": 2720.0},
	]
	for vc in v_corridors:
		var cx := float(vc["cx"])
		var ha := float(vc["half_a"])
		var sw := float(vc["side_w"])
		var y0 := float(vc["y0"])
		var h := float(vc["y1"]) - y0
		list.append(Rect2(cx - ha - sw, y0, sw, h))
		list.append(Rect2(cx + ha, y0, sw, h))
	return list


static func is_point_on_asphalt_road(pos: Vector2) -> bool:
	for rd in ASPHALT_ROADS:
		if (rd["rect"] as Rect2).has_point(pos):
			return true
	return false


static func is_point_on_sidewalk(pos: Vector2) -> bool:
	if is_point_on_asphalt_road(pos):
		return false
	for sw in get_sidewalk_rects():
		if sw.has_point(pos):
			return true
	return false


static func validate_stall_placement(center: Vector2, player_pos: Vector2) -> Dictionary:
	# Blanket footprint on the ground: 164x76 centered at `center` (fits inside 125px storefront red-brick aprons)
	var fp := Rect2(center - Vector2(82.0, 38.0), Vector2(164.0, 76.0))
	if center.distance_to(player_pos) > 360.0:
		return {"ok": false, "reason": "距离太远，请走近些再摆摊"}

	if center.y >= CANAL_WALL_Y - 12.0 and center.y <= CANAL_GRASS_TOP + 12.0:
		return {"ok": false, "reason": "河岸与桥面不可摆摊"}

	for br in BRIDGES:
		if (br["walk_rect"] as Rect2).intersects(fp):
			return {"ok": false, "reason": "桥面通道不可摆摊"}

	for rd in ASPHALT_ROADS:
		if (rd["rect"] as Rect2).intersects(fp):
			return {"ok": false, "reason": "马路上不能摆摊，请摆在店前红砖地砖上"}

	# Check building collision walls (y <= base_y - 4)
	for b in get_buildings():
		var bp: Vector2 = b["pos"]
		var bw := float(b["target_w"])
		var col_rect := Rect2(bp.x - bw * 0.5 + 4.0, bp.y - 120.0, bw - 8.0, 120.0)
		if col_rect.intersects(fp):
			return {"ok": false, "reason": "紧贴建筑门墙，请向红砖地砖空处移动"}

	var corners := [
		fp.position + Vector2(6.0, 6.0),
		Vector2(fp.end.x - 6.0, fp.position.y + 6.0),
		Vector2(fp.position.x + 6.0, fp.end.y - 6.0),
		fp.end - Vector2(6.0, 6.0),
	]
	for corner in corners:
		if not is_point_on_sidewalk(corner):
			return {"ok": false, "reason": "只能摆在店前红砖人行道地砖上"}

	return {"ok": true, "reason": "左键确认摆摊"}


static func is_walkable_surface(pos: Vector2) -> bool:
	if pos.x < 130.0 or pos.x > WORLD_SIZE.x - 130.0 or pos.y < 435.0 or pos.y > 3720.0:
		return false
	if pos.y > CANAL_WALL_Y + 4.0 and pos.y < CANAL_GRASS_TOP - 4.0:
		for br in BRIDGES:
			if (br["walk_rect"] as Rect2).has_point(pos):
				return true
		return false
	return is_point_on_asphalt_road(pos) or is_point_on_sidewalk(pos)


static func _build_adj() -> Dictionary:
	var adj: Dictionary = {}
	for k in GRAPH_NODES.keys():
		adj[k] = []
	for edge in GRAPH_EDGES:
		var a := str(edge[0])
		var b := str(edge[1])
		var pa: Vector2 = GRAPH_NODES[a]
		var pb: Vector2 = GRAPH_NODES[b]
		var w := pa.distance_to(pb)
		(adj[a] as Array).append({"to": b, "w": w})
		(adj[b] as Array).append({"to": a, "w": w})
	return adj


static func find_node_path(start_nodes: Array[String], goal_nodes: Array[String]) -> Array[String]:
	if start_nodes.is_empty() or goal_nodes.is_empty():
		return []
	var goal_set := {}
	for g in goal_nodes:
		goal_set[g] = true

	var adj := _build_adj()
	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var queue: Array[String] = []
	for k in GRAPH_NODES.keys():
		dist[k] = INF
	for s in start_nodes:
		if GRAPH_NODES.has(s):
			dist[s] = 0.0
			queue.append(s)

	var reached := ""
	while not queue.is_empty():
		var best_idx := 0
		var best_d := float(dist[queue[0]])
		for i in range(1, queue.size()):
			var d := float(dist[queue[i]])
			if d < best_d:
				best_d = d
				best_idx = i
		var cur: String = queue[best_idx]
		queue.remove_at(best_idx)
		if goal_set.has(cur):
			reached = cur
			break
		for nb in adj[cur]:
			var nxt := str(nb["to"])
			var nd := best_d + float(nb["w"])
			if nd < float(dist[nxt]):
				dist[nxt] = nd
				prev[nxt] = cur
				if not queue.has(nxt):
					queue.append(nxt)

	if reached.is_empty():
		return []
	var rev: Array[String] = []
	var step := reached
	while not step.is_empty():
		rev.append(step)
		step = str(prev.get(step, ""))
	rev.reverse()
	return rev


static func find_route(origin_id: String, dest_id: String, lane_jitter: float = 0.0) -> PackedVector2Array:
	var orig := get_building(origin_id)
	var dest := get_building(dest_id)
	if orig.is_empty() or dest.is_empty():
		return PackedVector2Array()

	var pts: PackedVector2Array = PackedVector2Array()
	var o_door: Vector2 = orig["door_pos"]
	var o_st: Vector2 = orig["street_pos"] + Vector2(0.0, lane_jitter)
	var d_st: Vector2 = dest["street_pos"] + Vector2(0.0, lane_jitter)
	var d_door: Vector2 = dest["door_pos"]

	pts.append(o_door)
	pts.append(o_st)

	var oa := str(orig["edge_a"])
	var ob := str(orig["edge_b"])
	var da := str(dest["edge_a"])
	var db := str(dest["edge_b"])

	var same_seg := (oa == da and ob == db) or (oa == db and ob == da)
	if not same_seg:
		var node_chain := find_node_path([oa, ob], [da, db])
		for nid in node_chain:
			var np: Vector2 = GRAPH_NODES[nid] + Vector2(lane_jitter * 0.4, lane_jitter * 0.5)
			if pts[pts.size() - 1].distance_to(np) > 12.0:
				pts.append(np)

	if pts[pts.size() - 1].distance_to(d_st) > 12.0:
		pts.append(d_st)
	pts.append(d_door)
	return pts


static func pick_random_trip(near_pos: Vector2, rng: RandomNumberGenerator, prefer_near_radius: float = 1750.0) -> Dictionary:
	var all_bldgs := get_buildings()
	var near_list: Array[Dictionary] = []
	for b in all_bldgs:
		if (b["door_pos"] as Vector2).distance_to(near_pos) <= prefer_near_radius:
			near_list.append(b)
	if near_list.size() < 4:
		near_list = all_bldgs

	var origin_pool := near_list if rng.randf() < 0.75 else all_bldgs
	var origin: Dictionary = origin_pool[rng.randi_range(0, origin_pool.size() - 1)]
	var orig_id := str(origin["id"])

	var dest_candidates: Array[Dictionary] = []
	var want_diff_cat := rng.randf() < 0.80
	var dest_pool := near_list if rng.randf() < 0.62 else all_bldgs
	for b in dest_pool:
		var bid := str(b["id"])
		if bid == orig_id:
			continue
		if (b["door_pos"] as Vector2).distance_to(origin["door_pos"] as Vector2) < 420.0:
			continue
		if not want_diff_cat or str(b["category"]) != str(origin["category"]):
			dest_candidates.append(b)
	if dest_candidates.is_empty():
		for b in all_bldgs:
			if str(b["id"]) != orig_id:
				dest_candidates.append(b)

	var dest: Dictionary = dest_candidates[rng.randi_range(0, dest_candidates.size() - 1)]
	var jitter := rng.randf_range(-20.0, 20.0)
	var waypoints := find_route(orig_id, str(dest["id"]), jitter)
	return {
		"origin_id": orig_id,
		"dest_id": str(dest["id"]),
		"waypoints": waypoints,
		"origin_category": str(origin["category"]),
		"dest_category": str(dest["category"]),
	}
