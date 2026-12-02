class_name MapDebugEditor
extends Node2D
## Dedicated full-map developer layout editor entered from TitleScreen (debug builds).
## Provides an overview camera over the entire 1990s town, mouse pan/zoom & WASD pan,
## live node selection/drag/resize/duplicate/delete, a dedicated bottom thumbnail Item Palette
## for all 8 street props & 15 town buildings, and permanent saving via TownLayoutStore.

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownWorldBuilder := preload("res://src/town_2d/town_world_builder.gd")
const TownLayoutStore := preload("res://src/town_2d/town_layout_store.gd")

const OVERVIEW_ZOOM := Vector2(0.114, 0.114)
const MIN_ZOOM: float = 0.09
const MAX_ZOOM: float = 1.80

@onready var colliders_root: StaticBody2D = $CanalAndWorldColliders
@onready var water_rect: ColorRect = $WaterOverlay
@onready var ysort_world: Node2D = $YSortWorld
@onready var camera: Camera2D = $EditorCamera

var _buildings_node: Node2D = null
var _props_node: Node2D = null
var _tex_cache: Dictionary = {}
var _prop_cache: Dictionary = {}

var current_mode: String = "edit"  # "edit", "place_prop", "place_building"
var selected_node: Node2D = null
var _selected_prop_type: String = "wooden_bench"
var _selected_bldg_style: String = "courtyard_house"
var _place_bldg_width: float = 280.0
var _place_prop_qty: int = 1
var _active_palette_tab: String = "props"  # "props" or "buildings"

var _dragging_node: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _panning: bool = false
var _pan_mouse_anchor: Vector2 = Vector2.ZERO
var _pan_cam_anchor: Vector2 = Vector2.ZERO
var _placed_counter: int = 1

var _hud_layer: CanvasLayer = null
var _top_bar: PanelContainer = null
var _palette_dock: PanelContainer = null
var _stats_lbl: Label = null
var _sel_lbl: Label = null
var _mode_edit_btn: Button = null
var _tab_props_btn: Button = null
var _tab_bldgs_btn: Button = null
var _palette_hbox: HBoxContainer = null
var _palette_cards: Dictionary = {}
var _qty_spin: SpinBox = null
var _width_spin: SpinBox = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0

var _selection_overlay: SelectionBoxOverlay = null
var _ghost_preview: Sprite2D = null


class SelectionBoxOverlay:
	extends Node2D
	var target_node: Node2D = null

	func _process(_delta: float) -> void:
		if target_node != null and is_instance_valid(target_node):
			visible = true
			global_position = target_node.global_position
			queue_redraw()
		else:
			visible = false

	func _draw() -> void:
		if target_node == null or not is_instance_valid(target_node):
			return
		var tw := float(target_node.get_meta("dev_target_w", 90.0))
		var vh := tw * 0.85
		for ch in target_node.get_children():
			if ch is Sprite2D and (ch as Sprite2D).texture != null:
				var spr := ch as Sprite2D
				vh = float(spr.texture.get_height()) * absf(spr.scale.y)
				break
		var rect := Rect2(-tw * 0.5 - 6.0, -vh - 6.0, tw + 12.0, vh + 14.0)
		draw_rect(rect, Color(0.86, 0.22, 0.16, 0.14), true)
		draw_rect(rect, Color(0.92, 0.25, 0.18, 0.95), false, 6.0)
		draw_circle(Vector2.ZERO, 12.0, Color(0.98, 0.84, 0.22, 0.95))


func _ready() -> void:
	_load_textures()
	TownWorldBuilder.build(self, ysort_world, colliders_root, water_rect, null)
	_buildings_node = ysort_world.get_node_or_null("Buildings") as Node2D if ysort_world else null
	_props_node = ysort_world.get_node_or_null("Props") as Node2D if ysort_world else null
	_attach_shadows()

	_selection_overlay = SelectionBoxOverlay.new()
	_selection_overlay.z_index = 90
	_selection_overlay.visible = false
	if ysort_world:
		ysort_world.add_child(_selection_overlay)

	_ghost_preview = Sprite2D.new()
	_ghost_preview.name = "GhostPreview"
	_ghost_preview.z_index = 95
	_ghost_preview.modulate = Color(1.0, 1.0, 1.0, 0.62)
	_ghost_preview.visible = false
	if ysort_world:
		ysort_world.add_child(_ghost_preview)

	reset_overview_camera()
	_build_editor_ui()
	_refresh_palette_cards()
	_refresh_stats()


