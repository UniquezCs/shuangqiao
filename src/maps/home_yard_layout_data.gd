class_name HomeYardLayoutData
extends RefCounted
## Layout & prop definitions for 2400x1500 strictly orthographic 2.5D 家门前菜地 courtyard.

const MAP_SIZE := Vector2(2400.0, 1500.0)
const CAMERA_ZOOM := Vector2(1.44, 1.44)

const GRID_COLS: int = 8
const GRID_ROWS: int = 3
const PLOT_STEP := Vector2(100.0, 96.0)
const WEST_BED_ORIGIN := Vector2(670.0, 775.0)
const EAST_BED_ORIGIN := Vector2(1430.0, 775.0)

const WEST_BED_RECT := Rect2(604.0, 706.0, 432.0, 328.0)
const EAST_BED_RECT := Rect2(1364.0, 706.0, 432.0, 328.0)

const COURTYARD_RECT := Rect2(330.0, 470.0, 1740.0, 840.0)
const PATIO_RECT := Rect2(860.0, 500.0, 680.0, 160.0)
const TOWN_WALKWAY_RECT := Rect2(1120.0, 660.0, 160.0, 840.0)
const MOUNTAIN_PATH_RECT := Rect2(1540.0, 555.0, 860.0, 145.0)

const SPAWNS := {
	"from_house": Vector2(1200.0, 575.0),
	"from_mountain": Vector2(2235.0, 628.0),
	"from_town": Vector2(1200.0, 1345.0),
	"default": Vector2(1200.0, 575.0),
}

const TEX_PATHS := {
	"cottage": "res://assets/sprites_2d/yard/yard_chen_cottage.png",
	"well": "res://assets/sprites_2d/yard/yard_stone_well.png",
	"water_vat": "res://assets/sprites_2d/yard/yard_water_vat.png",
	"tool_shed": "res://assets/sprites_2d/yard/yard_tool_shed.png",
	"firewood": "res://assets/sprites_2d/yard/yard_firewood_stack.png",
	"fence_h": "res://assets/sprites_2d/yard/yard_bamboo_fence_h.png",
	"fence_v": "res://assets/sprites_2d/yard/yard_bamboo_fence_v.png",
	"laundry": "res://assets/sprites_2d/yard/yard_laundry_rack.png",
	"mill": "res://assets/sprites_2d/yard/yard_stone_mill.png",
	"osmanthus": "res://assets/sprites_2d/town/prop_osmanthus_tree.png",
	"bench": "res://assets/sprites_2d/town/prop_wooden_bench.png",
	"bike": "res://assets/sprites_2d/town/prop_vintage_bicycle.png",
	"crates": "res://assets/sprites_2d/town/prop_cargo_crates.png",
	"water_pump": "res://assets/sprites_2d/town/prop_water_pump.png",
	"ceramic_jar": "res://assets/sprites_2d/town/prop_ceramic_jar.png",
	"drying_rack": "res://assets/sprites_2d/town/prop_bamboo_drying_rack.png",
	"mailbox": "res://assets/sprites_2d/town/prop_mailbox.png",
	"planter": "res://assets/sprites_2d/town/prop_flower_planter.png",
}

