class_name BrickYardLayoutData
extends RefCounted
## Layout, prop placements & navigation definitions for 1600x1040 双桥纺织厂扩建工地.

const MAP_SIZE := Vector2(1600.0, 1040.0)
const CAMERA_ZOOM := Vector2(1.0, 1.0)

const SPAWNS := {
	"from_town": Vector2(800.0, 880.0),
	"default": Vector2(800.0, 880.0),
}

const PORTAL_TO_TOWN_POS := Vector2(800.0, 955.0)
const EDGE_TO_TOWN_POS := Vector2(800.0, 1018.0)
const EDGE_TO_TOWN_SIZE := Vector2(220.0, 44.0)

const FOREMAN_POS := Vector2(800.0, 435.0)

const TEX_PATHS := {
	"scaffold_wall": "res://assets/sprites_2d/brick_yard/yard_scaffold_wall.png",
	"brick_stack": "res://assets/sprites_2d/brick_yard/yard_brick_stack.png",
	"mortar_pit": "res://assets/sprites_2d/brick_yard/yard_mortar_pit.png",
	"brick_pallet": "res://assets/sprites_2d/brick_yard/yard_brick_pallet.png",
	"tool_shed": "res://assets/sprites_2d/yard/yard_tool_shed.png",
	"cargo_crates": "res://assets/sprites_2d/town/prop_cargo_crates.png",
	"fence_h": "res://assets/sprites_2d/yard/yard_bamboo_fence_h.png",
	"fence_v": "res://assets/sprites_2d/yard/yard_bamboo_fence_v.png",
	"street_lamp": "res://assets/sprites_2d/town/prop_street_lamp.png",
}

const STRUCTURES_AND_PROPS := [
	{"id": "scaffold_main", "tex": "scaffold_wall", "pos": Vector2(800.0, 290.0), "target_w": 260.0, "col_size": Vector2(240.0, 52.0), "col_offset": Vector2(0.0, -24.0)},
	{"id": "brick_stack_w", "tex": "brick_stack", "pos": Vector2(380.0, 495.0), "target_w": 160.0, "col_size": Vector2(138.0, 42.0), "col_offset": Vector2(0.0, -18.0), "work_spot": true},
	{"id": "brick_stack_e", "tex": "brick_stack", "pos": Vector2(1210.0, 495.0), "target_w": 160.0, "col_size": Vector2(138.0, 42.0), "col_offset": Vector2(0.0, -18.0), "work_spot": true},
	{"id": "brick_pallet_sw", "tex": "brick_pallet", "pos": Vector2(465.0, 680.0), "target_w": 128.0, "col_size": Vector2(110.0, 34.0), "col_offset": Vector2(0.0, -14.0), "work_spot": true},
	{"id": "brick_pallet_se", "tex": "brick_pallet", "pos": Vector2(1145.0, 680.0), "target_w": 128.0, "col_size": Vector2(110.0, 34.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "mortar_pit_c", "tex": "mortar_pit", "pos": Vector2(610.0, 395.0), "target_w": 156.0, "col_size": Vector2(134.0, 40.0), "col_offset": Vector2(0.0, -18.0)},
	{"id": "shed_ne", "tex": "tool_shed", "pos": Vector2(1250.0, 305.0), "target_w": 320.0, "col_size": Vector2(276.0, 58.0), "col_offset": Vector2(0.0, -26.0)},
	{"id": "crates_nw", "tex": "cargo_crates", "pos": Vector2(300.0, 315.0), "target_w": 112.0, "col_size": Vector2(96.0, 32.0), "col_offset": Vector2(0.0, -14.0)},
	{"id": "lamp_w", "tex": "street_lamp", "pos": Vector2(615.0, 745.0), "target_w": 56.0, "col_size": Vector2(22.0, 18.0), "col_offset": Vector2(0.0, -8.0)},
	{"id": "lamp_e", "tex": "street_lamp", "pos": Vector2(985.0, 745.0), "target_w": 56.0, "col_size": Vector2(22.0, 18.0), "col_offset": Vector2(0.0, -8.0)},
]

const FENCE_SEGMENTS := [
	{"tex": "fence_h", "pos": Vector2(260.0, 845.0), "w": 186.0, "col_size": Vector2(176.0, 22.0)},
	{"tex": "fence_h", "pos": Vector2(455.0, 845.0), "w": 186.0, "col_size": Vector2(176.0, 22.0)},
	{"tex": "fence_h", "pos": Vector2(1145.0, 845.0), "w": 186.0, "col_size": Vector2(176.0, 22.0)},
	{"tex": "fence_h", "pos": Vector2(1340.0, 845.0), "w": 186.0, "col_size": Vector2(176.0, 22.0)},
	{"tex": "fence_v", "pos": Vector2(145.0, 330.0), "w": 64.0, "col_size": Vector2(42.0, 180.0)},
	{"tex": "fence_v", "pos": Vector2(145.0, 520.0), "w": 64.0, "col_size": Vector2(42.0, 180.0)},
	{"tex": "fence_v", "pos": Vector2(1455.0, 330.0), "w": 64.0, "col_size": Vector2(42.0, 180.0)},
	{"tex": "fence_v", "pos": Vector2(1455.0, 520.0), "w": 64.0, "col_size": Vector2(42.0, 180.0)},
]