func _load_textures() -> void:
	for k in TownLayoutData.TEX_PATHS.keys():
		var p := str(TownLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(p):
			_tex_cache[k] = load(p) as Texture2D
	for pk in TownLayoutData.PROP_TEX_PATHS.keys():
		var pp := str(TownLayoutData.PROP_TEX_PATHS[pk])
		if ResourceLoader.exists(pp):
			_prop_cache[pk] = load(pp) as Texture2D


func _attach_shadows() -> void:
	var sh_img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(64):
			var nx := (float(x) - 31.5) / 30.0
			var ny := (float(y) - 15.5) / 14.0
			var r2 := nx * nx + ny * ny
			var a := clampf((1.0 - r2) * 0.36, 0.0, 0.36)
			sh_img.set_pixel(x, y, Color(0.16, 0.12, 0.09, a))
	var sh_tex := ImageTexture.create_from_image(sh_img)
	for holder in get_tree().get_nodes_in_group("cast_shadow"):
		var s := Sprite2D.new()
		s.texture = sh_tex
		s.z_index = -1
		s.position = holder.get_meta("shadow_offset", Vector2.ZERO)
		s.scale = holder.get_meta("shadow_scale", Vector2.ONE)
		holder.add_child(s)


func get_camera() -> Camera2D:
	return camera


func reset_overview_camera() -> void:
	if camera == null:
		return
	camera.make_current()
	camera.zoom = OVERVIEW_ZOOM
	camera.global_position = TownLayoutData.CAMERA_LIMIT_RECT.get_center() + Vector2(0.0, 315.0)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false

	if camera:
		var pan_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if pan_dir.length_squared() > 0.001:
			var speed := 900.0 / maxf(0.15, camera.zoom.x)
			camera.global_position += pan_dir * speed * delta

	if _ghost_preview and current_mode != "edit":
		_ghost_preview.visible = not _is_pointer_over_ui(get_viewport().get_mouse_position())
		_ghost_preview.global_position = get_global_mouse_position()


func _is_pointer_over_ui(screen_pos: Vector2) -> bool:
	if _top_bar and _top_bar.visible and _top_bar.get_global_rect().has_point(screen_pos):
		return true
	if _palette_dock and _palette_dock.visible and _palette_dock.get_global_rect().has_point(screen_pos):
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at_cursor(1.14)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at_cursor(1.0 / 1.14)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_RIGHT and current_mode == "edit"):
			if mb.pressed:
				_panning = true
				_pan_mouse_anchor = mb.position
				_pan_cam_anchor = camera.global_position if camera else Vector2.ZERO
			else:
				_panning = false
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and current_mode != "edit":
			set_edit_mode()
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _is_pointer_over_ui(mb.position):
					return
				_handle_world_click(get_global_mouse_position())
				get_viewport().set_input_as_handled()
			else:
				_dragging_node = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning and camera:
			var delta_screen := mm.position - _pan_mouse_anchor
			camera.global_position = _pan_cam_anchor - delta_screen / maxf(0.12, camera.zoom.x)
		elif _dragging_node and selected_node != null and is_instance_valid(selected_node):
			move_node_to(selected_node, get_global_mouse_position() + _drag_offset)
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_ESCAPE and current_mode != "edit":
				set_edit_mode()
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_DELETE or kev.keycode == KEY_BACKSPACE:
				if selected_node != null:
					delete_node(selected_node)
					get_viewport().set_input_as_handled()


