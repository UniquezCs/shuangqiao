class_name HouseLayoutData
extends RefCounted
## Layout & furniture metadata for 1600x960 3-zone semi-partitioned 老陈家老屋 interior.

const MAP_SIZE := Vector2(1600.0, 960.0)
const CAMERA_ZOOM := Vector2(1.50, 1.50)
const WALK_BOUNDS := Rect2(110.0, 250.0, 1380.0, 620.0)

const HEARTH_FLOOR_RECT := Rect2(1110.0, 210.0, 410.0, 340.0)
const RUG_RECT := Rect2(145.0, 390.0, 330.0, 230.0)

const SPAWNS := {
	"bed": Vector2(365.0, 445.0),
	"from_yard": Vector2(800.0, 825.0),
	"default": Vector2(800.0, 825.0),
}

const EXIT_AREA_POS := Vector2(800.0, 882.0)
const DOOR_TRIGGER_POS := Vector2(800.0, 932.0)
const DOOR_TRIGGER_SIZE := Vector2(172.0, 34.0)

const FATHER_WAYPOINTS: Array[Vector2] = [
	Vector2(690.0, 560.0),
	Vector2(540.0, 625.0),
	Vector2(860.0, 625.0),
	Vector2(1010.0, 470.0),
	Vector2(760.0, 430.0),
]

const DAUGHTER_WAYPOINTS: Array[Vector2] = [
	Vector2(1315.0, 745.0),
	Vector2(1185.0, 675.0),
	Vector2(950.0, 645.0),
	Vector2(1370.0, 640.0),
]

const TEX_PATHS := {
	"bed": "res://assets/sprites_2d/house/furn_wooden_bed.png",
	"hearth": "res://assets/sprites_2d/house/furn_brick_hearth.png",
	"desk": "res://assets/sprites_2d/house/furn_study_desk.png",
	"sideboard": "res://assets/sprites_2d/house/furn_ledger_sideboard.png",
	"baxian": "res://assets/sprites_2d/house/furn_baxian_table.png",
	"wardrobe": "res://assets/sprites_2d/house/furn_wardrobe.png",
	"screen": "res://assets/sprites_2d/house/furn_wood_screen.png",
	"washstand": "res://assets/sprites_2d/house/furn_washstand.png",
	"bench": "res://assets/sprites_2d/town/prop_wooden_bench.png",
	"crates": "res://assets/sprites_2d/town/prop_cargo_crates.png",
}

const FURNITURE := [
	# Left Bedroom Zone
	{
		"id": "wooden_bed",
		"tex": "bed",
		"pos": Vector2(285.0, 365.0),
		"target_w": 250.0,
		"col_size": Vector2(226.0, 118.0),
		"col_offset": Vector2(0.0, -56.0),
	},
	{
		"id": "wardrobe",
		"tex": "wardrobe",
		"pos": Vector2(510.0, 290.0),
		"target_w": 146.0,
		"col_size": Vector2(126.0, 56.0),
		"col_offset": Vector2(0.0, -28.0),
	},
	{
		"id": "ledger_sideboard",
		"tex": "sideboard",
		"pos": Vector2(180.0, 695.0),
		"target_w": 152.0,
		"col_size": Vector2(132.0, 58.0),
		"col_offset": Vector2(0.0, -28.0),
	},
	{
		"id": "washstand",
		"tex": "washstand",
		"pos": Vector2(175.0, 845.0),
		"target_w": 96.0,
		"col_size": Vector2(74.0, 44.0),
		"col_offset": Vector2(0.0, -20.0),
	},
	# Semi-partition screens (left bedroom divider + right study/kitchen divider)
	{
		"id": "screen_west",
		"tex": "screen",
		"pos": Vector2(505.0, 515.0),
		"target_w": 175.0,
		"col_size": Vector2(158.0, 30.0),
		"col_offset": Vector2(0.0, -14.0),
	},
	{
		"id": "screen_east",
		"tex": "screen",
		"pos": Vector2(1100.0, 535.0),
		"target_w": 175.0,
		"col_size": Vector2(158.0, 30.0),
		"col_offset": Vector2(0.0, -14.0),
	},
	# Central Living Hall
	{
		"id": "baxian_table",
		"tex": "baxian",
		"pos": Vector2(800.0, 465.0),
		"target_w": 158.0,
		"col_size": Vector2(128.0, 74.0),
		"col_offset": Vector2(0.0, -34.0),
	},
	{
		"id": "hall_bench_left",
		"tex": "bench",
		"pos": Vector2(665.0, 468.0),
		"target_w": 92.0,
		"col_size": Vector2(74.0, 26.0),
		"col_offset": Vector2(0.0, -12.0),
	},
	{
		"id": "hall_bench_right",
		"tex": "bench",
		"pos": Vector2(935.0, 468.0),
		"target_w": 92.0,
		"col_size": Vector2(74.0, 26.0),
		"col_offset": Vector2(0.0, -12.0),
	},
	# Right Upper: Brick Kitchen Hearth & Crates
	{
		"id": "brick_hearth",
		"tex": "hearth",
		"pos": Vector2(1310.0, 330.0),
		"target_w": 245.0,
		"col_size": Vector2(220.0, 82.0),
		"col_offset": Vector2(0.0, -40.0),
	},
	{
		"id": "kitchen_crates",
		"tex": "crates",
		"pos": Vector2(1465.0, 445.0),
		"target_w": 115.0,
		"col_size": Vector2(94.0, 46.0),
		"col_offset": Vector2(0.0, -22.0),
	},
	# Right Lower: Daughter's Study Corner
	{
		"id": "study_desk",
		"tex": "desk",
		"pos": Vector2(1365.0, 855.0),
		"target_w": 205.0,
		"col_size": Vector2(182.0, 76.0),
		"col_offset": Vector2(0.0, -36.0),
	},
]