const STRUCTURES_AND_PROPS := [
	# Chen's front-facing cottage facade (north-center; doorway opening at x=1145..1255)
	{
		"id": "chen_cottage",
		"tex": "cottage",
		"pos": Vector2(1200.0, 518.0),
		"target_w": 640.0,
		"shadow": false,
	},
	# North farm work corner
	{
		"id": "firewood_stack",
		"tex": "firewood",
		"pos": Vector2(1615.0, 515.0),
		"target_w": 150.0,
		"col_size": Vector2(130.0, 44.0),
		"col_offset": Vector2(0.0, -20.0),
	},
	{
		"id": "tool_shed",
		"tex": "tool_shed",
		"pos": Vector2(1865.0, 505.0),
		"target_w": 235.0,
		"col_size": Vector2(204.0, 74.0),
		"col_offset": Vector2(0.0, -34.0),
	},
	{
		"id": "patio_bench",
		"tex": "bench",
		"pos": Vector2(945.0, 565.0),
		"target_w": 108.0,
		"col_size": Vector2(88.0, 28.0),
		"col_offset": Vector2(0.0, -14.0),
	},
	{
		"id": "patio_bike",
		"tex": "bike",
		"pos": Vector2(1455.0, 565.0),
		"target_w": 92.0,
		"col_size": Vector2(72.0, 26.0),
		"col_offset": Vector2(0.0, -12.0),
	},
	# West water & processing corner
	{
		"id": "water_vat",
		"tex": "water_vat",
		"pos": Vector2(685.0, 595.0),
		"target_w": 115.0,
		"col_size": Vector2(90.0, 44.0),
		"col_offset": Vector2(0.0, -20.0),
	},
	{
		"id": "stone_well",
		"tex": "well",
		"pos": Vector2(495.0, 650.0),
		"target_w": 152.0,
		"col_size": Vector2(120.0, 62.0),
		"col_offset": Vector2(0.0, -28.0),
	},
	{
		"id": "stone_mill",
		"tex": "mill",
		"pos": Vector2(475.0, 915.0),
		"target_w": 124.0,
		"col_size": Vector2(96.0, 54.0),
		"col_offset": Vector2(0.0, -24.0),
	},
	{
		"id": "laundry_rack",
		"tex": "laundry",
		"pos": Vector2(515.0, 1175.0),
		"target_w": 175.0,
		"col_size": Vector2(146.0, 34.0),
		"col_offset": Vector2(0.0, -16.0),
	},
	{
		"id": "south_crates",
		"tex": "crates",
		"pos": Vector2(1915.0, 1185.0),
		"target_w": 120.0,
		"col_size": Vector2(98.0, 46.0),
		"col_offset": Vector2(0.0, -22.0),
	},
	# Autumn Osmanthus trees framing yard & cottages
	{"id": "tree_nw", "tex": "osmanthus", "pos": Vector2(215.0, 430.0), "target_w": 225.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "tree_n1", "tex": "osmanthus", "pos": Vector2(735.0, 445.0), "target_w": 215.0, "col_size": Vector2(50.0, 30.0), "col_offset": Vector2(0.0, -15.0)},
	{"id": "tree_n2", "tex": "osmanthus", "pos": Vector2(1690.0, 415.0), "target_w": 205.0, "col_size": Vector2(48.0, 30.0), "col_offset": Vector2(0.0, -15.0)},
	{"id": "tree_ne", "tex": "osmanthus", "pos": Vector2(2195.0, 415.0), "target_w": 225.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "tree_sw", "tex": "osmanthus", "pos": Vector2(220.0, 1340.0), "target_w": 220.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "tree_se", "tex": "osmanthus", "pos": Vector2(2190.0, 1345.0), "target_w": 220.0, "col_size": Vector2(52.0, 32.0), "col_offset": Vector2(0.0, -16.0)},
	{"id": "tree_s_gate_w", "tex": "osmanthus", "pos": Vector2(960.0, 1415.0), "target_w": 195.0, "col_size": Vector2(46.0, 28.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "tree_s_gate_e", "tex": "osmanthus", "pos": Vector2(1445.0, 1415.0), "target_w": 195.0, "col_size": Vector2(46.0, 28.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "yard_water_pump", "tex": "water_pump", "pos": Vector2(485.0, 775.0), "target_w": 58.0, "col_size": Vector2(34.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "yard_ceramic_jar_n", "tex": "ceramic_jar", "pos": Vector2(785.0, 585.0), "target_w": 48.0, "col_size": Vector2(32.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "yard_ceramic_jar_s", "tex": "ceramic_jar", "pos": Vector2(1805.0, 1215.0), "target_w": 48.0, "col_size": Vector2(32.0, 26.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "yard_drying_rack_w", "tex": "drying_rack", "pos": Vector2(820.0, 1185.0), "target_w": 102.0, "col_size": Vector2(88.0, 28.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "yard_drying_rack_e", "tex": "drying_rack", "pos": Vector2(1585.0, 1185.0), "target_w": 102.0, "col_size": Vector2(88.0, 28.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "yard_mailbox_gate", "tex": "mailbox", "pos": Vector2(1078.0, 1348.0), "target_w": 44.0, "col_size": Vector2(30.0, 22.0), "col_offset": Vector2(0.0, -10.0)},
	{"id": "yard_planter_w", "tex": "planter", "pos": Vector2(1045.0, 628.0), "target_w": 78.0, "col_size": Vector2(62.0, 24.0), "col_offset": Vector2(0.0, -12.0)},
	{"id": "yard_planter_e", "tex": "planter", "pos": Vector2(1355.0, 628.0), "target_w": 78.0, "col_size": Vector2(62.0, 24.0), "col_offset": Vector2(0.0, -12.0)},
]

# Strictly horizontal & vertical perimeter bamboo fence segments enclosing x=330..2070, y=475..1310
const FENCE_SEGMENTS := [
	# North fence west of cottage (x=330..885)
	{"dir": "h", "pos": Vector2(422.0, 478.0), "target_w": 185.0},
	{"dir": "h", "pos": Vector2(607.0, 478.0), "target_w": 185.0},
	{"dir": "h", "pos": Vector2(792.0, 478.0), "target_w": 185.0},
	# North fence east of cottage (x=1515..2070)
	{"dir": "h", "pos": Vector2(1607.0, 478.0), "target_w": 185.0},
	{"dir": "h", "pos": Vector2(1792.0, 478.0), "target_w": 185.0},
	{"dir": "h", "pos": Vector2(1977.0, 478.0), "target_w": 185.0},
	# South fence west of walkway (x=330..1120)
	{"dir": "h", "pos": Vector2(429.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(627.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(825.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(1023.0, 1310.0), "target_w": 198.0},
	# South fence east of walkway (x=1280..2070)
	{"dir": "h", "pos": Vector2(1379.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(1577.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(1775.0, 1310.0), "target_w": 198.0},
	{"dir": "h", "pos": Vector2(1973.0, 1310.0), "target_w": 198.0},
	# West vertical fence (continuous y=475..1310; overlap slightly so zero seam gap)
	{"dir": "v", "pos": Vector2(330.0, 902.0), "target_w": 39.2},
	{"dir": "v", "pos": Vector2(330.0, 1310.0), "target_w": 39.2},
	# East vertical fence below mountain trail (y=710..1310; 27px wide = 303px tall)
	{"dir": "v", "pos": Vector2(2070.0, 1012.0), "target_w": 27.0},
	{"dir": "v", "pos": Vector2(2070.0, 1310.0), "target_w": 27.0},
]


static func get_cell_world_pos(cell: Vector2i) -> Vector2:
	if cell.x < 4:
		return WEST_BED_ORIGIN + Vector2(float(cell.x) * PLOT_STEP.x, float(cell.y) * PLOT_STEP.y)
	return EAST_BED_ORIGIN + Vector2(float(cell.x - 4) * PLOT_STEP.x, float(cell.y) * PLOT_STEP.y)
