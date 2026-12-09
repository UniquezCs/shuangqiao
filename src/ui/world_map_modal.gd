class_name WorldMapModal
extends PanelContainer
## Hand-drawn 1990s retro overview map of all 4 zones (House, HomeYard, Mountain, Shuangqiao Town) with live player pin & rumor hotspot.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")
const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")
const MountainLayoutData := preload("res://src/maps/mountain_layout_data.gd")
const BrickYardLayoutData := preload("res://src/maps/brick_yard_layout_data.gd")

const TEX_MAP_CANVAS := preload("res://assets/sprites_2d/ui/world_map_canvas.png")
const TEX_PIN_PLAYER := preload("res://assets/sprites_2d/ui/world_map_pin_player.png")
const TEX_HOTSPOT_RING := preload("res://assets/sprites_2d/ui/world_map_hotspot_ring.png")
const TEX_ICON_SHOP := preload("res://assets/sprites_2d/ui/world_map_icon_shop.png")
const TEX_ICON_CIVIC := preload("res://assets/sprites_2d/ui/world_map_icon_civic.png")
const TEX_ICON_HOME := preload("res://assets/sprites_2d/ui/world_map_icon_home.png")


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

		# Pre-baked 32-color pixel-art Jiangnan parchment overview map
		draw_texture_rect(TEX_MAP_CANVAS, Rect2(Vector2.ZERO, size), false)

		var rural_h := 78.0
		var town_rect := Rect2(14.0, rural_h + 18.0, w - 28.0, h - rural_h - 30.0)
		var boxes := [
			{"id": "house", "title": "老陈家老屋", "rect": Rect2(20.0, 10.0, 150.0, 62.0), "map_size": HouseLayoutData.MAP_SIZE},
			{"id": "home_yard", "title": "家门前菜地", "rect": Rect2(190.0, 10.0, 175.0, 62.0), "map_size": HomeYardLayoutData.MAP_SIZE},
			{"id": "mountain", "title": "后山猎场·溪钓", "rect": Rect2(385.0, 10.0, 195.0, 62.0), "map_size": MountainLayoutData.MAP_SIZE},
			{"id": "brick_yard", "title": "纺织厂工地(搬砖)", "rect": Rect2(600.0, 10.0, 210.0, 62.0), "map_size": BrickYardLayoutData.MAP_SIZE},
		]
		var font := ThemeDB.fallback_font
		var lim := TownLayoutData.CAMERA_LIMIT_RECT
		var sx := town_rect.size.x / maxf(1.0, lim.size.x)
		var sy := town_rect.size.y / maxf(1.0, lim.size.y)

		for b in boxes:
			var bid := str(b["id"])
			var r: Rect2 = b["rect"]
			var msz: Vector2 = b["map_size"]
			var active := (current_map_id == bid)
			if active:
				draw_rect(r, RetroTownTheme.SEAL_RED, false, 2.5)
			if font:
				draw_string(font, Vector2(r.position.x + 10.0, r.position.y + 19.0), str(b["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, RetroTownTheme.INK_DARK)
			if active:
				var nx := clampf(player_world_pos.x / maxf(1.0, msz.x), 0.08, 0.92)
				var ny := clampf(player_world_pos.y / maxf(1.0, msz.y), 0.24, 0.88)
				_draw_player_pin(Vector2(r.position.x + nx * r.size.x, r.position.y + ny * r.size.y))

		# Today's rumor hotspot ring (pixel-art texture)
		var b_school := TownLayoutData.get_building("b_school")
		var b_factory := TownLayoutData.get_building("b_factory_gate")
		var b_coop := TownLayoutData.get_building("b_coop")
		var b_gov := TownLayoutData.get_building("b_town_gov")
		var b_bus := TownLayoutData.get_building("b_bus_station")
		var b_clinic := TownLayoutData.get_building("b_clinic")
		var b_lot := TownLayoutData.get_building("b_lottery")
		var center_br_x := float((TownLayoutData.BRIDGES[1] as Dictionary).get("x", TownLayoutData.PLAYER_START_POS.x))
		var hot_pos := Vector2(center_br_x, TownLayoutData.PLAYER_START_POS.y)
		var hot_label := "今日主集热区"
		if hotspot_zone == "school":
			hot_pos = (b_school.get("street_pos", Vector2(5435.0, 724.0)) as Vector2) if not b_school.is_empty() else Vector2(5435.0, 724.0)
			hot_label = "风声热区·小学"
		elif hotspot_zone == "factory":
			hot_pos = (b_factory.get("street_pos", Vector2(905.0, 748.0)) as Vector2) if not b_factory.is_empty() else Vector2(905.0, 748.0)
			hot_label = "风声热区·纺织厂"
		elif hotspot_zone == "coop":
			hot_pos = TownLayoutData.PLAYER_START_POS
			hot_label = "风声热区·老街供销"
		var hpt := Vector2(
			clampf(town_rect.position.x + (hot_pos.x - lim.position.x) * sx, town_rect.position.x + 32.0, town_rect.end.x - 32.0),
			clampf(town_rect.position.y + (hot_pos.y - lim.position.y) * sy, town_rect.position.y + 32.0, town_rect.end.y - 32.0)
		)
		draw_texture_rect(TEX_HOTSPOT_RING, Rect2(hpt - Vector2(28.0, 28.0), Vector2(56.0, 56.0)), false)

		# Key landmark pixel-art icons & labels
		var marks := [
			{"pos": Vector2(382.0, 860.0), "text": "西门回小院", "col": Color(0.14, 0.45, 0.22, 1.0), "icon": TEX_ICON_HOME},
			{"pos": (b_factory.get("pos", Vector2(905.0, 696.0)) as Vector2) - Vector2(0.0, 150.0), "text": "纺织厂", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_CIVIC},
			{"pos": (b_gov.get("pos", Vector2(3350.0, 696.0)) as Vector2) - Vector2(0.0, 150.0), "text": "镇政府", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_CIVIC},
			{"pos": (b_school.get("pos", Vector2(5435.0, 672.0)) as Vector2) - Vector2(0.0, 150.0), "text": "中心小学", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_CIVIC},
			{"pos": (b_bus.get("pos", Vector2(6920.0, 672.0)) as Vector2) - Vector2(0.0, 150.0), "text": "汽车站", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_CIVIC},
			{"pos": (b_clinic.get("pos", Vector2(905.0, 1606.0)) as Vector2) - Vector2(0.0, 150.0), "text": "卫生院", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_CIVIC},
			{"pos": (b_coop.get("pos", TownLayoutData.PLAYER_START_POS) as Vector2) - Vector2(0.0, 100.0), "text": "供销社(买渔猎具)", "col": RetroTownTheme.SEAL_RED, "icon": TEX_ICON_SHOP},
			{"pos": (b_lot.get("pos", Vector2(3160.0, 3300.0)) as Vector2) - Vector2(0.0, 100.0), "text": "彩票亭/老街", "col": RetroTownTheme.INK_DARK, "icon": TEX_ICON_SHOP},
			{"pos": Vector2(center_br_x, TownLayoutData.CANAL_WATER_TOP + 92.0), "text": "双桥运河·可垂钓", "col": Color(0.97, 0.94, 0.84, 1.0), "icon": null},
		]
		if font:
			var hlabel_pos := Vector2(hpt.x - 36.0, maxf(town_rect.position.y + 14.0, hpt.y - 30.0))
			draw_string(font, hlabel_pos + Vector2(1.0, 1.0), hot_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.95, 0.88, 0.92))
			draw_string(font, hlabel_pos, hot_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.68, 0.28, 0.04, 1.0))
			for m in marks:
				var mp: Vector2 = m["pos"]
				var dp := Vector2(
					town_rect.position.x + (mp.x - lim.position.x) * sx,
					town_rect.position.y + (mp.y - lim.position.y) * sy
				)
				var ico: Texture2D = m.get("icon", null) as Texture2D
				var label_pos := dp + Vector2(11.0, 4.0)
				var label_txt := str(m["text"])
				if ico != null:
					draw_texture_rect(ico, Rect2(dp - Vector2(9.0, 9.0), Vector2(18.0, 18.0)), false)
					for off in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)]:
						draw_string(font, label_pos + off, label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.95, 0.88, 0.92))
				else:
					draw_circle(dp, 3.5, m["col"] as Color)
					draw_string(font, dp + Vector2(12.0, 5.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.08, 0.14, 0.18, 0.92))
				draw_string(font, label_pos, label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, m["col"] as Color)

		# Live Player Pin inside town_market
		if current_map_id == "town_market":
			var px := clampf(town_rect.position.x + (player_world_pos.x - lim.position.x) * sx, town_rect.position.x + 12.0, town_rect.end.x - 12.0)
			var py := clampf(town_rect.position.y + (player_world_pos.y - lim.position.y) * sy, town_rect.position.y + 12.0, town_rect.end.y - 12.0)
			_draw_player_pin(Vector2(px, py))

	func _draw_player_pin(pos: Vector2) -> void:
		draw_texture_rect(TEX_PIN_PLAYER, Rect2(pos - Vector2(14.0, 24.0), Vector2(28.0, 28.0)), false)
		var font := ThemeDB.fallback_font
		if font:
			var label_pos := pos + Vector2(10.0, 2.0)
			for off in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)]:
				draw_string(font, label_pos + off, "我", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.95, 0.88, 0.92))
			draw_string(font, label_pos, "我", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.10, 0.08, 1.0))


var _canvas: MapCanvas = null
var _status_lbl: Label = null


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(972.0, 636.0)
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
	close_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		close_requested.emit()
	)
	header.add_child(close_b)

	_canvas = MapCanvas.new()
	_canvas.custom_minimum_size = Vector2(916.0, 504.0)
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
		"brick_yard": "纺织厂扩建工地",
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
