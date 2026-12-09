class_name MountainLayoutData
extends RefCounted
## Layout & prop definitions for 2880x1800 镇外后山秋林 autumn forest, brook, bridge, and 5 chestnut spots.

const MAP_SIZE := Vector2(2880.0, 1800.0)
const CAMERA_ZOOM := Vector2(1.0, 1.0)

const BROOK_X_MIN: float = 1350.0
const BROOK_X_MAX: float = 1495.0
const BRIDGE_POS := Vector2(1422.0, 1125.0)
const BRIDGE_WALK_RECT := Rect2(1305.0, 1068.0, 235.0, 112.0)
const FORD_WALK_RECT := Rect2(1320.0, 485.0, 205.0, 105.0)

const SPAWNS := {
	"from_yard": Vector2(250.0, 1480.0),
	"default": Vector2(250.0, 1480.0),
}

const PORTAL_TO_YARD_POS := Vector2(155.0, 1480.0)
const EDGE_TO_YARD_POS := Vector2(44.0, 1480.0)
const EDGE_TO_YARD_SIZE := Vector2(88.0, 190.0)

const FORAGE_SPOTS := [
	{"id": "spot_1", "pos": Vector2(545.0, 625.0)},
	{"id": "spot_2", "pos": Vector2(965.0, 965.0)},
	{"id": "spot_3", "pos": Vector2(1015.0, 420.0)},
	{"id": "spot_4", "pos": Vector2(1985.0, 535.0)},
	{"id": "spot_5", "pos": Vector2(2265.0, 1215.0)},
]

static func get_trail_polylines() -> Array[PackedVector2Array]:
	return [
		# Main trail: SW entrance -> center clearing -> timber bridge -> SE clearing
		PackedVector2Array([
			Vector2(0.0, 1480.0),
			Vector2(360.0, 1480.0),
			Vector2(690.0, 1340.0),
			Vector2(980.0, 1140.0),
			Vector2(1422.0, 1125.0),
			Vector2(1890.0, 1150.0),
			Vector2(2265.0, 1235.0),
			Vector2(2460.0, 1160.0),
		]),
		# West highland loop: center clearing -> spot_2 -> spot_1 -> spot_3 -> northern ford -> east grove spot_4 -> rejoin SE
		PackedVector2Array([
			Vector2(690.0, 1340.0),
			Vector2(560.0, 1020.0),
			Vector2(545.0, 650.0),
			Vector2(760.0, 470.0),
			Vector2(1015.0, 450.0),
			Vector2(1422.0, 535.0),
			Vector2(1985.0, 560.0),
			Vector2(2150.0, 860.0),
			Vector2(1890.0, 1150.0),
		]),
		# Short link between center junction and spot_2
		PackedVector2Array([
			Vector2(980.0, 1140.0),
			Vector2(965.0, 990.0),
			Vector2(760.0, 850.0),
			Vector2(560.0, 1020.0),
		]),
	]

const TEX_PATHS := {
	"maple": "res://assets/sprites_2d/mountain/mtn_maple_tree.png",
	"ginkgo": "res://assets/sprites_2d/mountain/mtn_ginkgo_tree.png",
	"bamboo": "res://assets/sprites_2d/mountain/mtn_bamboo_clump.png",
	"boulder": "res://assets/sprites_2d/mountain/mtn_moss_boulder.png",
	"bridge": "res://assets/sprites_2d/mountain/mtn_timber_bridge.png",
	"sign": "res://assets/sprites_2d/mountain/mtn_trail_sign.png",
	"osmanthus": "res://assets/sprites_2d/town/prop_osmanthus_tree.png",
	"chestnut_full": "res://assets/sprites_2d/mountain/mtn_chestnut_full.png",
	"chestnut_empty": "res://assets/sprites_2d/mountain/mtn_chestnut_empty.png",
	"stone_lantern": "res://assets/sprites_2d/town/prop_stone_lantern.png",
	"bench": "res://assets/sprites_2d/town/prop_wooden_bench.png",
}

