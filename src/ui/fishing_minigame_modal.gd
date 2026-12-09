class_name FishingMinigameModal
extends PanelContainer
## 1998 Jiangnan Canal & Mountain Brook tension-bar fishing minigame modal.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")

const BAR_HEIGHT: float = 232.0
const CATCH_BAR_H: float = 68.0


class TensionColumnCanvas:
	extends Control
	var bar_y: float = 120.0
	var bar_h: float = CATCH_BAR_H
	var fish_y: float = 130.0
	var fish_tex: Texture2D = null
	var progress: float = 0.34
	var overlapping: bool = true

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 24.0 or h < 40.0:
			return
		var col_r := Rect2(8.0, 6.0, 62.0, h - 12.0)
		draw_rect(col_r, Color(0.11, 0.25, 0.30, 0.96), true)
		draw_rect(col_r, Color(0.20, 0.44, 0.48, 0.90), false, 2.0)

		var cy0 := col_r.position.y + bar_y
		var bar_col := Color(0.32, 0.78, 0.42, 0.88) if overlapping else Color(0.24, 0.56, 0.34, 0.72)
		draw_rect(Rect2(col_r.position.x + 4.0, cy0, col_r.size.x - 8.0, bar_h), bar_col, true)
		draw_rect(Rect2(col_r.position.x + 4.0, cy0, col_r.size.x - 8.0, bar_h), Color(0.92, 0.98, 0.84, 0.92), false, 1.5)

		var fy := col_r.position.y + fish_y
		if fish_tex != null:
			draw_texture_rect(fish_tex, Rect2(col_r.position.x + 15.0, fy - 16.0, 32.0, 32.0), false)
		else:
			draw_circle(Vector2(col_r.position.x + 31.0, fy), 10.0, Color(0.96, 0.74, 0.28, 1.0))

		# Side progress gauge
		var p_r := Rect2(84.0, 6.0, 22.0, h - 12.0)
		draw_rect(p_r, Color(0.18, 0.14, 0.10, 0.95), true)
		draw_rect(p_r, Color(0.55, 0.40, 0.24, 1.0), false, 2.0)
		var fill_h := clampf(progress, 0.0, 1.0) * (p_r.size.y - 4.0)
		var fill_col := Color(0.92, 0.74, 0.22, 1.0) if progress >= 0.75 else Color(0.34, 0.72, 0.38, 1.0)
		draw_rect(Rect2(p_r.position.x + 2.0, p_r.end.y - 2.0 - fill_h, p_r.size.x - 4.0, fill_h), fill_col, true)


var _title_lbl: Label = null
var _status_lbl: Label = null
var _feedback_lbl: Label = null
var _canvas: TensionColumnCanvas = null
var _hold_btn: Button = null
var _close_btn: Button = null

var _water_zone: String = "canal"
var _fish_id: String = "crucian_carp"
var _used_bait: bool = false
var _active: bool = false
var _finished: bool = false
var _holding_input: bool = false

var _bar_y: float = 110.0
var _bar_vel: float = 0.0
var _fish_y: float = 130.0
var _fish_target_y: float = 90.0
var _fish_timer: float = 0.0
var _fish_speed: float = 95.0
var _progress: float = 0.34
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	custom_minimum_size = Vector2(450.0, 320.0)
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	_title_lbl = Label.new()
	_title_lbl.text = "【双桥古运河垂钓】"
	_title_lbl.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_title_lbl.add_theme_font_size_override("font_size", 18)
	root.add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "按住 [Space / 鼠标左键] 抬升绿区咬住鱼影，松开缓缓下沉！"
	_status_lbl.custom_minimum_size = Vector2(406.0, 0.0)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	_status_lbl.add_theme_font_size_override("font_size", 13)
	root.add_child(_status_lbl)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)

	_canvas = TensionColumnCanvas.new()
	_canvas.custom_minimum_size = Vector2(118.0, 244.0)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_holding_input = mb.pressed
	)
	body.add_child(_canvas)

	var r_col := VBoxContainer.new()
	r_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_col.add_theme_constant_override("separation", 10)
	body.add_child(r_col)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "浮漂猛地一沉，大鱼咬钩啦！\n稳住绿框把右侧进度条拉满即可上岸。"
	_feedback_lbl.custom_minimum_size = Vector2(274.0, 0.0)
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	r_col.add_child(_feedback_lbl)

	_hold_btn = RetroTownTheme.make_button("按住收线！ [Space]", "green")
	_hold_btn.button_down.connect(func() -> void: _holding_input = true)
	_hold_btn.button_up.connect(func() -> void: _holding_input = false)
	r_col.add_child(_hold_btn)

	_close_btn = RetroTownTheme.make_button("收竿离开 [Esc]", "wood")
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_holding_input = false
		_active = false
		visible = false
		close_requested.emit()
	)
	r_col.add_child(_close_btn)


