class_name TownLayoutData
extends RefCounted
## Single source of truth for the formal 1990s Jiangnan town world (7040x4096):
## intricate staggered road network, asymmetric stone canal bridges, tightly-packed road-hugging
## buildings (y_offset=0.0), unified grey limestone paving (zero red brick aprons, zero grass),
## free grey-paver stalling, curated hand-drawn props, and connected sidewalk Dijkstra graph.

const WORLD_SIZE := Vector2(7040.0, 4096.0)
const CAMERA_LIMIT_RECT := Rect2(340.0, 20.0, 6320.0, 4055.0)
# Player starts on the broad grey stone apron directly in front of 双桥镇供销社 near Central Crossroads
const PLAYER_START_POS := Vector2(3280.0, 2402.0)

const CANAL_WALL_Y: float = 2720.0
const CANAL_WATER_TOP: float = 2848.0
const CANAL_WATER_BOTTOM: float = 3044.0
const CANAL_SOUTH_CURB_Y: float = 3044.0
const CANAL_GRASS_TOP: float = 3064.0

const TEX_PATHS := {
	"coop": "res://assets/sprites_2d/town/bldg_supply_coop.png",
	"grocery": "res://assets/sprites_2d/town/bldg_grocery_shop.png",
	"dept_arcade": "res://assets/sprites_2d/town/bldg_dept_arcade.png",
	"noodle_shop": "res://assets/sprites_2d/town/bldg_noodle_shop.png",
	"barber_photo": "res://assets/sprites_2d/town/bldg_barber_photo.png",
	"lottery": "res://assets/sprites_2d/town/bldg_lottery_kiosk.png",
	"clinic": "res://assets/sprites_2d/town/bldg_clinic.png",
	"post_office": "res://assets/sprites_2d/town/bldg_post_office.png",
	"school": "res://assets/sprites_2d/town/bldg_school.png",
	"town_gov": "res://assets/sprites_2d/town/bldg_town_gov.png",
	"bus_station": "res://assets/sprites_2d/town/bldg_bus_station.png",
	"factory_gate": "res://assets/sprites_2d/town/bldg_factory_gate.png",
	"courtyard_house": "res://assets/sprites_2d/town/bldg_courtyard_house.png",
	"apartment_stucco": "res://assets/sprites_2d/town/bldg_apartment_stucco.png",
	"apartment_brick": "res://assets/sprites_2d/town/bldg_apartment_brick.png",
}

const PROP_TEX_PATHS := {
	"willow_tree": "res://assets/sprites_2d/town/prop_willow_tree.png",
	"osmanthus_tree": "res://assets/sprites_2d/town/prop_osmanthus_tree.png",
	"flower_planter": "res://assets/sprites_2d/town/prop_flower_planter.png",
	"wooden_bench": "res://assets/sprites_2d/town/prop_wooden_bench.png",
	"cargo_crates": "res://assets/sprites_2d/town/prop_cargo_crates.png",
	"vintage_bicycle": "res://assets/sprites_2d/town/prop_vintage_bicycle.png",
	"street_lamp": "res://assets/sprites_2d/town/prop_street_lamp.png",
	"stone_bollard": "res://assets/sprites_2d/town/prop_stone_bollard.png",
	"mailbox": "res://assets/sprites_2d/town/prop_mailbox.png",
	"trash_bin": "res://assets/sprites_2d/town/prop_trash_bin.png",
	"utility_pole": "res://assets/sprites_2d/town/prop_utility_pole.png",
	"pedicab": "res://assets/sprites_2d/town/prop_pedicab.png",
	"notice_board": "res://assets/sprites_2d/town/prop_notice_board.png",
	"phone_booth": "res://assets/sprites_2d/town/prop_phone_booth.png",
	"newsstand": "res://assets/sprites_2d/town/prop_newsstand.png",
	"fire_hydrant": "res://assets/sprites_2d/town/prop_fire_hydrant.png",
	"stone_lantern": "res://assets/sprites_2d/town/prop_stone_lantern.png",
	"water_pump": "res://assets/sprites_2d/town/prop_water_pump.png",
	"ceramic_jar": "res://assets/sprites_2d/town/prop_ceramic_jar.png",
	"bamboo_drying_rack": "res://assets/sprites_2d/town/prop_bamboo_drying_rack.png",
}

const DEFAULT_WEIGHTS := {
	"coop": 320.0,
	"grocery": 250.0,
	"dept_arcade": 280.0,
	"noodle_shop": 250.0,
	"barber_photo": 240.0,
	"lottery": 210.0,
	"clinic": 310.0,
	"post_office": 270.0,
	"school": 500.0,
	"town_gov": 440.0,
	"bus_station": 360.0,
	"factory_gate": 430.0,
	"courtyard_house": 275.0,
	"apartment_stucco": 300.0,
	"apartment_brick": 300.0,
}

# Explicit architectural hierarchy weight overrides
const WIDTH_WEIGHT_OVERRIDES := {
	"b_coop": 310.0,
	"b_grocery": 265.0,
	"b_noodle": 265.0,
	"b_r4_c_barber": 240.0,
	"b_r4_c_dept": 295.0,
	"b_lottery": 210.0,
	"b_town_gov": 450.0,
	"b_school": 500.0,
	"b_bus_station": 390.0,
	"b_factory_gate": 430.0,
	"b_clinic": 320.0,
	"b_post": 280.0,
}

# Precomputed h/w ratios matching sprite dimensions
const TEX_ASPECT := {
	"coop": 0.72,
	"grocery": 0.80,
	"dept_arcade": 0.82,
	"noodle_shop": 0.80,
	"barber_photo": 0.78,
	"lottery": 0.75,
	"clinic": 0.82,
	"post_office": 0.78,
	"school": 1.115,
	"town_gov": 1.274,
	"bus_station": 0.76,
	"factory_gate": 1.340,
	"courtyard_house": 0.85,
	"apartment_stucco": 0.90,
	"apartment_brick": 0.90,
}

# Intricate staggered non-grid road network (T-junctions, L-bends, jogged lanes, varying widths)
# Storefront sidewalks keep >= 104px clearance (base_y = road_top - 104, sidewalk_y = road_top - 52)
const ASPHALT_ROADS: Array[Dictionary] = [
	# === Row 1: North Rim Streets (staggered, leaving tall compound depth above) ===
	{"id": "rd_north_w", "name": "北大街西段", "rect": Rect2(340.0, 755.0, 3470.0, 120.0), "dir": "h", "center": 815.0},
	{"id": "rd_north_e", "name": "北大街东段", "rect": Rect2(3680.0, 725.0, 2980.0, 120.0), "dir": "h", "center": 785.0},

	# === Row 2: Xincun / Factory Mid-North Lanes (3-tier vertical stagger) ===
	{"id": "rd_n2_w", "name": "西厂南路", "rect": Rect2(340.0, 1315.0, 1980.0, 120.0), "dir": "h", "center": 1375.0},
	{"id": "rd_n2_c", "name": "新村中巷", "rect": Rect2(2190.0, 1355.0, 2390.0, 120.0), "dir": "h", "center": 1415.0},
	{"id": "rd_n2_e", "name": "东苑北路", "rect": Rect2(4460.0, 1295.0, 2200.0, 120.0), "dir": "h", "center": 1355.0},

	# === Row 3: Central Mid-South Alleys (jogged around bridge heads, meeting at rd_v_aw & rd_v_ae) ===
	{"id": "rd_mid_w", "name": "西桥中巷", "rect": Rect2(340.0, 1870.0, 2570.0, 120.0), "dir": "h", "center": 1930.0},
	{"id": "rd_mid_c", "name": "中心后街", "rect": Rect2(2790.0, 1850.0, 1790.0, 120.0), "dir": "h", "center": 1910.0},
	{"id": "rd_mid_e", "name": "东巷老道", "rect": Rect2(4460.0, 1885.0, 2200.0, 120.0), "dir": "h", "center": 1945.0},

	# === Row 4: Old Market Street along North Canal ===
	{"id": "rd_old_w", "name": "西市老街", "rect": Rect2(340.0, 2420.0, 1490.0, 125.0), "dir": "h", "center": 2482.5},
	{"id": "rd_old", "name": "双桥老街", "rect": Rect2(1690.0, 2475.0, 3760.0, 150.0), "dir": "h", "center": 2550.0},
	{"id": "rd_old_e", "name": "东桥老街", "rect": Rect2(5310.0, 2415.0, 1350.0, 125.0), "dir": "h", "center": 2477.5},

	# === Row 5 & Row 6: South Bank (河南) Staggered Streets ===
	{"id": "rd_south_w", "name": "河南西街", "rect": Rect2(520.0, 3485.0, 3080.0, 110.0), "dir": "h", "center": 3540.0},
	{"id": "rd_south_e", "name": "河南东街", "rect": Rect2(3460.0, 3505.0, 2820.0, 110.0), "dir": "h", "center": 3560.0},
	{"id": "rd_south_rim", "name": "南巷尾路", "rect": Rect2(520.0, 3975.0, 5760.0, 100.0), "dir": "h", "center": 4025.0},

	# === Staggered North-South Connectors (no full straight grid avenues!) ===
	{"id": "rd_v_west", "name": "西门环路", "rect": Rect2(340.0, 755.0, 130.0, 1790.0), "dir": "v", "center": 405.0},
	{"id": "rd_v_nw_alley", "name": "西北短巷", "rect": Rect2(1310.0, 755.0, 115.0, 680.0), "dir": "v", "center": 1367.5},
	{"id": "rd_v_wbr", "name": "西桥大街", "rect": Rect2(1690.0, 1870.0, 140.0, 1725.0), "dir": "v", "center": 1760.0},
	{"id": "rd_v_mid_w", "name": "工农中巷", "rect": Rect2(2190.0, 755.0, 130.0, 1235.0), "dir": "v", "center": 2255.0},
	{"id": "rd_v_aw", "name": "旧宅小巷", "rect": Rect2(2790.0, 1355.0, 120.0, 1270.0), "dir": "v", "center": 2850.0},
	{"id": "rd_v_ctr_top", "name": "镇府前巷", "rect": Rect2(3680.0, 725.0, 130.0, 750.0), "dir": "v", "center": 3745.0},
	{"id": "rd_v_center", "name": "双桥中路", "rect": Rect2(3460.0, 1850.0, 140.0, 2225.0), "dir": "v", "center": 3530.0},
	{"id": "rd_v_ae", "name": "书院东巷", "rect": Rect2(4460.0, 725.0, 120.0, 1280.0), "dir": "v", "center": 4520.0},
	{"id": "rd_v_ebr", "name": "东桥大街", "rect": Rect2(5310.0, 1295.0, 140.0, 2320.0), "dir": "v", "center": 5380.0},
	{"id": "rd_v_east", "name": "车站东路", "rect": Rect2(6530.0, 725.0, 130.0, 1815.0), "dir": "v", "center": 6595.0},
	{"id": "rd_v_south_w", "name": "南岸西巷", "rect": Rect2(520.0, 3485.0, 125.0, 590.0), "dir": "v", "center": 582.5},
	{"id": "rd_v_south_e", "name": "南岸东巷", "rect": Rect2(6155.0, 3505.0, 125.0, 570.0), "dir": "v", "center": 6217.5},
]