const FOREST_PROPS := [
	# Trail signpost near SW entrance
	{"id": "sign_entry", "tex": "sign", "pos": Vector2(325.0, 1390.0), "target_w": 92.0, "col_size": Vector2(46.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "sign_bridge", "tex": "sign", "pos": Vector2(1245.0, 1055.0), "target_w": 92.0, "col_size": Vector2(44.0, 24.0), "col_offset": Vector2(0.0, -12.0)},

	# SW Bamboo & boulders framing entrance road
	{"id": "bamboo_sw1", "tex": "bamboo", "pos": Vector2(185.0, 1315.0), "target_w": 200.0, "col_size": Vector2(88.0, 42.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "bamboo_sw2", "tex": "bamboo", "pos": Vector2(340.0, 1660.0), "target_w": 200.0, "col_size": Vector2(88.0, 42.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "boulder_sw", "tex": "boulder", "pos": Vector2(540.0, 1555.0), "target_w": 130.0, "col_size": Vector2(114.0, 54.0), "col_offset": Vector2(0.0, -24.0)},

	# West highland grove (around spot_1, spot_2, spot_3)
	{"id": "maple_w1", "tex": "maple", "pos": Vector2(240.0, 560.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "ginkgo_w1", "tex": "ginkgo", "pos": Vector2(315.0, 885.0), "target_w": 220.0, "col_size": Vector2(54.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "boulder_w1", "tex": "boulder", "pos": Vector2(365.0, 650.0), "target_w": 130.0, "col_size": Vector2(114.0, 54.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "osmanthus_w1", "tex": "osmanthus", "pos": Vector2(730.0, 310.0), "target_w": 220.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "maple_w2", "tex": "maple", "pos": Vector2(780.0, 685.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "ginkgo_w2", "tex": "ginkgo", "pos": Vector2(1170.0, 350.0), "target_w": 220.0, "col_size": Vector2(54.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "bamboo_w1", "tex": "bamboo", "pos": Vector2(1185.0, 835.0), "target_w": 200.0, "col_size": Vector2(92.0, 42.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "boulder_w2", "tex": "boulder", "pos": Vector2(1205.0, 1465.0), "target_w": 130.0, "col_size": Vector2(114.0, 54.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "maple_w3", "tex": "maple", "pos": Vector2(885.0, 1585.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},

	# Brook banks framing bridge & stepping stones
	{"id": "boulder_bk1", "tex": "boulder", "pos": Vector2(1275.0, 610.0), "target_w": 130.0, "col_size": Vector2(108.0, 52.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "boulder_bk2", "tex": "boulder", "pos": Vector2(1560.0, 620.0), "target_w": 130.0, "col_size": Vector2(110.0, 52.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "bamboo_bk", "tex": "bamboo", "pos": Vector2(1615.0, 965.0), "target_w": 200.0, "col_size": Vector2(88.0, 40.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "ginkgo_bk", "tex": "ginkgo", "pos": Vector2(1620.0, 1440.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},

	# East sunlit autumn ridge (around spot_4 and spot_5)
	{"id": "maple_e1", "tex": "maple", "pos": Vector2(1795.0, 380.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "ginkgo_e1", "tex": "ginkgo", "pos": Vector2(2265.0, 415.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "boulder_e1", "tex": "boulder", "pos": Vector2(2525.0, 610.0), "target_w": 130.0, "col_size": Vector2(114.0, 54.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "osmanthus_e1", "tex": "osmanthus", "pos": Vector2(1890.0, 895.0), "target_w": 220.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "bamboo_e1", "tex": "bamboo", "pos": Vector2(2565.0, 945.0), "target_w": 200.0, "col_size": Vector2(96.0, 44.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "maple_e2", "tex": "maple", "pos": Vector2(2615.0, 1345.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "ginkgo_e2", "tex": "ginkgo", "pos": Vector2(2040.0, 1555.0), "target_w": 220.0, "col_size": Vector2(56.0, 34.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "boulder_e2", "tex": "boulder", "pos": Vector2(2360.0, 1565.0), "target_w": 130.0, "col_size": Vector2(114.0, 54.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "lantern_bridge_w", "tex": "stone_lantern", "pos": Vector2(1255.0, 1205.0), "target_w": 48.0, "col_size": Vector2(30.0, 22.0), "col_offset": Vector2(0.0, -10.0)},
	{"id": "lantern_bridge_e", "tex": "stone_lantern", "pos": Vector2(1585.0, 1065.0), "target_w": 48.0, "col_size": Vector2(30.0, 22.0), "col_offset": Vector2(0.0, -10.0)},
	{"id": "lantern_ford_w", "tex": "stone_lantern", "pos": Vector2(1275.0, 470.0), "target_w": 48.0, "col_size": Vector2(30.0, 22.0), "col_offset": Vector2(0.0, -10.0)},
	{"id": "lantern_ford_e", "tex": "stone_lantern", "pos": Vector2(1560.0, 470.0), "target_w": 48.0, "col_size": Vector2(30.0, 22.0), "col_offset": Vector2(0.0, -10.0)},
	{"id": "bench_clearing", "tex": "bench", "pos": Vector2(770.0, 1255.0), "target_w": 108.0, "col_size": Vector2(90.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "bench_east_ridge", "tex": "bench", "pos": Vector2(2040.0, 1245.0), "target_w": 108.0, "col_size": Vector2(90.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
]