func start_fishing(payload: Dictionary) -> void:
	_rng.randomize()
	_water_zone = str(payload.get("water_zone", "canal"))
	_used_bait = bool(payload.get("used_bait", false))
	_fish_id = str(payload.get("fish_id", GameSession.roll_fish_catch(_water_zone, _used_bait, _rng)))
	_active = true
	_finished = false
	_holding_input = false
	_bar_y = 115.0
	_bar_vel = 0.0
	_fish_y = 140.0
	_fish_target_y = _rng.randf_range(35.0, 185.0)
	_fish_timer = 0.85
	_fish_speed = 118.0 if _fish_id in ["hairy_crab", "grass_carp", "brook_perch"] else 86.0
	_progress = 0.34

	var zone_title := "后山清溪" if _water_zone == "brook" else "双桥古运河"
	var bait_str := " · 蚯蚓诱鱼生效" if _used_bait else ""
	if _title_lbl:
		_title_lbl.text = "【%s垂钓%s】" % [zone_title, bait_str]
	if _status_lbl:
		_status_lbl.text = "按住 [Space / 鼠标左键] 抬升绿区咬住鱼影，松开缓缓下沉！"
	if _feedback_lbl:
		_feedback_lbl.text = "浮漂猛地一沉，水下传来沉甸甸的拉力！稳住右侧进度条。"
	if _canvas:
		var finfo := DataRegistry.get_item(_fish_id)
		_canvas.fish_tex = DataRegistry.load_texture(str(finfo.get("icon", "")))
	if _hold_btn:
		_hold_btn.visible = true
	if _close_btn:
		_close_btn.text = "收竿放弃 [Esc]"
	_sync_canvas()
	_center_in_viewport()


func _process(delta: float) -> void:
	if not visible or not _active or _finished:
		return
	var held := _holding_input or Input.is_key_pressed(KEY_SPACE) or Input.is_action_pressed("interact")
	step_minigame(delta, held)


func step_minigame(delta: float, holding: bool) -> Dictionary:
	if not _active or _finished:
		return {"active": false, "finished": _finished}
	var accel := -620.0 if holding else 480.0
	_bar_vel = clampf(_bar_vel + accel * delta, -260.0, 260.0)
	_bar_y += _bar_vel * delta
	var max_bar_y := BAR_HEIGHT - CATCH_BAR_H
	if _bar_y <= 0.0:
		_bar_y = 0.0
		_bar_vel = maxf(0.0, _bar_vel)
	elif _bar_y >= max_bar_y:
		_bar_y = max_bar_y
		_bar_vel = minf(0.0, _bar_vel)

	_fish_timer -= delta
	if _fish_timer <= 0.0 or absf(_fish_y - _fish_target_y) < 6.0:
		_fish_target_y = _rng.randf_range(18.0, BAR_HEIGHT - 18.0)
		_fish_timer = _rng.randf_range(0.55, 1.35)
	_fish_y = move_toward(_fish_y, _fish_target_y, _fish_speed * delta)

	var overlapping := (_fish_y >= _bar_y - 6.0) and (_fish_y <= _bar_y + CATCH_BAR_H + 6.0)
	if overlapping:
		_progress = minf(1.0, _progress + 0.44 * delta)
	else:
		_progress = maxf(0.0, _progress - 0.19 * delta)
	_sync_canvas(overlapping)

	if _progress >= 1.0:
		return _resolve(true)
	elif _progress <= 0.0:
		return _resolve(false)
	return {"active": true, "finished": false, "progress": _progress, "overlapping": overlapping}


func force_complete_for_test(win: bool) -> Dictionary:
	return _resolve(win)


func _resolve(won: bool) -> Dictionary:
	_active = false
	_finished = true
	_holding_input = false
	if _hold_btn:
		_hold_btn.visible = false
	if _close_btn:
		_close_btn.text = "提篓收竿 [Space / E / Esc]"

	var result := {"ok": false, "won": won, "fish_id": _fish_id, "water_zone": _water_zone}
	if won:
		var catch_res := GameSession.complete_fish_catch(_fish_id)
		AudioManager.play_sfx("fish_catch", -4.0)
		var info := DataRegistry.get_item(_fish_id)
		var nm := str(info.get("name", _fish_id))
		var stall_p := GameSession.get_stall_item_price(_fish_id)
		var buy_p := GameSession.get_direct_buyback_price(_fish_id, "noodle_shop")
		result["ok"] = bool(catch_res.get("ok", false))
		result["name"] = nm
		if _feedback_lbl:
			if bool(catch_res.get("ok", false)):
				_feedback_lbl.text = "漂亮！拉上来一只活蹦乱跳的【%s】！\n面馆收购约 ¥%d · 摆摊参考 ¥%d" % [nm, buy_p, stall_p]
			else:
				_feedback_lbl.text = str(catch_res.get("reason", "竹筐满了"))
	else:
		AudioManager.play_sfx("splash", -6.0)
		if _feedback_lbl:
			_feedback_lbl.text = "水花一翻，线口松了，鱼儿顺着水草游跑啦……"
	EventBus.fishing_minigame_finished.emit(result)
	_center_in_viewport()
	return result


func get_fish_state() -> Dictionary:
	return {
		"active": _active,
		"finished": _finished,
		"fish_id": _fish_id,
		"water_zone": _water_zone,
		"progress": _progress,
		"bar_y": _bar_y,
		"fish_y": _fish_y,
	}


func _sync_canvas(overlapping: bool = true) -> void:
	if _canvas:
		_canvas.bar_y = _bar_y
		_canvas.fish_y = _fish_y
		_canvas.progress = _progress
		_canvas.overlapping = overlapping
		_canvas.queue_redraw()


func _center_in_viewport() -> void:
	_apply_center()
	call_deferred("_apply_center")


func _apply_center() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	var cmin := get_combined_minimum_size()
	size = Vector2(maxf(custom_minimum_size.x, cmin.x), cmin.y)
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp_size = get_viewport().get_visible_rect().size
	position = Vector2(
		maxf(12.0, (vp_size.x - size.x) * 0.5),
		maxf(12.0, (vp_size.y - size.y) * 0.5)
	)