# Asymmetric stone arch bridges matching exact inner stone walkway widths
const BRIDGES: Array[Dictionary] = [
	{"id": "bridge_west", "x": 1760.0, "y": 2888.0, "walk_rect": Rect2(1708.0, 2642.0, 104.0, 492.0), "scale": Vector2(1.34, 1.48)},
	{"id": "bridge_center", "x": 3530.0, "y": 2888.0, "walk_rect": Rect2(3476.0, 2642.0, 108.0, 492.0), "scale": Vector2(1.40, 1.48)},
	{"id": "bridge_east", "x": 5380.0, "y": 2888.0, "walk_rect": Rect2(5328.0, 2642.0, 104.0, 492.0), "scale": Vector2(1.34, 1.48)},
]

# Pedestrian routing graph nodes aligned to storefront sidewalk centerlines (road_top - 52, or 2402 at Old St)
const GRAPH_NODES := {
	# Row 1W (y=703) & Row 1E (y=673)
	"r1w_vlane": Vector2(405.0, 703.0), "r1w_nwa": Vector2(1367.5, 703.0),
	"r1w_midw": Vector2(2255.0, 703.0), "r1w_ctrt": Vector2(3745.0, 703.0),
	"r1e_ctrt": Vector2(3745.0, 673.0), "r1e_ae": Vector2(4520.0, 673.0), "r1e_est": Vector2(6595.0, 673.0),

	# Row 2W (y=1263), Row 2C (y=1303), Row 2E (y=1243)
	"r2w_vlane": Vector2(405.0, 1263.0), "r2w_nwa": Vector2(1367.5, 1263.0), "r2w_midw": Vector2(2255.0, 1263.0),
	"r2c_midw": Vector2(2255.0, 1303.0), "r2c_aw": Vector2(2850.0, 1303.0), "r2c_ctrt": Vector2(3745.0, 1303.0), "r2c_ae": Vector2(4520.0, 1303.0),
	"r2e_ae": Vector2(4520.0, 1243.0), "r2e_ebr": Vector2(5380.0, 1243.0), "r2e_est": Vector2(6595.0, 1243.0),

	# Row 3W (y=1818), Row 3C (y=1798), Row 3E (y=1833)
	"r3w_vlane": Vector2(405.0, 1818.0), "r3w_wbr": Vector2(1760.0, 1818.0), "r3w_midw": Vector2(2255.0, 1818.0), "r3w_aw": Vector2(2850.0, 1818.0),
	"r3c_aw": Vector2(2850.0, 1798.0), "r3c_ctr": Vector2(3530.0, 1798.0), "r3c_ae": Vector2(4520.0, 1798.0),
	"r3e_ae": Vector2(4520.0, 1833.0), "r3e_ebr": Vector2(5380.0, 1833.0), "r3e_est": Vector2(6595.0, 1833.0),

	# Row 4W (y=2368), Row 4C Old St (y=2402), Row 4E (y=2363)
	"r4w_vlane": Vector2(405.0, 2368.0), "r4w_wbr": Vector2(1760.0, 2368.0),
	"r4c_wbr": Vector2(1760.0, 2402.0), "r4c_aw": Vector2(2850.0, 2402.0), "r4c_ctr": Vector2(3530.0, 2402.0), "r4c_ebr": Vector2(5380.0, 2402.0),
	"r4e_ebr": Vector2(5380.0, 2363.0), "r4e_est": Vector2(6595.0, 2363.0),

	# Row 5W (y=3433), Row 5E (y=3453)
	"r5w_svw": Vector2(582.5, 3433.0), "r5w_wbr": Vector2(1760.0, 3433.0), "r5w_ctr": Vector2(3530.0, 3433.0),
	"r5e_ctr": Vector2(3530.0, 3453.0), "r5e_ebr": Vector2(5380.0, 3453.0), "r5e_sve": Vector2(6217.5, 3453.0),

	# Row 6 Southern Rim (y=3923)
	"r6_svw": Vector2(582.5, 3923.0), "r6_ctr": Vector2(3530.0, 3923.0), "r6_sve": Vector2(6217.5, 3923.0),
}

const GRAPH_EDGES: Array = [
	# Horizontal chains per staggered tier
	["r1w_vlane", "r1w_nwa"], ["r1w_nwa", "r1w_midw"], ["r1w_midw", "r1w_ctrt"],
	["r1w_ctrt", "r1e_ctrt"],
	["r1e_ctrt", "r1e_ae"], ["r1e_ae", "r1e_est"],

	["r2w_vlane", "r2w_nwa"], ["r2w_nwa", "r2w_midw"], ["r2w_midw", "r2c_midw"],
	["r2c_midw", "r2c_aw"], ["r2c_aw", "r2c_ctrt"], ["r2c_ctrt", "r2c_ae"], ["r2c_ae", "r2e_ae"],
	["r2e_ae", "r2e_ebr"], ["r2e_ebr", "r2e_est"],

	["r3w_vlane", "r3w_wbr"], ["r3w_wbr", "r3w_midw"], ["r3w_midw", "r3w_aw"], ["r3w_aw", "r3c_aw"],
	["r3c_aw", "r3c_ctr"], ["r3c_ctr", "r3c_ae"], ["r3c_ae", "r3e_ae"],
	["r3e_ae", "r3e_ebr"], ["r3e_ebr", "r3e_est"],

	["r4w_vlane", "r4w_wbr"], ["r4w_wbr", "r4c_wbr"],
	["r4c_wbr", "r4c_aw"], ["r4c_aw", "r4c_ctr"], ["r4c_ctr", "r4c_ebr"], ["r4c_ebr", "r4e_ebr"],
	["r4e_ebr", "r4e_est"],

	["r5w_svw", "r5w_wbr"], ["r5w_wbr", "r5w_ctr"], ["r5w_ctr", "r5e_ctr"],
	["r5e_ctr", "r5e_ebr"], ["r5e_ebr", "r5e_sve"],

	["r6_svw", "r6_ctr"], ["r6_ctr", "r6_sve"],

	# Staggered Vertical Connectors & 3 Canal Bridges
	["r1w_vlane", "r2w_vlane"], ["r2w_vlane", "r3w_vlane"], ["r3w_vlane", "r4w_vlane"],
	["r1w_nwa", "r2w_nwa"],
	["r1w_midw", "r2w_midw"], ["r2c_midw", "r3w_midw"],
	["r2c_aw", "r3c_aw"], ["r3w_aw", "r4c_aw"],
	["r1e_ctrt", "r2c_ctrt"],
	["r1e_ae", "r2e_ae"], ["r2c_ae", "r3c_ae"],
	["r3w_wbr", "r4w_wbr"], ["r4c_wbr", "r5w_wbr"],
	["r3c_ctr", "r4c_ctr"], ["r4c_ctr", "r5w_ctr"], ["r5e_ctr", "r6_ctr"],
	["r2e_ebr", "r3e_ebr"], ["r3e_ebr", "r4e_ebr"], ["r4c_ebr", "r5e_ebr"],
	["r1e_est", "r2e_est"], ["r2e_est", "r3e_est"], ["r3e_est", "r4e_est"],
	["r5w_svw", "r6_svw"],
	["r5e_sve", "r6_sve"],
]

const CORNER_FILLET_RADIUS: float = 20.0
const BUS_LAYBY_RECT := Rect2(5060.0, 845.0, 320.0, 14.0)

# Curated paired storefronts flush seam; all other adjacent buildings get organic courtyard pockets
const PAIRED_SHOP_SEAMS := {
	"b_r1_barber|b_r1_noodle_w": 3.0,
	"b_r3_grocery_w|b_r3_noodle_w": 3.0,
	"b_r4_noodle_w|b_r4_barber_w": 3.0,
	"b_r4_b2_barber|b_coop": 3.0,
	"b_grocery|b_noodle": 3.0,
	"b_r4_c_barber|b_r4_c_dept": 3.0,
	"b_r4_e_grocery|b_r4_e_noodle": 3.0,
}

static var _cached_buildings: Array[Dictionary] = []
static var _cached_outer_paving_rects: Array[Rect2] = []
static var _cached_road_fillets: Array[Dictionary] = []
static var _cached_curb_segments: Array[Dictionary] = []
static var _cached_dash_rects: Array[Rect2] = []
static var _cached_crosswalk_rects: Array[Rect2] = []
static var _cached_props: Array[Dictionary] = []
static var _cached_adj: Dictionary = {}


static func _spec(id: String, tex_key: String, category: String, label: String, interact_id: String = "") -> Dictionary:
	return {"id": id, "tex_key": tex_key, "category": category, "label": label, "interact_id": interact_id}


