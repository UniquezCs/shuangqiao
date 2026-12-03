class_name WorldMapModal
extends PanelContainer
## Hand-drawn 1990s retro overview map of all 4 zones (House, HomeYard, Mountain, Shuangqiao Town) with live player pin & rumor hotspot.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")
const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")
const MountainLayoutData := preload("res://src/maps/mountain_layout_data.gd")


class MapCanvas:
	extends Control
	var current_map_id: String = "town_market"
	var player_world_pos: Vector2 = TownLayoutData.PLAYER_START_POS
	var day_num: int = 1
	var weather_str: String = "sunny"
	var hotspot_zone: String = "bridge"

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 20.0 or h <= 20.0:
			return

		# Cream ledger paper backdrop
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.955, 0.922, 0.848, 1.0), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.24, 0.15, 0.85), false, 2.0)

		# Rural 3-zone strip at top (House <-> HomeYard <-> Mountain) connected to Town West Gate
		var rural_h := 78.0
		var town_rect := Rect2(14.0, rural_h + 18.0, w - 28.0, h - rural_h - 30.0)
		draw_rect(town_rect, Color(0.885, 0.852, 0.785, 1.0), true)
		draw_rect(town_rect, Color(0.45, 0.34, 0.24, 0.75), false, 1.5)

		var boxes := [
			{"id": "house", "title": "老陈家老屋", "rect": Rect2(26.0, 10.0, 150.0, 62.0), "map_size": HouseLayoutData.MAP_SIZE},
			{"id": "home_yard", "title": "家门前菜地", "rect": Rect2(226.0, 10.0, 168.0, 62.0), "map_size": HomeYardLayoutData.MAP_SIZE},
			{"id": "mountain", "title": "镇外后山秋林", "rect": Rect2(444.0, 10.0, 186.0, 62.0), "map_size": MountainLayoutData.MAP_SIZE},
		]
		var font := ThemeDB.fallback_font
		# Rural footpath links
		draw_line(Vector2(176.0, 41.0), Vector2(226.0, 41.0), Color(0.55, 0.38, 0.22, 0.9), 3.0)
		draw_line(Vector2(394.0, 41.0), Vector2(444.0, 41.0), Color(0.55, 0.38, 0.22, 0.9), 3.0)

		var lim := TownLayoutData.CAMERA_LIMIT_RECT
		var sx := town_rect.size.x / maxf(1.0, lim.size.x)
		var sy := town_rect.size.y / maxf(1.0, lim.size.y)
		var gate_pt := Vector2(
			town_rect.position.x + (382.0 - lim.position.x) * sx,
			town_rect.position.y + (815.0 - lim.position.y) * sy
		)
		# Dashed road connecting HomeYard down to Town West Gate
		draw_dashed_line(Vector2(310.0, 72.0), Vector2(310.0, town_rect.position.y), Color(0.22, 0.50, 0.28, 0.9), 3.0, 6.0)
		draw_dashed_line(Vector2(310.0, town_rect.position.y), gate_pt, Color(0.22, 0.50, 0.28, 0.9), 3.0, 6.0)

		for b in boxes:
			var bid := str(b["id"])
			var r: Rect2 = b["rect"]
			var msz: Vector2 = b["map_size"]
			var active := (current_map_id == bid)
			var bg := Color(0.98, 0.91, 0.72, 1.0) if active else Color(0.92, 0.87, 0.77, 1.0)
			var br := RetroTownTheme.SEAL_RED if active else Color(0.38, 0.26, 0.17, 0.9)
			draw_rect(r, bg, true)
			# Mini-map interior hints neatly below title strip (y+28..y+56)
			if bid == "house":
				draw_rect(Rect2(r.position.x + 12.0, r.position.y + 28.0, r.size.x - 24.0, 24.0), Color(0.68, 0.52, 0.34, 0.32), true)
			elif bid == "home_yard":
				draw_rect(Rect2(r.position.x + 62.0, r.position.y + 26.0, 44.0, 9.0), Color(0.55, 0.38, 0.28, 0.45), true)
				draw_rect(Rect2(r.position.x + 42.0, r.position.y + 39.0, 28.0, 15.0), Color(0.48, 0.35, 0.22, 0.45), true)
				draw_rect(Rect2(r.position.x + 98.0, r.position.y + 39.0, 28.0, 15.0), Color(0.48, 0.35, 0.22, 0.45), true)
			elif bid == "mountain":
				draw_rect(Rect2(r.position.x + r.size.x * 0.50, r.position.y + 26.0, 10.0, 32.0), Color(0.32, 0.58, 0.62, 0.52), true)
			draw_rect(r, br, false, 2.5 if active else 1.5)
			if font:
				draw_string(font, Vector2(r.position.x + 10.0, r.position.y + 19.0), str(b["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, RetroTownTheme.INK_DARK)
			if active:
				var nx := clampf(player_world_pos.x / maxf(1.0, msz.x), 0.08, 0.92)
				var ny := clampf(player_world_pos.y / maxf(1.0, msz.y), 0.16, 0.88)
				_draw_player_pin(Vector2(r.position.x + nx * r.size.x, r.position.y + ny * r.size.y))

		# Draw Town Canal
		var canal_y0 := town_rect.position.y + (TownLayoutData.CANAL_WATER_TOP - lim.position.y) * sy
		var canal_h := (TownLayoutData.CANAL_WATER_BOTTOM - TownLayoutData.CANAL_WATER_TOP) * sy
		draw_rect(Rect2(town_rect.position.x, canal_y0, town_rect.size.x, canal_h), Color(0.32, 0.58, 0.62, 0.82), true)

		# Draw Asphalt Roads
		for rd in TownLayoutData.ASPHALT_ROADS:
			var rr: Rect2 = rd["rect"]
			var dr := Rect2(
				town_rect.position.x + (rr.position.x - lim.position.x) * sx,
				town_rect.position.y + (rr.position.y - lim.position.y) * sy,
				rr.size.x * sx,
				maxf(4.0, rr.size.y * sy)
			)
			draw_rect(dr, Color(0.45, 0.43, 0.40, 0.85), true)

		# Draw Bridges over Canal
		for br in TownLayoutData.BRIDGES:
			var wr: Rect2 = br["walk_rect"]
			var bdr := Rect2(
				town_rect.position.x + (wr.position.x - lim.position.x) * sx - 2.0,
				town_rect.position.y + (wr.position.y - lim.position.y) * sy,
				maxf(10.0, wr.size.x * sx + 4.0),
				wr.size.y * sy
			)
			draw_rect(bdr, Color(0.76, 0.72, 0.64, 1.0), true)
			draw_rect(bdr, Color(0.32, 0.24, 0.18, 0.8), false, 1.2)

		# Draw Buildings footprint
		for bld in TownLayoutData.get_buildings():
			var bpos: Vector2 = bld["pos"]
			var bw := float(bld.get("target_w", 240.0))
			var bh := bw * float(TownLayoutData.TEX_ASPECT.get(str(bld.get("tex_key", "courtyard_house")), 0.85)) * 0.65
			var brect := Rect2(
				town_rect.position.x + (bpos.x - bw * 0.5 - lim.position.x) * sx,
				town_rect.position.y + (bpos.y - bh - lim.position.y) * sy,
				maxf(5.0, bw * sx),
				maxf(5.0, bh * sy)
			)
			var cat := str(bld.get("category", "home"))
			var col := Color(0.72, 0.65, 0.56, 0.9)
			if cat == "shop":
				col = Color(0.74, 0.34, 0.24, 0.92)
			elif cat in ["school", "factory", "gov", "station", "clinic"]:
				col = Color(0.28, 0.48, 0.38, 0.92)
			draw_rect(brect, col, true)

		# Today's rumor hotspot circle
		var hot_pos := Vector2(3530.0, 2402.0)
		var hot_label := "今日主集热区"
		if hotspot_zone == "school":
			hot_pos = Vector2(4135.0, 670.0)
			hot_label = "风声热区·小学"
		elif hotspot_zone == "factory":
			hot_pos = Vector2(890.0, 703.0)
			hot_label = "风声热区·纺织厂"
		elif hotspot_zone == "coop":
			hot_pos = Vector2(3280.0, 2402.0)
			hot_label = "风声热区·老街供销"
		var hpt := Vector2(
			town_rect.position.x + (hot_pos.x - lim.position.x) * sx,
			town_rect.position.y + (hot_pos.y - lim.position.y) * sy
		)
		draw_circle(hpt, 28.0, Color(0.95, 0.68, 0.18, 0.24))
		draw_arc(hpt, 28.0, 0.0, TAU, 32, Color(0.84, 0.45, 0.10, 0.85), 2.0)

		# Key landmark labels
		var marks := [
			{"pos": Vector2(382.0, 815.0), "text": "西门回小院", "col": Color(0.14, 0.45, 0.22, 1.0)},
			{"pos": Vector2(890.0, 520.0), "text": "纺织厂", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(2800.0, 520.0), "text": "镇政府", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(4135.0, 500.0), "text": "中心小学", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(5480.0, 520.0), "text": "汽车站", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(920.0, 1130.0), "text": "卫生院", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(3260.0, 2240.0), "text": "供销社", "col": RetroTownTheme.SEAL_RED},
			{"pos": Vector2(3880.0, 2240.0), "text": "彩票亭/老街", "col": RetroTownTheme.INK_DARK},
			{"pos": Vector2(3530.0, 2940.0), "text": "双桥运河", "col": Color(0.14, 0.34, 0.42, 1.0)},
		]
		if font:
			draw_string(font, Vector2(hpt.x - 36.0, hpt.y - 32.0), hot_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.68, 0.28, 0.04, 1.0))
			for m in marks:
				var mp: Vector2 = m["pos"]
				var dp := Vector2(
					town_rect.position.x + (mp.x - lim.position.x) * sx,
					town_rect.position.y + (mp.y - lim.position.y) * sy
				)
				draw_circle(dp, 3.5, m["col"] as Color)
				draw_string(font, dp + Vector2(6.0, 4.0), str(m["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, m["col"] as Color)

		# Live Player Pin inside town_market
		if current_map_id == "town_market":
			var px := clampf(town_rect.position.x + (player_world_pos.x - lim.position.x) * sx, town_rect.position.x + 6.0, town_rect.end.x - 6.0)
			var py := clampf(town_rect.position.y + (player_world_pos.y - lim.position.y) * sy, town_rect.position.y + 6.0, town_rect.end.y - 6.0)
			_draw_player_pin(Vector2(px, py))

	func _draw_player_pin(pos: Vector2) -> void:
		draw_circle(pos, 10.0, Color(0.86, 0.16, 0.14, 0.28))
		draw_circle(pos, 6.0, Color(0.86, 0.16, 0.14, 1.0))
		draw_arc(pos, 6.0, 0.0, TAU, 20, Color(1.0, 0.98, 0.9, 1.0), 1.8)
		var font := ThemeDB.fallback_font
		if font:
			draw_string(font, pos + Vector2(8.0, 4.0), "我", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.10, 0.08, 1.0))


var _canvas: MapCanvas = null
var _status_lbl: Label = null


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(960.0, 620.0)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(false))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "双桥镇 · 全境手绘导览图"
	title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	title.add_theme_font_size_override("font_size", 19)
	header.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	_status_lbl.add_theme_font_size_override("font_size", 13)
	header.add_child(_status_lbl)

	var close_b := RetroTownTheme.make_button("关闭 [M / Esc]", "wood")
	close_b.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_b)

	_canvas = MapCanvas.new()
	_canvas.custom_minimum_size = Vector2(916.0, 505.0)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_canvas)

	var legend := Label.new()
	legend.text = "红点：当前位置   |   绿标：西门回小院路口   |   红块：商铺   |   青块：学校/厂区/政务   |   金圈：今日风声热区（仅作导览，不可传送）"
	legend.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	legend.add_theme_font_size_override("font_size", 12)
	root.add_child(legend)


func refresh(player_pos: Vector2) -> void:
	if _canvas == null:
		return
	var map_names := {
		"house": "老陈家老屋",
		"home_yard": "家门前菜地",
		"mountain": "镇外后山秋林",
		"town_market": "双桥镇主街",
	}
	var rumor := GameSession.get_current_rumor()
	var hz := str(rumor.get("hotspot_zone", "bridge"))
	if GameSession.clock.day == 4:
		hz = "coop"
	elif GameSession.clock.day == 6:
		hz = "school"
	_canvas.current_map_id = GameSession.current_map_id
	_canvas.player_world_pos = player_pos
	_canvas.day_num = GameSession.clock.day
	_canvas.weather_str = GameSession.get_current_weather()
	_canvas.hotspot_zone = hz
	_canvas.queue_redraw()
	if _status_lbl:
		var wzh := "小雨" if GameSession.is_rainy_today() else "晴朗"
		_status_lbl.text = "第%d天 %s (%s) · 当前位于：%s" % [
			GameSession.clock.day,
			GameSession.clock.get_time_string(),
			wzh,
			str(map_names.get(GameSession.current_map_id, "双桥镇")),
		]
	_center_in_viewport()


func _center_in_viewport() -> void:
	size = custom_minimum_size
	var vp := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp = get_viewport().get_visible_rect().size
	position = Vector2(
		maxf(12.0, (vp.x - size.x) * 0.5),
		maxf(12.0, (vp.y - size.y) * 0.5)
	)