func _zoom_at_cursor(factor: float) -> void:
	if camera == null:
		return
	var before := get_global_mouse_position()
	var nz := clampf(camera.zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	camera.zoom = Vector2(nz, nz)
	var after := get_global_mouse_position()
	camera.global_position += (before - after)


func _handle_world_click(world_pos: Vector2) -> void:
	if current_mode == "place_prop":
		place_prop_at(_selected_prop_type, world_pos, _place_prop_qty)
	elif current_mode == "place_building":
		place_building_at(_selected_bldg_style, world_pos, _place_bldg_width)
	else:
		var picked := _pick_node_at(world_pos)
		selected_node = picked
		if _selection_overlay:
			_selection_overlay.target_node = selected_node
		if picked != null:
			_dragging_node = true
			_drag_offset = picked.global_position - world_pos
	_refresh_stats()


func _pick_node_at(world_pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := 160.0
	if _props_node:
		for ch in _props_node.get_children():
			if ch is Node2D:
				var p := ch as Node2D
				var d := p.global_position.distance_to(world_pos)
				if d < 72.0 and d < best_d:
					best_d = d
					best = p
	if best != null:
		return best
	if _buildings_node:
		for ch in _buildings_node.get_children():
			if ch is Node2D:
				var bp := (ch as Node2D).global_position
				var tw := float(ch.get_meta("dev_target_w", 280.0))
				var vh := tw * float(TownLayoutData.TEX_ASPECT.get(str(ch.get_meta("dev_bldg_style", "")), 0.85))
				var rect := Rect2(bp.x - tw * 0.5, bp.y - vh, tw, vh + 12.0)
				if rect.has_point(world_pos):
					return ch as Node2D
	return null


func set_edit_mode() -> void:
	current_mode = "edit"
	if _mode_edit_btn:
		_mode_edit_btn.button_pressed = true
	if _ghost_preview:
		_ghost_preview.visible = false
	_highlight_active_card("")
	_refresh_stats()


func select_palette_tab(tab_name: String) -> void:
	_active_palette_tab = "buildings" if tab_name == "buildings" else "props"
	if _tab_props_btn:
		_tab_props_btn.button_pressed = (_active_palette_tab == "props")
	if _tab_bldgs_btn:
		_tab_bldgs_btn.button_pressed = (_active_palette_tab == "buildings")
	_refresh_palette_cards()


func select_palette_item(kind: String, key: String) -> void:
	if _mode_edit_btn:
		_mode_edit_btn.button_pressed = false
	if kind == "prop":
		_selected_prop_type = key
		current_mode = "place_prop"
		var p_tex: Texture2D = _prop_cache.get(key, null)
		if _ghost_preview and p_tex != null:
			var pspec := TownLayoutData._prop_spec(key, Vector2.ZERO)
			var tw := float(pspec.get("target_w", 64.0))
			var sc := tw / maxf(1.0, float(p_tex.get_width()))
			_ghost_preview.texture = p_tex
			_ghost_preview.scale = Vector2(sc, sc)
			_ghost_preview.offset = Vector2(0.0, -float(p_tex.get_height()) * 0.5 + 4.0)
	else:
		_selected_bldg_style = key
		current_mode = "place_building"
		_place_bldg_width = float(TownLayoutData.DEFAULT_WEIGHTS.get(key, 280.0))
		if _width_spin:
			_width_spin.value = _place_bldg_width
		var b_tex: Texture2D = _tex_cache.get(key, null)
		if _ghost_preview and b_tex != null:
			var sc := _place_bldg_width / maxf(1.0, float(b_tex.get_width()))
			_ghost_preview.texture = b_tex
			_ghost_preview.scale = Vector2(sc, sc)
			_ghost_preview.offset = Vector2(0.0, -float(b_tex.get_height()) * 0.5)
	_highlight_active_card(kind + ":" + key)
	_refresh_stats()


func move_node_to(node: Node2D, new_pos: Vector2) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.position = new_pos
	_refresh_stats()


func adjust_selected_width(delta_w: float) -> void:
	if selected_node == null or not is_instance_valid(selected_node):
		return
	var cur_w := float(selected_node.get_meta("dev_target_w", 120.0))
	TownLayoutStore.resize_node_width(selected_node, cur_w + delta_w)
	_refresh_stats()


func duplicate_node(node: Node2D) -> Node2D:
	if node == null or not is_instance_valid(node):
		return null
	if _props_node and node.get_parent() == _props_node:
		var ptype := str(node.get_meta("dev_prop_type", "wooden_bench"))
		var res := place_prop_at(ptype, node.position + Vector2(54.0, 24.0), 1)
		return res[0] if not res.is_empty() else null
	elif _buildings_node and node.get_parent() == _buildings_node:
		var bstyle := str(node.get_meta("dev_bldg_style", "courtyard_house"))
		var tw := float(node.get_meta("dev_target_w", 280.0))
		return place_building_at(bstyle, node.position + Vector2(tw + 24.0, 0.0), tw)
	return null


func delete_node(node: Node2D) -> void:
	if node == null or not is_instance_valid(node):
		return
	if selected_node == node:
		selected_node = null
		if _selection_overlay:
			_selection_overlay.target_node = null
	var par := node.get_parent()
	if par:
		par.remove_child(node)
	node.queue_free()
	_refresh_stats()


func place_prop_at(prop_type: String, world_pos: Vector2, qty: int = 1) -> Array[Node2D]:
	var created: Array[Node2D] = []
	if _props_node == null:
		return created
	var ptex: Texture2D = _prop_cache.get(prop_type, null)
	if ptex == null:
		return created
	for i in range(maxi(1, qty)):
		_placed_counter += 1
		var base_spec := TownLayoutData._prop_spec(prop_type, world_pos)
		var tw := float(base_spec.get("target_w", 64.0))
		var offset := Vector2(float(i % 3) * (tw + 14.0), float(i / 3) * 44.0)
		base_spec["pos"] = world_pos + offset
		var pname := "DevProp_%s_%d_%d" % [prop_type, Time.get_ticks_msec() % 100000, _placed_counter]
		var pn := TownLayoutStore.spawn_prop_node(base_spec, pname, ptex)
		_props_node.add_child(pn)
		created.append(pn)
		selected_node = pn
	if _selection_overlay:
		_selection_overlay.target_node = selected_node
	_refresh_stats()
	return created


func place_building_at(tex_key: String, world_pos: Vector2, target_w: float = -1.0) -> Node2D:
	if _buildings_node == null:
		return null
	var btex: Texture2D = _tex_cache.get(tex_key, null)
	if btex == null:
		return null
	_placed_counter += 1
	var w := target_w if target_w > 0.0 else float(TownLayoutData.DEFAULT_WEIGHTS.get(tex_key, 280.0))
	var bid := "DevBldg_%s_%d_%d" % [tex_key, Time.get_ticks_msec() % 100000, _placed_counter]
	var spec := {
		"id": bid,
		"tex_key": tex_key,
		"label": TownLayoutStore.BLDG_LABELS.get(tex_key, tex_key),
		"category": "home",
		"interact_id": "",
		"pos": world_pos,
		"target_w": w,
	}
	var bn := TownLayoutStore.spawn_building_node(spec, btex)
	_buildings_node.add_child(bn)
	selected_node = bn
	if _selection_overlay:
		_selection_overlay.target_node = selected_node
	_refresh_stats()
	return bn


func save_layout_permanently(custom_path: String = "") -> Dictionary:
	var res := TownLayoutStore.save_from_world(_buildings_node, _props_node, custom_path)
	if bool(res.get("ok", false)):
		_show_toast("已永久保存地图布局至 %s" % str(res.get("path", "")))
	else:
		_show_toast("保存失败，请检查文件权限")
	return res


func reset_layout_to_default() -> void:
	TownLayoutStore.clear_overrides()
	get_tree().reload_current_scene()


func get_node_counts() -> Dictionary:
	return {
		"buildings": _buildings_node.get_child_count() if _buildings_node else 0,
		"props": _props_node.get_child_count() if _props_node else 0,
	}


func get_palette_item_count(tab: String = "all") -> int:
	if tab == "props":
		return TownLayoutData.PROP_TEX_PATHS.size()
	if tab == "buildings":
		return TownLayoutData.TEX_PATHS.size()
	return TownLayoutData.PROP_TEX_PATHS.size() + TownLayoutData.TEX_PATHS.size()


func _show_toast(msg: String) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = 3.2


func _refresh_stats() -> void:
	if _stats_lbl:
		var counts := get_node_counts()
		_stats_lbl.text = "建筑:%d  物件:%d" % [int(counts["buildings"]), int(counts["props"])]
	if _sel_lbl:
		if current_mode == "place_prop":
			_sel_lbl.text = "摆放物件: %s ×%d (左键放置, 右键/Esc返回编辑)" % [TownLayoutStore.PROP_LABELS.get(_selected_prop_type, _selected_prop_type), _place_prop_qty]
		elif current_mode == "place_building":
			_sel_lbl.text = "摆放建筑: %s 宽%.0f (左键放置, 右键/Esc返回编辑)" % [TownLayoutStore.BLDG_LABELS.get(_selected_bldg_style, _selected_bldg_style), _place_bldg_width]
		elif selected_node != null and is_instance_valid(selected_node):
			var p := selected_node.position
			var tw := float(selected_node.get_meta("dev_target_w", 0.0))
			_sel_lbl.text = "已选: %s (%.0f, %.0f) 宽%.0f" % [selected_node.name, p.x, p.y, tw]
		else:
			_sel_lbl.text = "点选/拖动建筑或物件 | 滚轮缩放 | WASD或右键拖拽平移"


func _build_editor_ui() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	add_child(_hud_layer)

	# 1. Top Toolbar
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopToolbar"
	_top_bar.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	_top_bar.offset_left = 10.0
	_top_bar.offset_top = 8.0
	_top_bar.offset_right = 1270.0
	_top_bar.offset_bottom = 86.0
	_hud_layer.add_child(_top_bar)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 5)
	_top_bar.add_child(top_vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	top_vbox.add_child(row1)

	var title := Label.new()
	title.text = "双桥镇 · 地图布局调试"
	title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	title.add_theme_font_size_override("font_size", 15)
	row1.add_child(title)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	row1.add_child(_stats_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(spacer)

	_mode_edit_btn = RetroTownTheme.make_button("选择/移动", "wood")
	_mode_edit_btn.toggle_mode = true
	_mode_edit_btn.button_pressed = true
	_mode_edit_btn.pressed.connect(set_edit_mode)
	row1.add_child(_mode_edit_btn)

	for pair in [
		["宽-20", func() -> void: adjust_selected_width(-20.0)],
		["宽+20", func() -> void: adjust_selected_width(20.0)],
		["复制", func() -> void: duplicate_node(selected_node)],
		["删除", func() -> void: delete_node(selected_node)],
		["全貌视角", func() -> void: reset_overview_camera()],
	]:
		var btn := RetroTownTheme.make_button(str(pair[0]), "wood")
		btn.pressed.connect(pair[1])
		row1.add_child(btn)

	var btn_reset := RetroTownTheme.make_button("恢复默认", "wood")
	btn_reset.pressed.connect(reset_layout_to_default)
	row1.add_child(btn_reset)

	var btn_save := RetroTownTheme.make_button("保存布局", "green")
	btn_save.pressed.connect(func() -> void: save_layout_permanently())
	row1.add_child(btn_save)

	var btn_play := RetroTownTheme.make_button("试玩地图", "wood")
	btn_play.pressed.connect(func() -> void:
		GameSession.new_game(false)
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	)
	row1.add_child(btn_play)

	var btn_home := RetroTownTheme.make_button("返回首页", "red")
	btn_home.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/title_screen.tscn")
	)
	row1.add_child(btn_home)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	top_vbox.add_child(row2)
	_sel_lbl = Label.new()
	_sel_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sel_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_sel_lbl.add_theme_font_size_override("font_size", 12)
	row2.add_child(_sel_lbl)

	var qty_lbl := Label.new()
	qty_lbl.text = "物件数量:"
	qty_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	qty_lbl.add_theme_font_size_override("font_size", 12)
	row2.add_child(qty_lbl)
	_qty_spin = SpinBox.new()
	_qty_spin.min_value = 1
	_qty_spin.max_value = 5
	_qty_spin.value = 1
	_qty_spin.value_changed.connect(func(v: float) -> void:
		_place_prop_qty = int(v)
		_refresh_stats()
	)
	row2.add_child(_qty_spin)

	var w_lbl := Label.new()
	w_lbl.text = "建筑宽:"
	w_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	w_lbl.add_theme_font_size_override("font_size", 12)
	row2.add_child(w_lbl)
	_width_spin = SpinBox.new()
	_width_spin.min_value = 140
	_width_spin.max_value = 720
	_width_spin.step = 20
	_width_spin.value = 280
	_width_spin.value_changed.connect(func(v: float) -> void:
		_place_bldg_width = v
		if current_mode == "place_building":
			select_palette_item("building", _selected_bldg_style)
	)
	row2.add_child(_width_spin)

	# Toast Banner
	_toast_lbl = Label.new()
	_toast_lbl.visible = false
	_toast_lbl.offset_left = 340.0
	_toast_lbl.offset_top = 96.0
	_toast_lbl.offset_right = 940.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var toast_sb := StyleBoxFlat.new()
	toast_sb.bg_color = Color(0.16, 0.12, 0.08, 0.90)
	toast_sb.corner_radius_top_left = 8
	toast_sb.corner_radius_top_right = 8
	toast_sb.corner_radius_bottom_left = 8
	toast_sb.corner_radius_bottom_right = 8
	toast_sb.content_margin_left = 12
	toast_sb.content_margin_right = 12
	toast_sb.content_margin_top = 6
	toast_sb.content_margin_bottom = 6
	_toast_lbl.add_theme_stylebox_override("normal", toast_sb)
	_toast_lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.80, 1.0))
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_hud_layer.add_child(_toast_lbl)

	# 2. Dedicated Bottom Item Palette Bar
	_palette_dock = PanelContainer.new()
	_palette_dock.name = "ItemPalettePanel"
	_palette_dock.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	_palette_dock.offset_left = 10.0
	_palette_dock.offset_top = 562.0
	_palette_dock.offset_right = 1270.0
	_palette_dock.offset_bottom = 712.0
	_hud_layer.add_child(_palette_dock)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 6)
	_palette_dock.add_child(p_vbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	p_vbox.add_child(tab_row)

	var pal_title := Label.new()
	pal_title.text = "可摆放物品栏"
	pal_title.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	pal_title.add_theme_font_size_override("font_size", 13)
	tab_row.add_child(pal_title)

	_tab_props_btn = RetroTownTheme.make_button("街景物件 (%d)" % TownLayoutData.PROP_TEX_PATHS.size(), "wood")
	_tab_props_btn.toggle_mode = true
	_tab_props_btn.button_pressed = true
	_tab_props_btn.pressed.connect(func() -> void: select_palette_tab("props"))
	tab_row.add_child(_tab_props_btn)

	_tab_bldgs_btn = RetroTownTheme.make_button("城镇建筑 (%d)" % TownLayoutData.TEX_PATHS.size(), "wood")
	_tab_bldgs_btn.toggle_mode = true
	_tab_bldgs_btn.button_pressed = false
	_tab_bldgs_btn.pressed.connect(func() -> void: select_palette_tab("buildings"))
	tab_row.add_child(_tab_bldgs_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	p_vbox.add_child(scroll)

	_palette_hbox = HBoxContainer.new()
	_palette_hbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_palette_hbox)


func _refresh_palette_cards() -> void:
	if _palette_hbox == null:
		return
	for ch in _palette_hbox.get_children():
		_palette_hbox.remove_child(ch)
		ch.queue_free()
	_palette_cards.clear()

	if _active_palette_tab == "props":
		for pk in TownLayoutData.PROP_TEX_PATHS.keys():
			var key := str(pk)
			_add_palette_card("prop", key, str(TownLayoutStore.PROP_LABELS.get(key, key)), _prop_cache.get(key, null))
	else:
		for bk in TownLayoutData.TEX_PATHS.keys():
			var key := str(bk)
			_add_palette_card("building", key, str(TownLayoutStore.BLDG_LABELS.get(key, key)), _tex_cache.get(key, null))


func _add_palette_card(kind: String, key: String, title: String, tex: Texture2D) -> void:
	var card_btn := Button.new()
	card_btn.custom_minimum_size = Vector2(96.0, 92.0)
	card_btn.focus_mode = Control.FOCUS_NONE
	card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card_btn.pressed.connect(func() -> void: select_palette_item(kind, key))
	_style_palette_card(card_btn, false)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 4
	vb.offset_top = 4
	vb.offset_right = -4
	vb.offset_bottom = -4
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	card_btn.add_child(vb)

	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tr)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	_palette_hbox.add_child(card_btn)
	_palette_cards[kind + ":" + key] = card_btn


func _highlight_active_card(active_id: String) -> void:
	for k in _palette_cards.keys():
		var b := _palette_cards[k] as Button
		if b:
			_style_palette_card(b, k == active_id)


func _style_palette_card(btn: Button, selected: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.94, 0.80, 1.0) if selected else Color(0.93, 0.88, 0.78, 0.95)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = RetroTownTheme.SEAL_RED if selected else Color(0.55, 0.44, 0.34, 0.75)
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_left = 4
	st.corner_radius_bottom_right = 4
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