static func _det_hash(s: String) -> int:
	var h := 2166136261
	for i in range(s.length()):
		h = int((h ^ s.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


static func _pack_organic_block_row(
	x_start: float,
	x_end: float,
	base_y: float,
	edge_a: String,
	edge_b: String,
	sidewalk_y: float,
	specs: Array[Dictionary]
) -> Array[Dictionary]:
	var n := specs.size()
	if n == 0:
		return []

	var end_pad_l := 16.0 if n == 1 else 14.0
	var end_pad_r := 16.0 if n == 1 else 14.0
	if n == 1 and str(specs[0]["id"]) in ["b_school", "b_factory_gate"]:
		end_pad_l = 24.0
		end_pad_r = 24.0

	var gaps: Array[float] = []
	var is_paired: Array[bool] = []
	var sum_gaps := 0.0
	var non_paired_count := 0
	for i in range(n - 1):
		var id_a := str(specs[i]["id"])
		var id_b := str(specs[i + 1]["id"])
		var pair_key := "%s|%s" % [id_a, id_b]
		var g := 0.0
		var paired := false
		if PAIRED_SHOP_SEAMS.has(pair_key):
			g = -float(PAIRED_SHOP_SEAMS[pair_key])
			paired = true
		else:
			var hv := _det_hash(pair_key)
			g = 20.0 + float(hv % 24)
			non_paired_count += 1
		gaps.append(g)
		is_paired.append(paired)
		sum_gaps += g

	var inner_span := (x_end - end_pad_r) - (x_start + end_pad_l)
	var avail_w := maxf(float(n) * 115.0, inner_span - sum_gaps)
	var raw_sum := 0.0
	for s in specs:
		var s_id := str(s["id"])
		raw_sum += float(WIDTH_WEIGHT_OVERRIDES.get(s_id, DEFAULT_WEIGHTS.get(str(s["tex_key"]), 280.0)))

	# Clamp upper scale so wide blocks stay proportioned cleanly while narrow flank blocks still fit inside inner_span
	var ratio := minf(avail_w / maxf(1.0, raw_sum), 1.06)
	var widths: Array[float] = []
	var sum_w := 0.0
	for s in specs:
		var bid := str(s["id"])
		var tex_key := str(s["tex_key"])
		var w := float(WIDTH_WEIGHT_OVERRIDES.get(bid, DEFAULT_WEIGHTS.get(tex_key, 280.0))) * ratio
		widths.append(w)
		sum_w += w

	# Spread remaining horizontal slack cleanly across padding and open courtyard pockets
	var slack := maxf(0.0, inner_span - (sum_w + sum_gaps))
	var cursor_x := x_start + end_pad_l
	if slack > 1.0:
		if non_paired_count > 0:
			var end_share := slack * 0.25
			cursor_x += end_share * 0.5
			var gap_bonus := (slack - end_share) / float(non_paired_count)
			for i in range(n - 1):
				if not is_paired[i]:
					gaps[i] += gap_bonus
		else:
			cursor_x += slack * 0.5

	var out: Array[Dictionary] = []
	for i in range(n):
		var s := specs[i]
		var bid := str(s["id"])
		var tex_key := str(s["tex_key"])
		var w := widths[i]
		var cx := cursor_x + w * 0.5

		# Every building sits flush along its adjacent street edge (y_offset = 0.0)
		var b_y := base_y
		var aspect := float(TEX_ASPECT.get(tex_key, 0.85))
		var vis_h := w * aspect
		var col_h := clampf(vis_h * 0.34, 72.0, 128.0)
		var col_w := maxf(40.0, w - 10.0)
		var col_rect := Rect2(cx - col_w * 0.5, b_y - col_h - 4.0, col_w, col_h)

		out.append({
			"id": bid,
			"tex_key": tex_key,
			"category": str(s["category"]),
			"label": str(s["label"]),
			"pos": Vector2(cx, b_y),
			"base_y": base_y,
			"y_offset": 0.0,
			"target_w": w,
			"col_rect": col_rect,
			"door_pos": Vector2(cx, b_y + 24.0),
			"street_pos": Vector2(cx, sidewalk_y),
			"edge_a": edge_a,
			"edge_b": edge_b,
			"interact_id": str(s.get("interact_id", "")),
			"block_span": Vector2(x_start, x_end),
		})
		if i < n - 1:
			cursor_x += w + gaps[i]
	return out


static func get_buildings() -> Array[Dictionary]:
	if not _cached_buildings.is_empty():
		return _cached_buildings

	var list: Array[Dictionary] = []

	# === Row 1W: North West Street (rd_north_w top=755 -> base_y=651, sw=703) ===
	list += _pack_organic_block_row(505.0, 1275.0, 651.0, "r1w_vlane", "r1w_nwa", 703.0, [
		_spec("b_factory_gate", "factory_gate", "factory", "双桥纺织厂", "factory"),
	])
	list += _pack_organic_block_row(1460.0, 2155.0, 651.0, "r1w_nwa", "r1w_midw", 703.0, [
		_spec("b_r1_house_a", "courtyard_house", "home", "北街宅院"),
		_spec("b_r1_apt_b", "apartment_brick", "home", "机关宿舍楼"),
	])
	list += _pack_organic_block_row(2355.0, 3640.0, 651.0, "r1w_midw", "r1w_ctrt", 703.0, [
		_spec("b_town_gov", "town_gov", "gov", "双桥镇人民政府", "town_gov"),
		_spec("b_r1_barber", "barber_photo", "shop", "国营照相美发", "barber_photo"),
		_spec("b_r1_noodle_w", "noodle_shop", "shop", "府前早点铺", "noodle_shop"),
		_spec("b_r1_dept", "dept_arcade", "shop", "双桥百货大楼", "grocery"),
	])

	# === Row 1E: North East Street (rd_north_e top=725 -> base_y=621, sw=673) ===
	list += _pack_organic_block_row(3845.0, 4425.0, 621.0, "r1e_ctrt", "r1e_ae", 673.0, [
		_spec("b_school", "school", "school", "双桥镇中心小学", "school"),
	])
	list += _pack_organic_block_row(4615.0, 6490.0, 621.0, "r1e_ae", "r1e_est", 673.0, [
		_spec("b_r1_house_c1", "courtyard_house", "home", "百货巷宅"),
		_spec("b_r1_noodle_e", "noodle_shop", "shop", "车站面馆", "noodle_shop"),
		_spec("b_bus_station", "bus_station", "station", "双桥汽车站", "bus_station"),
		_spec("b_r1_grocery", "grocery", "shop", "站前副食", "grocery"),
		_spec("b_r1_apt_e", "apartment_stucco", "home", "车站宿舍"),
		_spec("b_r1_flank_e", "courtyard_house", "home", "东站民居"),
	])

	# === Row 2W: West Factory Lane (rd_n2_w top=1315 -> base_y=1211, sw=1263) ===
	list += _pack_organic_block_row(505.0, 1275.0, 1211.0, "r2w_vlane", "r2w_nwa", 1263.0, [
		_spec("b_r1_apt_w", "apartment_stucco", "home", "振镇一村"),
		_spec("b_clinic", "clinic", "clinic", "双桥镇卫生院", "clinic"),
		_spec("b_post", "post_office", "post", "中国邮政所", "post_office"),
	])
	list += _pack_organic_block_row(1460.0, 2155.0, 1211.0, "r2w_nwa", "r2w_midw", 1263.0, [
		_spec("b_r2_flank_w", "courtyard_house", "home", "西厂住宅"),
		_spec("b_r2_worker_apt", "apartment_brick", "home", "工人新村"),
		_spec("b_r2_noodle_a", "noodle_shop", "shop", "厂门口面摊", "noodle_shop"),
		_spec("b_r2_house_c2", "courtyard_house", "home", "石榴巷民居"),
	])

	# === Row 2C: Xincun Mid Alley (rd_n2_c top=1355 -> base_y=1251, sw=1303) ===
	list += _pack_organic_block_row(2355.0, 2755.0, 1251.0, "r2c_midw", "r2c_aw", 1303.0, [
		_spec("b_r2_clinic_w", "clinic", "clinic", "厂区医务室", "clinic"),
	])
	list += _pack_organic_block_row(2945.0, 3645.0, 1251.0, "r2c_aw", "r2c_ctrt", 1303.0, [
		_spec("b_r2_house_b1", "courtyard_house", "home", "李家老宅"),
		_spec("b_r2_apt_b1", "apartment_stucco", "home", "新村二幢"),
	])
	list += _pack_organic_block_row(3845.0, 4425.0, 1251.0, "r2c_ctrt", "r2c_ae", 1303.0, [
		_spec("b_r2_apt_b2", "apartment_brick", "home", "红砖筒子楼"),
		_spec("b_r2_barber_b", "barber_photo", "shop", "新村理发室", "barber_photo"),
	])

	# === Row 2E: East Residence Street (rd_n2_e top=1295 -> base_y=1191, sw=1243) ===
	list += _pack_organic_block_row(4615.0, 5275.0, 1191.0, "r2e_ae", "r2e_ebr", 1243.0, [
		_spec("b_r2_clinic_c", "clinic", "clinic", "社区卫生站", "clinic"),
		_spec("b_r2_noodle_c", "noodle_shop", "shop", "阿芳米线", "noodle_shop"),
		_spec("b_r2_apt_c2", "apartment_stucco", "home", "书院北舍"),
	])
	list += _pack_organic_block_row(5485.0, 6490.0, 1191.0, "r2e_ebr", "r2e_est", 1243.0, [
		_spec("b_r2_apt_e1", "apartment_brick", "home", "东苑一栋"),
		_spec("b_r2_house_e", "courtyard_house", "home", "张叔小院"),
		_spec("b_r2_apt_e2", "apartment_stucco", "home", "东苑二栋"),
		_spec("b_r2_post_e", "post_office", "post", "东区代办所", "post_office"),
	])

	# === Row 3W: West Mid Alley (rd_mid_w top=1870 -> base_y=1766, sw=1818) ===
	list += _pack_organic_block_row(505.0, 1655.0, 1766.0, "r3w_vlane", "r3w_wbr", 1818.0, [
		_spec("b_r3_flank_w", "courtyard_house", "home", "西河人家"),
		_spec("b_r3_apt_w", "apartment_brick", "home", "西桥宿舍楼"),
		_spec("b_r3_house_w", "courtyard_house", "home", "老井民居"),
		_spec("b_r3_grocery_w", "grocery", "shop", "建国杂货铺", "grocery"),
	])
	list += _pack_organic_block_row(1865.0, 2155.0, 1766.0, "r3w_wbr", "r3w_midw", 1818.0, [
		_spec("b_r3_noodle_w", "noodle_shop", "shop", "砂锅米线店", "noodle_shop"),
	])
	list += _pack_organic_block_row(2355.0, 2755.0, 1766.0, "r3w_midw", "r3w_aw", 1818.0, [
		_spec("b_r3_b1_house", "courtyard_house", "home", "老弄堂竹院"),
	])

	# === Row 3C: Central Back Lane (rd_mid_c top=1850 -> base_y=1746, sw=1798) ===
	list += _pack_organic_block_row(2945.0, 3425.0, 1746.0, "r3c_aw", "r3c_ctr", 1798.0, [
		_spec("b_r3_b1_apt", "apartment_stucco", "home", "竹巷居民楼"),
		_spec("b_r3_b2_house", "courtyard_house", "home", "中街大院"),
	])
	list += _pack_organic_block_row(3635.0, 4425.0, 1746.0, "r3c_ctr", "r3c_ae", 1798.0, [
		_spec("b_r3_b2_barber", "barber_photo", "shop", "群英美发店", "barber_photo"),
		_spec("b_r3_c_dept", "dept_arcade", "shop", "光明录像厅", "grocery"),
	])

	# === Row 3E: East Mid Alley (rd_mid_e top=1885 -> base_y=1781, sw=1833) ===
	list += _pack_organic_block_row(4615.0, 5275.0, 1781.0, "r3e_ae", "r3e_ebr", 1833.0, [
		_spec("b_r3_c_apt1", "apartment_stucco", "home", "邮电家属楼"),
		_spec("b_r3_c_house", "courtyard_house", "home", "槐树老宅"),
		_spec("b_r3_c_apt2", "apartment_brick", "home", "商业局宿舍"),
	])
	list += _pack_organic_block_row(5485.0, 6490.0, 1781.0, "r3e_ebr", "r3e_est", 1833.0, [
		_spec("b_r3_e_house1", "courtyard_house", "home", "东巷院落"),
		_spec("b_r3_e_clinic", "clinic", "clinic", "便民诊所", "clinic"),
		_spec("b_r3_e_apt", "apartment_stucco", "home", "东街居民楼"),
		_spec("b_r3_e_noodle", "noodle_shop", "shop", "汤包早茶", "noodle_shop"),
	])

	# === Row 4W: Old Market West Wing (rd_old_w top=2420 -> base_y=2316, sw=2368) ===
	list += _pack_organic_block_row(505.0, 1655.0, 2316.0, "r4w_vlane", "r4w_wbr", 2368.0, [
		_spec("b_r4_house_w", "courtyard_house", "home", "王大娘家"),
		_spec("b_r4_noodle_w", "noodle_shop", "shop", "西桥早点铺", "noodle_shop"),
		_spec("b_r4_barber_w", "barber_photo", "shop", "红星理发店", "barber_photo"),
		_spec("b_r4_grocery_w", "grocery", "shop", "西市杂货店", "grocery"),
	])

	# === Row 4C: Shuangqiao Old Commercial Hub (rd_old top=2475 -> base_y=2340, sw=2402) ===
	list += _pack_organic_block_row(1865.0, 2755.0, 2340.0, "r4c_wbr", "r4c_aw", 2402.0, [
		_spec("b_r4_b1_house", "courtyard_house", "home", "桥西旧居"),
		_spec("b_lottery", "lottery", "lottery", "中国体育彩票", "lottery"),
	])
	list += _pack_organic_block_row(2945.0, 3425.0, 2340.0, "r4c_aw", "r4c_ctr", 2402.0, [
		_spec("b_r4_b2_barber", "barber_photo", "shop", "红霞照相馆", "barber_photo"),
		_spec("b_coop", "coop", "shop", "双桥镇供销社", "coop"),
	])
	list += _pack_organic_block_row(3635.0, 5275.0, 2340.0, "r4c_ctr", "r4c_ebr", 2402.0, [
		_spec("b_grocery", "grocery", "shop", "便民副食店", "grocery"),
		_spec("b_noodle", "noodle_shop", "shop", "老桥面馆", "noodle_shop"),
		_spec("b_r4_c_barber", "barber_photo", "shop", "双桥美发照相", "barber_photo"),
		_spec("b_r4_c_dept", "dept_arcade", "shop", "先锋百货录像厅", "grocery"),
		_spec("b_r4_e_house1", "courtyard_house", "home", "东桥民居"),
		_spec("b_r4_e_grocery", "grocery", "shop", "利民烟酒铺", "grocery"),
	])

	# === Row 4E: East Canal Market Wing (rd_old_e top=2415 -> base_y=2311, sw=2363) ===
	list += _pack_organic_block_row(5485.0, 6490.0, 2311.0, "r4e_ebr", "r4e_est", 2363.0, [
		_spec("b_r4_e_noodle", "noodle_shop", "shop", "夜宵汤面摊", "noodle_shop"),
		_spec("b_r4_e_house2", "courtyard_house", "home", "东街大院"),
		_spec("b_r4_flank_e", "apartment_brick", "home", "水运站宿舍"),
	])

	# === Row 5: South Bank Jiangnan Canal Neighborhoods (staggered W/E, roofs stay cleanly south of canal) ===
	list += _pack_organic_block_row(680.0, 1655.0, 3381.0, "r5w_svw", "r5w_wbr", 3433.0, [
		_spec("b_r1_flank_w", "courtyard_house", "home", "城西老宅"),
		_spec("b_r5_w1", "courtyard_house", "home", "河畔白墙宅"),
		_spec("b_r5_w_tea", "noodle_shop", "shop", "南桥茶馆", "noodle_shop"),
	])
	list += _pack_organic_block_row(1865.0, 3425.0, 3381.0, "r5w_wbr", "r5w_ctr", 3433.0, [
		_spec("b_r5_w2", "courtyard_house", "home", "柳荫人家"),
		_spec("b_r5_w_apt", "apartment_stucco", "home", "水乡新居楼"),
		_spec("b_r5_e1", "courtyard_house", "home", "江南老屋"),
		_spec("b_r3_flank_e", "apartment_stucco", "home", "站南公寓"),
	])
	list += _pack_organic_block_row(3635.0, 5275.0, 3401.0, "r5e_ctr", "r5e_ebr", 3453.0, [
		_spec("b_r5_e_apt", "apartment_brick", "home", "南岸红砖楼"),
		_spec("b_r5_e2", "courtyard_house", "home", "小陈租住屋"),
		_spec("b_r5_e_groc", "grocery", "shop", "河南小卖部", "grocery"),
	])
	list += _pack_organic_block_row(5485.0, 6120.0, 3401.0, "r5e_ebr", "r5e_sve", 3453.0, [
		_spec("b_r5_e_tea", "noodle_shop", "shop", "东岸竹茶轩", "noodle_shop"),
		_spec("b_r2_flank_e", "courtyard_house", "home", "东门平房"),
	])

	# === Row 6: Southern Rim Cozy Cottages (rd_south_rim top=3975 -> base_y=3871, sw=3923) ===
	list += _pack_organic_block_row(820.0, 3260.0, 3871.0, "r6_svw", "r6_ctr", 3923.0, [
		_spec("b_r4_flank_w", "courtyard_house", "home", "西门老宅"),
		_spec("b_r6_w1", "courtyard_house", "home", "南巷竹篱宅"),
		_spec("b_r6_w2", "grocery", "shop", "巷尾杂货铺", "grocery"),
		_spec("b_r6_w3", "courtyard_house", "home", "青石南院"),
	])
	list += _pack_organic_block_row(3780.0, 5940.0, 3871.0, "r6_ctr", "r6_sve", 3923.0, [
		_spec("b_r6_e1", "courtyard_house", "home", "南园老屋"),
		_spec("b_r6_e2", "barber_photo", "shop", "南巷裁缝理发", "barber_photo"),
		_spec("b_r6_e3", "courtyard_house", "home", "荷塘农舍"),
	])

	_cached_buildings = list
	return _cached_buildings


static func get_building(bldg_id: String) -> Dictionary:
	for b in get_buildings():
		if str(b.get("id", "")) == bldg_id:
			return b
	return {}


static func get_building_block_infill_rects() -> Array[Rect2]:
	return []


static func get_shop_brick_rects() -> Array[Rect2]:
	return []


static func is_point_in_shop_brick_area(_pos: Vector2) -> bool:
	return false


static func _subtract_rect_from_list(rects: Array[Rect2], cutter: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rects:
		if not r.intersects(cutter):
			out.append(r)
			continue
		var inter := r.intersection(cutter)
		if inter.size.x <= 0.01 or inter.size.y <= 0.01:
			out.append(r)
			continue
		if inter.position.y > r.position.y + 0.01:
			out.append(Rect2(r.position.x, r.position.y, r.size.x, inter.position.y - r.position.y))
		if inter.end.y < r.end.y - 0.01:
			out.append(Rect2(r.position.x, inter.end.y, r.size.x, r.end.y - inter.end.y))
		if inter.position.x > r.position.x + 0.01:
			out.append(Rect2(r.position.x, inter.position.y, inter.position.x - r.position.x, inter.size.y))
		if inter.end.x < r.end.x - 0.01:
			out.append(Rect2(inter.end.x, inter.position.y, r.end.x - inter.end.x, inter.size.y))
	return out


static func get_outer_paving_rects() -> Array[Rect2]:
	if not _cached_outer_paving_rects.is_empty():
		return _cached_outer_paving_rects

	var canal_bot := CANAL_SOUTH_CURB_Y + 30.0
	var regions: Array[Rect2] = [
		Rect2(0.0, 0.0, WORLD_SIZE.x, CANAL_WALL_Y),
		Rect2(0.0, canal_bot, WORLD_SIZE.x, WORLD_SIZE.y - canal_bot),
	]
	for rd in ASPHALT_ROADS:
		regions = _subtract_rect_from_list(regions, rd["rect"] as Rect2)
	regions = _subtract_rect_from_list(regions, BUS_LAYBY_RECT)

	_cached_outer_paving_rects = regions
	return _cached_outer_paving_rects


static func get_sidewalk_rects() -> Array[Rect2]:
	return get_outer_paving_rects()


static func _subtract_intervals(base_a: float, base_b: float, cuts: Array) -> Array[Vector2]:
	var sorted_cuts := cuts.duplicate()
	sorted_cuts.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.x < v.x)
	var spans: Array[Vector2] = []
	var cur := base_a
	for c in sorted_cuts:
		var cx0 := float((c as Vector2).x)
		var cx1 := float((c as Vector2).y)
		if cx1 <= base_a or cx0 >= base_b:
			continue
		if cx0 > cur + 0.5:
			spans.append(Vector2(cur, minf(cx0, base_b)))
		cur = maxf(cur, cx1)
	if cur < base_b - 0.5:
		spans.append(Vector2(cur, base_b))
	return spans


static func get_road_corner_fillets() -> Array[Dictionary]:
	if not _cached_road_fillets.is_empty():
		return _cached_road_fillets

	var h_roads: Array[Rect2] = []
	var v_roads: Array[Rect2] = []
	for rd in ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_roads.append(rd["rect"] as Rect2)
		else:
			v_roads.append(rd["rect"] as Rect2)

	var fillets: Array[Dictionary] = []
	var r := CORNER_FILLET_RADIUS
	for hr in h_roads:
		for vr in v_roads:
			if not hr.intersects(vr):
				continue
			var ix0 := maxf(hr.position.x, vr.position.x)
			var ix1 := minf(hr.end.x, vr.end.x)
			var iy0 := maxf(hr.position.y, vr.position.y)
			var iy1 := minf(hr.end.y, vr.end.y)
			var corners := [
				{"pt": Vector2(ix0, iy0), "sx": -1.0, "sy": -1.0},
				{"pt": Vector2(ix1, iy0), "sx": 1.0, "sy": -1.0},
				{"pt": Vector2(ix0, iy1), "sx": -1.0, "sy": 1.0},
				{"pt": Vector2(ix1, iy1), "sx": 1.0, "sy": 1.0},
			]
			for c in corners:
				var corner_pt: Vector2 = c["pt"]
				var sx := float(c["sx"])
				var sy := float(c["sy"])
				var probe := corner_pt + Vector2(sx * 8.0, sy * 8.0)
				if probe.x < 100.0 or probe.x > WORLD_SIZE.x - 100.0:
					continue
				if probe.y < 100.0 or probe.y > WORLD_SIZE.y - 60.0:
					continue
				if probe.y >= CANAL_WALL_Y - 10.0 and probe.y <= CANAL_SOUTH_CURB_Y + 36.0:
					continue
				var on_road := false
				for rd in ASPHALT_ROADS:
					if (rd["rect"] as Rect2).has_point(probe):
						on_road = true
						break
				if on_road:
					continue
				if not is_point_on_asphalt_road(corner_pt + Vector2(sx * 8.0, -sy * 8.0)):
					continue
				if not is_point_on_asphalt_road(corner_pt + Vector2(-sx * 8.0, sy * 8.0)):
					continue

				var arc_center := corner_pt + Vector2(sx * r, sy * r)
				var poly := PackedVector2Array([corner_pt])
				var steps := 6
				for s in range(steps + 1):
					var t := float(s) / float(steps)
					var ang := t * (PI * 0.5)
					poly.append(Vector2(arc_center.x - sx * r * sin(ang), arc_center.y - sy * r * cos(ang)))

				var arc_pts := PackedVector2Array()
				for s in range(steps + 1):
					var t := float(s) / float(steps)
					var ang := t * (PI * 0.5)
					arc_pts.append(Vector2(arc_center.x - sx * r * sin(ang), arc_center.y - sy * r * cos(ang)))

				fillets.append({
					"corner": corner_pt,
					"sx": sx,
					"sy": sy,
					"radius": r,
					"poly": poly,
					"arc_pts": arc_pts,
					"bounds": Rect2(minf(corner_pt.x, corner_pt.x + sx * r), minf(corner_pt.y, corner_pt.y + sy * r), r, r),
				})

	_cached_road_fillets = fillets
	return _cached_road_fillets


static func get_curb_segments() -> Array[Dictionary]:
	if not _cached_curb_segments.is_empty():
		return _cached_curb_segments

	var h_roads: Array[Rect2] = []
	var v_roads: Array[Rect2] = []
	for rd in ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_roads.append(rd["rect"] as Rect2)
		else:
			v_roads.append(rd["rect"] as Rect2)

	var fillets := get_road_corner_fillets()
	var segs: Array[Dictionary] = []

	# 1. Horizontal curb segments strictly OUTSIDE all road interiors
	for hr in h_roads:
		for side_idx in range(2):
			var is_top := (side_idx == 0)
			var edge_y := hr.position.y if is_top else hr.end.y
			var sy := -1.0 if is_top else 1.0
			var cuts: Array[Vector2] = []

			for vr in v_roads:
				var crosses := (vr.position.y < edge_y - 1.0 and vr.end.y > edge_y - 1.0) if is_top else (vr.position.y < edge_y + 1.0 and vr.end.y > edge_y + 1.0)
				if crosses:
					cuts.append(Vector2(vr.position.x, vr.end.x))

			for hr2 in h_roads:
				if hr2 == hr:
					continue
				if hr2.position.y < edge_y + 1.0 and hr2.end.y > edge_y - 1.0:
					var inter_x0 := maxf(hr.position.x, hr2.position.x)
					var inter_x1 := minf(hr.end.x, hr2.end.x)
					if inter_x1 > inter_x0:
						cuts.append(Vector2(inter_x0, inter_x1))

			if not is_top and absf(edge_y - BUS_LAYBY_RECT.position.y) < 1.0:
				cuts.append(Vector2(BUS_LAYBY_RECT.position.x, BUS_LAYBY_RECT.end.x))

			for fl in fillets:
				var cpt: Vector2 = fl["corner"]
				if absf(cpt.y - edge_y) < 1.0 and float(fl["sy"]) == sy:
					var rad := float(fl["radius"])
					cuts.append(Vector2(cpt.x - rad, cpt.x) if float(fl["sx"]) < 0.0 else Vector2(cpt.x, cpt.x + rad))

			for sp in _subtract_intervals(hr.position.x, hr.end.x, cuts):
				if sp.y - sp.x <= 4.0:
					continue
				var cy := edge_y - 10.0 if is_top else edge_y
				segs.append({"dir": "h", "side": "top" if is_top else "bottom", "rect": Rect2(sp.x, cy, sp.y - sp.x, 10.0)})

		# Bus lay-by south curb
		if absf(hr.end.y - BUS_LAYBY_RECT.position.y) < 1.0:
			segs.append({"dir": "h", "side": "bottom", "rect": Rect2(BUS_LAYBY_RECT.position.x - 9.0, BUS_LAYBY_RECT.end.y, BUS_LAYBY_RECT.size.x + 18.0, 10.0)})
			segs.append({"dir": "v", "side": "left", "rect": Rect2(BUS_LAYBY_RECT.position.x - 9.0, BUS_LAYBY_RECT.position.y + 10.0, 9.0, BUS_LAYBY_RECT.size.y - 10.0)})
			segs.append({"dir": "v", "side": "right", "rect": Rect2(BUS_LAYBY_RECT.end.x, BUS_LAYBY_RECT.position.y + 10.0, 9.0, BUS_LAYBY_RECT.size.y - 10.0)})

		# Dead-end vertical curb caps subtracted cleanly against BOTH vertical and other horizontal roads
		for end_idx in range(2):
			var is_left := (end_idx == 0)
			var edge_x := hr.position.x if is_left else hr.end.x
			var cap_x := edge_x - 9.0 if is_left else edge_x
			var cap_cuts: Array[Vector2] = []
			for vr in v_roads:
				if vr.position.x < edge_x + 1.0 and vr.end.x > edge_x - 1.0:
					cap_cuts.append(Vector2(vr.position.y, vr.end.y))
			for hr2 in h_roads:
				if hr2 == hr:
					continue
				if hr2.position.x < edge_x + 1.0 and hr2.end.x > edge_x - 1.0:
					cap_cuts.append(Vector2(hr2.position.y, hr2.end.y))
			for sp in _subtract_intervals(hr.position.y, hr.end.y, cap_cuts):
				if sp.y - sp.x <= 4.0:
					continue
				segs.append({"dir": "v", "side": "left" if is_left else "right", "rect": Rect2(cap_x, sp.x, 9.0, sp.y - sp.x)})

	# 2. Vertical curb segments strictly OUTSIDE vertical and horizontal road interiors
	for vr in v_roads:
		for side_idx in range(2):
			var is_left := (side_idx == 0)
			var edge_x := vr.position.x if is_left else vr.end.x
			var sx := -1.0 if is_left else 1.0
			var cuts: Array[Vector2] = [Vector2(CANAL_WALL_Y, CANAL_SOUTH_CURB_Y + 30.0)]

			for hr in h_roads:
				if hr.position.x < edge_x + 1.0 and hr.end.x > edge_x - 1.0:
					cuts.append(Vector2(hr.position.y, hr.end.y))

			for fl in fillets:
				var cpt: Vector2 = fl["corner"]
				if absf(cpt.x - edge_x) < 1.0 and float(fl["sx"]) == sx:
					var rad := float(fl["radius"])
					cuts.append(Vector2(cpt.y - rad, cpt.y) if float(fl["sy"]) < 0.0 else Vector2(cpt.y, cpt.y + rad))

			for sp in _subtract_intervals(vr.position.y, vr.end.y, cuts):
				if sp.y - sp.x <= 4.0:
					continue
				var cx := edge_x - 9.0 if is_left else edge_x
				segs.append({"dir": "v", "side": "left" if is_left else "right", "rect": Rect2(cx, sp.x, 9.0, sp.y - sp.x)})

	_cached_curb_segments = segs
	return _cached_curb_segments


static func get_road_dash_rects() -> Array[Rect2]:
	if not _cached_dash_rects.is_empty():
		return _cached_dash_rects

	var h_roads: Array[Rect2] = []
	var v_roads: Array[Rect2] = []
	for rd in ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_roads.append(rd["rect"] as Rect2)
		else:
			v_roads.append(rd["rect"] as Rect2)

	var inter_boxes: Array[Rect2] = []
	for hr in h_roads:
		for vr in v_roads:
			if hr.intersects(vr):
				inter_boxes.append(hr.intersection(vr).grow(22.0))

	var dashes: Array[Rect2] = []
	for rd in ASPHALT_ROADS:
		var r: Rect2 = rd["rect"]
		if str(rd["dir"]) == "h":
			var cy := float(rd["center"])
			var x := r.position.x + 28.0
			while x < r.end.x - 40.0:
				var dash := Rect2(x, cy - 2.0, 34.0, 4.0)
				var blocked := false
				for ib in inter_boxes:
					if ib.intersects(dash):
						blocked = true
						break
				if not blocked:
					dashes.append(dash)
				x += 82.0
		else:
			var cx := float(rd["center"])
			var y := r.position.y + 28.0
			while y < r.end.y - 40.0:
				var dash := Rect2(cx - 2.0, y, 4.0, 34.0)
				if dash.end.y > CANAL_WALL_Y - 12.0 and dash.position.y < CANAL_SOUTH_CURB_Y + 42.0:
					y += 82.0
					continue
				var blocked := false
				for ib in inter_boxes:
					if ib.intersects(dash):
						blocked = true
						break
				if not blocked:
					dashes.append(dash)
				y += 82.0

	_cached_dash_rects = dashes
	return _cached_dash_rects


static func get_crosswalk_rects() -> Array[Rect2]:
	if not _cached_crosswalk_rects.is_empty():
		return _cached_crosswalk_rects

	var xws: Array[Rect2] = []
	var h_roads: Array[Rect2] = []
	var v_roads: Array[Rect2] = []
	for rd in ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_roads.append(rd["rect"] as Rect2)
		else:
			v_roads.append(rd["rect"] as Rect2)

	for hr in h_roads:
		for vr in v_roads:
			if not hr.intersects(vr):
				continue
			if vr.size.x >= 125.0 and hr.position.x < vr.position.x - 40.0 and hr.end.x > vr.end.x + 40.0:
				var cx := (vr.position.x + vr.end.x) * 0.5
				for i in range(-3, 4):
					var off := float(i) * 16.0 - 4.0
					xws.append(Rect2(cx + off, hr.position.y + 6.0, 7.0, 18.0))
					xws.append(Rect2(cx + off, hr.end.y - 24.0, 7.0, 18.0))
	_cached_crosswalk_rects = xws
	return _cached_crosswalk_rects


static func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _prop_spec(prop_type: String, pos: Vector2) -> Dictionary:
	match prop_type:
		"willow_tree":
			return {"type": prop_type, "pos": pos, "target_w": 184.0, "solid": true, "col_type": "circle", "col_size": Vector2(14.0, 14.0), "shadow_scale": Vector2(2.1, 1.1), "is_lamp": false}
		"osmanthus_tree":
			return {"type": prop_type, "pos": pos, "target_w": 150.0, "solid": true, "col_type": "circle", "col_size": Vector2(14.0, 14.0), "shadow_scale": Vector2(1.85, 1.0), "is_lamp": false}
		"flower_planter":
			return {"type": prop_type, "pos": pos, "target_w": 78.0, "solid": true, "col_type": "rect", "col_size": Vector2(60.0, 20.0), "shadow_scale": Vector2(0.95, 0.55), "is_lamp": false}
		"wooden_bench":
			return {"type": prop_type, "pos": pos, "target_w": 92.0, "solid": true, "col_type": "rect", "col_size": Vector2(78.0, 18.0), "shadow_scale": Vector2(1.10, 0.55), "is_lamp": false}
		"cargo_crates":
			return {"type": prop_type, "pos": pos, "target_w": 74.0, "solid": true, "col_type": "rect", "col_size": Vector2(58.0, 22.0), "shadow_scale": Vector2(0.95, 0.55), "is_lamp": false}
		"vintage_bicycle":
			return {"type": prop_type, "pos": pos, "target_w": 80.0, "solid": false, "col_type": "rect", "col_size": Vector2(48.0, 12.0), "shadow_scale": Vector2(0.90, 0.48), "is_lamp": false}
		"street_lamp":
			return {"type": prop_type, "pos": pos, "target_w": 56.0, "solid": true, "col_type": "circle", "col_size": Vector2(9.0, 9.0), "shadow_scale": Vector2(0.65, 0.45), "is_lamp": true}
		"stone_bollard":
			return {"type": prop_type, "pos": pos, "target_w": 34.0, "solid": true, "col_type": "circle", "col_size": Vector2(10.0, 10.0), "shadow_scale": Vector2(0.55, 0.38), "is_lamp": false}
		"mailbox":
			return {"type": prop_type, "pos": pos, "target_w": 44.0, "solid": true, "col_type": "circle", "col_size": Vector2(12.0, 12.0), "shadow_scale": Vector2(0.70, 0.45), "is_lamp": false}
		"trash_bin":
			return {"type": prop_type, "pos": pos, "target_w": 44.0, "solid": true, "col_type": "circle", "col_size": Vector2(11.0, 11.0), "shadow_scale": Vector2(0.68, 0.44), "is_lamp": false}
		"utility_pole":
			return {"type": prop_type, "pos": pos, "target_w": 60.0, "solid": true, "col_type": "circle", "col_size": Vector2(10.0, 10.0), "shadow_scale": Vector2(0.75, 0.48), "is_lamp": false}
		"pedicab":
			return {"type": prop_type, "pos": pos, "target_w": 104.0, "solid": true, "col_type": "rect", "col_size": Vector2(68.0, 20.0), "shadow_scale": Vector2(1.25, 0.62), "is_lamp": false}
		"notice_board":
			return {"type": prop_type, "pos": pos, "target_w": 108.0, "solid": true, "col_type": "rect", "col_size": Vector2(88.0, 18.0), "shadow_scale": Vector2(1.25, 0.56), "is_lamp": false}
		"phone_booth":
			return {"type": prop_type, "pos": pos, "target_w": 66.0, "solid": true, "col_type": "rect", "col_size": Vector2(46.0, 22.0), "shadow_scale": Vector2(0.88, 0.52), "is_lamp": false}
		"newsstand":
			return {"type": prop_type, "pos": pos, "target_w": 116.0, "solid": true, "col_type": "rect", "col_size": Vector2(94.0, 28.0), "shadow_scale": Vector2(1.38, 0.68), "is_lamp": false}
		"fire_hydrant":
			return {"type": prop_type, "pos": pos, "target_w": 38.0, "solid": true, "col_type": "circle", "col_size": Vector2(10.0, 10.0), "shadow_scale": Vector2(0.58, 0.40), "is_lamp": false}
		"stone_lantern":
			return {"type": prop_type, "pos": pos, "target_w": 48.0, "solid": true, "col_type": "circle", "col_size": Vector2(11.0, 11.0), "shadow_scale": Vector2(0.68, 0.44), "is_lamp": true}
		"water_pump":
			return {"type": prop_type, "pos": pos, "target_w": 58.0, "solid": true, "col_type": "circle", "col_size": Vector2(13.0, 13.0), "shadow_scale": Vector2(0.82, 0.50), "is_lamp": false}
		"ceramic_jar":
			return {"type": prop_type, "pos": pos, "target_w": 48.0, "solid": true, "col_type": "circle", "col_size": Vector2(13.0, 13.0), "shadow_scale": Vector2(0.78, 0.48), "is_lamp": false}
		"bamboo_drying_rack":
			return {"type": prop_type, "pos": pos, "target_w": 102.0, "solid": true, "col_type": "rect", "col_size": Vector2(84.0, 22.0), "shadow_scale": Vector2(1.20, 0.58), "is_lamp": false}
		_:
			return {"type": prop_type, "pos": pos, "target_w": 64.0, "solid": true, "col_type": "circle", "col_size": Vector2(10.0, 10.0), "shadow_scale": Vector2(0.8, 0.5), "is_lamp": false}


static func get_prop_col_rect(p_spec: Dictionary) -> Rect2:
	var p: Vector2 = p_spec["pos"]
	var col_sz: Vector2 = p_spec.get("col_size", Vector2(12.0, 12.0))
	if str(p_spec.get("col_type", "circle")) == "circle":
		var r := col_sz.x
		return Rect2(p.x - r, p.y - 4.0 - r, r * 2.0, r * 2.0)
	return Rect2(p.x - col_sz.x * 0.5, p.y - col_sz.y * 0.9, col_sz.x, col_sz.y)


static func _is_prop_candidate_safe(cand: Dictionary, placed: Array[Dictionary], bldgs: Array[Dictionary]) -> bool:
	var pos: Vector2 = cand["pos"]
	var ptype := str(cand["type"])
	var col_sz: Vector2 = cand["col_size"]
	var fp_half_w := col_sz.x if str(cand["col_type"]) == "circle" else col_sz.x * 0.5
	var fp_h := (col_sz.x * 2.0) if str(cand["col_type"]) == "circle" else col_sz.y
	var fp := Rect2(pos.x - fp_half_w - 6.0, pos.y - fp_h - 6.0, (fp_half_w + 6.0) * 2.0, fp_h + 12.0)
	var graph_y_r := fp_h * 0.5

	if pos.x < CAMERA_LIMIT_RECT.position.x + 16.0 or pos.x > CAMERA_LIMIT_RECT.end.x - 16.0 or pos.y < CAMERA_LIMIT_RECT.position.y + 40.0 or pos.y > CAMERA_LIMIT_RECT.end.y - 20.0:
		return false
	if pos.distance_to(PLAYER_START_POS) < 92.0:
		return false
	if pos.y >= CANAL_WALL_Y - 14.0 and pos.y <= CANAL_GRASS_TOP + 22.0:
		return false
	if is_point_on_asphalt_road(pos):
		return false
	for rd in ASPHALT_ROADS:
		if (rd["rect"] as Rect2).grow(12.0).intersects(fp):
			return false
	if BUS_LAYBY_RECT.grow(12.0).intersects(fp):
		return false
	for fl in get_road_corner_fillets():
		if (fl["bounds"] as Rect2).grow(8.0).intersects(fp):
			return false
	for br in BRIDGES:
		if (br["walk_rect"] as Rect2).grow(44.0).intersects(fp):
			return false
	if Rect2(3160.0, 2345.0, 240.0, 120.0).intersects(fp):
		return false

	# Keep pedestrian routing corridors clear (>= 24px clearance from walking centerline)
	for edge in GRAPH_EDGES:
		var pa: Vector2 = GRAPH_NODES[str(edge[0])]
		var pb: Vector2 = GRAPH_NODES[str(edge[1])]
		var is_vert := absf(pa.x - pb.x) < 2.0
		var edge_r := fp_half_w if is_vert else graph_y_r
		if _dist_point_to_segment(pos, pa, pb) < 24.0 + edge_r:
			return false

	# Keep building doors, InteractAreas, and collision boxes clear
	for b in bldgs:
		var door: Vector2 = b["door_pos"]
		if pos.distance_to(door) < 52.0 + fp_half_w * 0.5:
			return false
		var bcol: Rect2 = b["col_rect"]
		if bcol.grow(2.0).intersects(fp):
			return false
		if not str(b.get("interact_id", "")).is_empty():
			var ia_pos: Vector2 = (b["pos"] as Vector2) + Vector2(0.0, 20.0)
			if pos.distance_to(ia_pos) < 68.0 + fp_half_w * 0.5:
				return false

	for p in placed:
		var other_w := float(p["target_w"])
		var min_d := maxf(40.0, (float(cand["target_w"]) + other_w) * 0.34)
		if ptype == "stone_bollard" and str(p["type"]) == "stone_bollard":
			min_d = 38.0
		if pos.distance_to(p["pos"] as Vector2) < min_d:
			return false

	return true


static func get_scattered_props() -> Array[Dictionary]:
	if not _cached_props.is_empty():
		return _cached_props

	var bldgs := get_buildings()
	var candidates: Array[Dictionary] = []

	# 1. North Canal Riverside Promenade (y=2676..2698)
	for wx in [280.0, 880.0, 1460.0, 2240.0, 2940.0, 3260.0, 3920.0, 4640.0, 5680.0, 6280.0, 6780.0]:
		candidates.append(_prop_spec("willow_tree", Vector2(wx, 2692.0)))
	for bx in [660.0, 1240.0, 2500.0, 3120.0, 4180.0, 4920.0, 5940.0, 6500.0]:
		candidates.append(_prop_spec("wooden_bench", Vector2(bx, 2684.0)))
	for lx in [1060.0, 2680.0, 4420.0, 5140.0, 6120.0]:
		candidates.append(_prop_spec("street_lamp", Vector2(lx, 2686.0)))

	# Asymmetric bridge-head stone bollards outside bridge walk_rects & balustrade rails
	for br in BRIDGES:
		var bx := float(br["x"])
		candidates.append(_prop_spec("stone_bollard", Vector2(bx - 126.0, 2690.0)))
		candidates.append(_prop_spec("stone_bollard", Vector2(bx + 126.0, 2690.0)))
		candidates.append(_prop_spec("stone_bollard", Vector2(bx - 126.0, 3106.0)))
		candidates.append(_prop_spec("stone_bollard", Vector2(bx + 126.0, 3106.0)))

	# 2. South Canal Esplanade (y=3118..3136)
	for wx in [320.0, 960.0, 1480.0, 2260.0, 2980.0, 3960.0, 4720.0, 5740.0, 6340.0, 6780.0]:
		candidates.append(_prop_spec("willow_tree", Vector2(wx, 3126.0)))
	for bx in [760.0, 1260.0, 2520.0, 3220.0, 4240.0, 5020.0, 6020.0]:
		candidates.append(_prop_spec("wooden_bench", Vector2(bx, 3124.0)))
	for lx in [1120.0, 2760.0, 4480.0, 5880.0]:
		candidates.append(_prop_spec("street_lamp", Vector2(lx, 3118.0)))

	# South bank outer wings & Row 5/Row 6 garden pockets
	for op in [
		Vector2(340.0, 3560.0), Vector2(360.0, 3880.0),
		Vector2(6560.0, 3440.0), Vector2(6580.0, 3820.0),
		Vector2(2180.0, 3660.0), Vector2(4640.0, 3710.0),
	]:
		candidates.append(_prop_spec("osmanthus_tree", op))
	for bp_pos in [Vector2(1260.0, 3630.0), Vector2(4360.0, 3655.0), Vector2(5820.0, 3655.0)]:
		candidates.append(_prop_spec("wooden_bench", bp_pos))
	for fp_pos in [Vector2(2620.0, 3630.0), Vector2(3960.0, 3655.0)]:
		candidates.append(_prop_spec("flower_planter", fp_pos))

	# 3. Horizontal street-side cast-iron lamps along staggered road curb shoulders
	for row_pair in [
		[900.0, [920.0, 1740.0, 2680.0, 3380.0]],
		[870.0, [4120.0, 4880.0, 5940.0]],
		[1460.0, [860.0, 1820.0]],
		[1500.0, [2520.0, 3320.0, 4040.0]],
		[1440.0, [4860.0, 5860.0]],
		[2016.0, [960.0, 2020.0, 2520.0]],
		[1995.0, [3160.0, 3960.0]],
		[2030.0, [4880.0, 5880.0]],
		[2445.0, [860.0, 1340.0, 2120.0, 2560.0, 3040.0, 3980.0, 4680.0, 5120.0, 5880.0]],
	]:
		var sy := float(row_pair[0])
		for lx in (row_pair[1] as Array):
			candidates.append(_prop_spec("street_lamp", Vector2(float(lx), sy)))

	# 3b. Cozy benches, planters & trees along open courtyard strips between Rows 1-4 (y < 2600)
	for ob_pos in [
		Vector2(860.0, 900.0), Vector2(1820.0, 900.0), Vector2(2880.0, 900.0),
		Vector2(4760.0, 868.0), Vector2(5980.0, 868.0),
		Vector2(1680.0, 1460.0), Vector2(3160.0, 1500.0), Vector2(5120.0, 1440.0),
		Vector2(1380.0, 2016.0), Vector2(4080.0, 1995.0), Vector2(5920.0, 2030.0),
	]:
		candidates.append(_prop_spec("wooden_bench", ob_pos))
	for op_mid in [
		Vector2(660.0, 922.0), Vector2(1600.0, 922.0), Vector2(2520.0, 922.0),
		Vector2(4620.0, 890.0), Vector2(6160.0, 890.0),
		Vector2(960.0, 1482.0), Vector2(3420.0, 1522.0), Vector2(5620.0, 1462.0),
	]:
		candidates.append(_prop_spec("flower_planter", op_mid))

	# 4. Alley mouth bollards along narrow T-junctions
	for bp in [
		Vector2(2762.0, 1842.0), Vector2(2938.0, 1842.0),
		Vector2(2762.0, 2445.0), Vector2(2938.0, 2445.0),
		Vector2(4432.0, 865.0), Vector2(4608.0, 865.0),
		Vector2(4432.0, 1270.0), Vector2(4608.0, 1270.0),
	]:
		candidates.append(_prop_spec("stone_bollard", bp))

	# 5. Institutional planters, store crates, bicycles & courtyard trees
	var by_id := {}
	for b in bldgs:
		by_id[str(b["id"])] = b

	for bid in ["b_town_gov", "b_school", "b_clinic", "b_r2_clinic_c", "b_r3_c_house", "b_r4_house_w", "b_r4_b1_house", "b_r5_w2", "b_r5_e1"]:
		if by_id.has(bid):
			var b: Dictionary = by_id[bid]
			var bp: Vector2 = b["pos"]
			var hw := float(b["target_w"]) * 0.5
			candidates.append(_prop_spec("flower_planter", Vector2(bp.x - hw + 28.0, bp.y + 14.0)))
			candidates.append(_prop_spec("flower_planter", Vector2(bp.x + hw - 28.0, bp.y + 14.0)))

	for crate_spec in [
		["b_grocery", -1.0],
		["b_r4_grocery_w", 1.0],
		["b_r4_e_grocery", -1.0],
		["b_r3_grocery_w", -1.0],
		["b_bus_station", 1.0],
		["b_r5_e_groc", 1.0],
	]:
		var bid := str(crate_spec[0])
		var side := float(crate_spec[1])
		if by_id.has(bid):
			var b: Dictionary = by_id[bid]
			var bp: Vector2 = b["pos"]
			var hw := float(b["target_w"]) * 0.5
			candidates.append(_prop_spec("cargo_crates", Vector2(bp.x + side * (hw - 26.0), bp.y + 14.0)))
	# Warehouse, wharf & alley side supply crates clear of InteractArea radii
	for wc in [
		Vector2(2040.0, 2684.0), Vector2(4920.0, 2684.0),
		Vector2(6360.0, 2320.0), Vector2(1020.0, 1080.0),
		Vector2(5780.0, 444.0), Vector2(5600.0, 3415.0),
	]:
		candidates.append(_prop_spec("cargo_crates", wc))

	for bid in ["b_factory_gate", "b_post", "b_r2_post_e", "b_r3_c_apt1", "b_r4_e_house2", "b_r5_w_apt"]:
		if by_id.has(bid):
			var b: Dictionary = by_id[bid]
			var bp: Vector2 = b["pos"]
			var hw := float(b["target_w"]) * 0.5
			candidates.append(_prop_spec("vintage_bicycle", Vector2(bp.x - hw + 30.0, bp.y + 14.0)))
	# Curbside bicycle parking bays along broad courtyards and riverside walks
	for vb in [
		Vector2(1180.0, 1080.0), Vector2(3180.0, 1135.0), Vector2(4060.0, 444.0),
		Vector2(3040.0, 2356.0), Vector2(4760.0, 2684.0), Vector2(2140.0, 3395.0),
	]:
		candidates.append(_prop_spec("vintage_bicycle", vb))

	# Osmanthus trees in wider X courtyard pockets between adjacent buildings
	var blocks := {}
	for b in bldgs:
		var bs: Vector2 = b["block_span"]
		var k := "%d_%d_%d" % [int(round(float(b["base_y"]))), int(round(bs.x)), int(round(bs.y))]
		if not blocks.has(k):
			blocks[k] = []
		(blocks[k] as Array).append(b)
	for k in blocks.keys():
		var arr: Array = blocks[k]
		arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).x < (b["pos"] as Vector2).x)
		for i in range(arr.size() - 1):
			var ba: Dictionary = arr[i]
			var bb: Dictionary = arr[i + 1]
			var right_a := (ba["pos"] as Vector2).x + float(ba["target_w"]) * 0.5
			var left_b := (bb["pos"] as Vector2).x - float(bb["target_w"]) * 0.5
			var gap := left_b - right_a
			if gap >= 34.0:
				var gx := (right_a + left_b) * 0.5
				var gy := float(ba["base_y"]) - 6.0
				candidates.append(_prop_spec("osmanthus_tree", Vector2(gx, gy)))

	# 6. Extended 1990s Jiangnan civic, market & residential courtyard props (appended after idx 112 to keep override indices stable)
	for mp in [
		Vector2(1155.0, 1500.0), Vector2(2590.0, 922.0), Vector2(6360.0, 1480.0),
		Vector2(2420.0, 2684.0), Vector2(1920.0, 3650.0), Vector2(4960.0, 3670.0),
	]:
		candidates.append(_prop_spec("mailbox", mp))

	for tp in [
		Vector2(1060.0, 922.0), Vector2(2980.0, 922.0), Vector2(4980.0, 892.0),
		Vector2(1560.0, 1492.0), Vector2(3180.0, 1528.0), Vector2(1580.0, 2042.0),
		Vector2(3820.0, 2022.0), Vector2(2800.0, 2686.0), Vector2(2020.0, 3124.0),
		Vector2(2960.0, 3650.0),
	]:
		candidates.append(_prop_spec("trash_bin", tp))

	for up in [
		Vector2(720.0, 922.0), Vector2(1980.0, 922.0), Vector2(4360.0, 892.0),
		Vector2(6240.0, 892.0), Vector2(2720.0, 1528.0), Vector2(5180.0, 1480.0),
		Vector2(1160.0, 2042.0), Vector2(3360.0, 2022.0), Vector2(5640.0, 2056.0),
		Vector2(1520.0, 3650.0), Vector2(5180.0, 3670.0),
	]:
		candidates.append(_prop_spec("utility_pole", up))

	for pp in [Vector2(5580.0, 896.0), Vector2(3820.0, 2686.0), Vector2(2860.0, 3650.0)]:
		candidates.append(_prop_spec("pedicab", pp))

	for np in [
		Vector2(4040.0, 892.0), Vector2(880.0, 922.0), Vector2(3620.0, 1528.0),
		Vector2(4920.0, 1480.0), Vector2(3780.0, 3670.0),
	]:
		candidates.append(_prop_spec("notice_board", np))

	for pbp in [
		Vector2(1860.0, 1492.0), Vector2(3040.0, 1528.0), Vector2(2420.0, 2042.0),
		Vector2(4300.0, 2686.0), Vector2(1660.0, 3650.0),
	]:
		candidates.append(_prop_spec("phone_booth", pbp))

	for nsp in [
		Vector2(5760.0, 898.0), Vector2(3160.0, 926.0), Vector2(4080.0, 2686.0),
		Vector2(4820.0, 2058.0), Vector2(2360.0, 3654.0),
	]:
		candidates.append(_prop_spec("newsstand", nsp))

	for fhp in [
		Vector2(580.0, 920.0), Vector2(3520.0, 920.0), Vector2(4680.0, 890.0),
		Vector2(660.0, 1490.0), Vector2(3920.0, 1526.0), Vector2(1940.0, 2040.0),
		Vector2(2340.0, 2686.0), Vector2(3280.0, 3648.0),
	]:
		candidates.append(_prop_spec("fire_hydrant", fhp))

	for slp in [
		Vector2(1560.0, 2688.0), Vector2(1960.0, 2688.0), Vector2(3350.0, 2688.0),
		Vector2(3710.0, 2688.0), Vector2(5200.0, 2688.0), Vector2(5560.0, 2688.0),
		Vector2(1580.0, 3122.0), Vector2(1960.0, 3122.0), Vector2(3340.0, 3122.0),
		Vector2(3720.0, 3122.0), Vector2(5180.0, 3122.0), Vector2(5560.0, 3122.0),
	]:
		candidates.append(_prop_spec("stone_lantern", slp))

	for wpp in [
		Vector2(1540.0, 1080.0), Vector2(3040.0, 1135.0), Vector2(5820.0, 1060.0),
		Vector2(1020.0, 1650.0), Vector2(860.0, 3260.0), Vector2(2460.0, 3260.0),
		Vector2(4760.0, 3280.0),
	]:
		candidates.append(_prop_spec("water_pump", wpp))

	for cjp in [
		Vector2(2880.0, 1135.0), Vector2(1960.0, 1620.0), Vector2(4780.0, 1640.0),
		Vector2(960.0, 2180.0), Vector2(5720.0, 2180.0), Vector2(1420.0, 3260.0),
		Vector2(4160.0, 3280.0), Vector2(2040.0, 3760.0),
	]:
		candidates.append(_prop_spec("ceramic_jar", cjp))

	for bdr in [
		Vector2(1740.0, 1080.0), Vector2(3280.0, 1135.0), Vector2(6040.0, 1060.0),
		Vector2(2540.0, 1650.0), Vector2(1180.0, 3260.0), Vector2(2780.0, 3260.0),
		Vector2(5060.0, 3280.0), Vector2(1420.0, 3750.0), Vector2(4420.0, 3750.0),
	]:
		candidates.append(_prop_spec("bamboo_drying_rack", bdr))

	var accepted: Array[Dictionary] = []
	for cand in candidates:
		if _is_prop_candidate_safe(cand, accepted, bldgs):
			accepted.append(cand)

	_cached_props = accepted
	return _cached_props


static func is_point_on_asphalt_road(pos: Vector2) -> bool:
	for rd in ASPHALT_ROADS:
		if (rd["rect"] as Rect2).has_point(pos):
			return true
	if BUS_LAYBY_RECT.has_point(pos):
		return true
	return false


static func is_point_on_grey_paver(pos: Vector2) -> bool:
	if not CAMERA_LIMIT_RECT.grow(-12.0).has_point(pos):
		return false
	if pos.y >= CANAL_WALL_Y - 12.0 and pos.y <= CANAL_GRASS_TOP + 12.0:
		return false
	if is_point_on_asphalt_road(pos):
		return false
	for br in BRIDGES:
		if (br["walk_rect"] as Rect2).has_point(pos):
			return false
	for b in get_buildings():
		if (b["col_rect"] as Rect2).has_point(pos):
			return false
	return true


static func is_point_on_sidewalk(pos: Vector2) -> bool:
	return is_point_on_grey_paver(pos)


static func validate_stall_placement(center: Vector2, player_pos: Vector2) -> Dictionary:
	# Blanket footprint on the ground: 152x76 centered at `center`
	var fp := Rect2(center - Vector2(76.0, 38.0), Vector2(152.0, 76.0))
	if center.distance_to(player_pos) > 360.0:
		return {"ok": false, "reason": "距离太远，请走近些再摆摊"}

	if fp.position.x < CAMERA_LIMIT_RECT.position.x + 12.0 or fp.end.x > CAMERA_LIMIT_RECT.end.x - 12.0 or fp.position.y < CAMERA_LIMIT_RECT.position.y + 12.0 or fp.end.y > CAMERA_LIMIT_RECT.end.y - 12.0:
		return {"ok": false, "reason": "靠近镇界边缘，请向灰色石板空地移动"}

	if fp.end.y >= CANAL_WALL_Y - 12.0 and fp.position.y <= CANAL_GRASS_TOP + 12.0:
		return {"ok": false, "reason": "河岸与桥面不可摆摊"}

	for br in BRIDGES:
		if (br["walk_rect"] as Rect2).grow(12.0).intersects(fp):
			return {"ok": false, "reason": "桥面通道不可摆摊"}

	for rd in ASPHALT_ROADS:
		if (rd["rect"] as Rect2).intersects(fp):
			return {"ok": false, "reason": "马路上不能摆摊，请摆在灰色石板空地上"}

	if BUS_LAYBY_RECT.intersects(fp):
		return {"ok": false, "reason": "马路上不能摆摊，请摆在灰色石板空地上"}

	for b in get_buildings():
		var col_rect: Rect2 = b["col_rect"]
		if col_rect.intersects(fp):
			return {"ok": false, "reason": "紧贴建筑门墙，请向灰色石板空地移动"}

	for p in get_scattered_props():
		if not bool(p.get("solid", true)):
			continue
		if get_prop_col_rect(p).intersects(fp):
			return {"ok": false, "reason": "此处有街景设施，请移至灰色石板空地"}

	var corners := [
		fp.position + Vector2(6.0, 6.0),
		Vector2(fp.end.x - 6.0, fp.position.y + 6.0),
		Vector2(fp.position.x + 6.0, fp.end.y - 6.0),
		fp.end - Vector2(6.0, 6.0),
	]
	for corner in corners:
		if not is_point_on_grey_paver(corner):
			return {"ok": false, "reason": "请摆在灰色石板空地上"}

	return {"ok": true, "reason": "左键确认摆摊"}


static func is_walkable_surface(pos: Vector2) -> bool:
	if not CAMERA_LIMIT_RECT.grow(-12.0).has_point(pos):
		return false
	if pos.y > CANAL_WALL_Y + 4.0 and pos.y < CANAL_GRASS_TOP - 4.0:
		for br in BRIDGES:
			if (br["walk_rect"] as Rect2).has_point(pos):
				return true
		return false
	return is_point_on_asphalt_road(pos) or is_point_on_grey_paver(pos)


static func _build_adj() -> Dictionary:
	if not _cached_adj.is_empty():
		return _cached_adj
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
	_cached_adj = adj
	return _cached_adj


static func find_node_path(start_candidates: Array, goal_candidates: Array) -> Array[String]:
	var adj := _build_adj()
	var dist := {}
	var prev := {}
	var queue: Array[String] = []
	for k in adj.keys():
		dist[k] = INF
	for sc in start_candidates:
		var s := str(sc)
		if adj.has(s):
			dist[s] = 0.0
			queue.append(s)

	var goal_set := {}
	for gc in goal_candidates:
		var g := str(gc)
		if adj.has(g):
			goal_set[g] = true

	var reached := ""
	while not queue.is_empty():
		var best_idx := 0
		var best_d := float(dist[queue[0]])
		for i in range(1, queue.size()):
			var cd := float(dist[queue[i]])
			if cd < best_d:
				best_d = cd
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


static func pick_scheduled_trip(near_pos: Vector2, rng: RandomNumberGenerator, mode: String, prefer_near_radius: float = 1850.0) -> Dictionary:
	## Time- and location-aware pedestrian trip scheduler (morning school/factory rush, noon lunch, afternoon school-out/shift-end, evening return home).
	if mode == "normal" or mode.is_empty():
		return pick_random_trip(near_pos, rng, prefer_near_radius)

	var all_bldgs := get_buildings()
	var homes: Array[Dictionary] = []
	var shops: Array[Dictionary] = []
	var school_b := get_building("b_school")
	var factory_b := get_building("b_factory_gate")
	var gov_b := get_building("b_town_gov")
	for b in all_bldgs:
		var cat := str(b.get("category", ""))
		if cat == "home":
			homes.append(b)
		elif cat == "shop":
			shops.append(b)

	var orig: Dictionary = {}
	var dest: Dictionary = {}
	var pref_arch := ""
	var r := rng.randf()

	match mode:
		"morning_rush":
			# 06:00-08:30: Students toward Primary School, Workers toward Weaving Factory, Elders toward shops
			if not homes.is_empty() and not school_b.is_empty() and r < 0.30:
				orig = homes[rng.randi_range(0, homes.size() - 1)]
				dest = school_b
				pref_arch = "student"
			elif not homes.is_empty() and not factory_b.is_empty() and r < 0.60:
				orig = homes[rng.randi_range(0, homes.size() - 1)]
				dest = factory_b
				pref_arch = "worker"
			elif not homes.is_empty() and not shops.is_empty() and r < 0.85:
				orig = homes[rng.randi_range(0, homes.size() - 1)]
				dest = shops[rng.randi_range(0, shops.size() - 1)]
				pref_arch = "grandma"
		"lunch_peak":
			# 11:30-13:30: School / Factory / Gov commuters heading out for noodles & market
			var hubs: Array[Dictionary] = []
			for hb in [school_b, factory_b, gov_b]:
				if not hb.is_empty():
					hubs.append(hb)
			if not hubs.is_empty() and not shops.is_empty() and r < 0.55:
				orig = hubs[rng.randi_range(0, hubs.size() - 1)]
				dest = shops[rng.randi_range(0, shops.size() - 1)]
				if str(orig.get("id", "")) == "b_school":
					pref_arch = "student"
				elif str(orig.get("id", "")) == "b_factory_gate":
					pref_arch = "worker"
		"afternoon_rush":
			# 16:00-18:30: School out & factory shift end streaming home & through market streets
			if not homes.is_empty() and not school_b.is_empty() and r < 0.36:
				orig = school_b
				dest = homes[rng.randi_range(0, homes.size() - 1)]
				pref_arch = "student"
			elif not homes.is_empty() and not factory_b.is_empty() and r < 0.70:
				orig = factory_b
				dest = homes[rng.randi_range(0, homes.size() - 1)]
				pref_arch = "worker"
			elif not shops.is_empty() and not homes.is_empty() and r < 0.86:
				orig = shops[rng.randi_range(0, shops.size() - 1)]
				dest = homes[rng.randi_range(0, homes.size() - 1)]
		"evening_home":
			# 18:30-22:00: Thinning late pedestrians returning home
			if not shops.is_empty() and not homes.is_empty() and r < 0.72:
				orig = shops[rng.randi_range(0, shops.size() - 1)]
				dest = homes[rng.randi_range(0, homes.size() - 1)]

	if orig.is_empty() or dest.is_empty() or str(orig.get("id", "")) == str(dest.get("id", "")):
		return pick_random_trip(near_pos, rng, prefer_near_radius)

	var jitter := rng.randf_range(-20.0, 20.0)
	var waypoints := find_route(str(orig["id"]), str(dest["id"]), jitter)
	if waypoints.size() < 2:
		return pick_random_trip(near_pos, rng, prefer_near_radius)

	return {
		"origin_id": str(orig["id"]),
		"dest_id": str(dest["id"]),
		"waypoints": waypoints,
		"origin_category": str(orig.get("category", "")),
		"dest_category": str(dest.get("category", "")),
		"preferred_archetype": pref_arch,
	}



static func get_business_zone_at(pos: Vector2) -> Dictionary:
	## Identifies dynamic commercial hotspot around blanket placement without restricting free grey-paver stalling.
	var school := get_building("b_school")
	if not school.is_empty():
		var sp: Vector2 = school["pos"]
		if pos.distance_to(sp + Vector2(0.0, 52.0)) <= 460.0 or (pos.x >= 3750.0 and pos.x <= 4650.0 and pos.y <= 920.0):
			return {"id": "school", "name": "小学门口商圈", "traffic_mult": 1.30, "bonus_hint": "学生偏爱苹果/香蕉/葡萄/板栗"}
	var factory := get_building("b_factory_gate")
	if not factory.is_empty():
		var fp: Vector2 = factory["pos"]
		if pos.distance_to(fp + Vector2(0.0, 52.0)) <= 480.0 or (pos.x <= 1520.0 and pos.y <= 920.0):
			return {"id": "factory", "name": "织布厂门前", "traffic_mult": 1.22, "bonus_hint": "下班工人偏爱白菜/土豆/黄瓜"}
	if absf(pos.y - 2460.0) <= 280.0 and pos.x >= 1600.0 and pos.x <= 5500.0:
		return {"id": "bridge", "name": "双桥头集市", "traffic_mult": 1.25, "bonus_hint": "老街桥头往来客流稳定"}
	return {"id": "street", "name": "街巷散摊", "traffic_mult": 1.0, "bonus_hint": "清静小巷少城管，客流略缓"}
