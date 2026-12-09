class_name BrickQteModal
extends PanelContainer
## 6-beat rhythm & balance bar QTE for 1998 Textile Factory Brick Yard shifts.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")

const TOTAL_BEATS: int = 6
const PERFECT_LO: float = 0.43
const PERFECT_HI: float = 0.57
const GOOD_LO: float = 0.28
const GOOD_HI: float = 0.72


class RhythmBarCanvas:
	extends Control
	var needle_ratio: float = 0.15

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 16.0 or h <= 16.0:
			return
		# Wooden trough base
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.20, 0.15, 0.11, 0.96), true)
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.48, 0.34, 0.20, 1.0), false, 2.0)
		# Good zone (muted green)
		draw_rect(Rect2(GOOD_LO * w, 4.0, (GOOD_HI - GOOD_LO) * w, h - 8.0), Color(0.26, 0.56, 0.34, 0.92), true)
		# Perfect sweet spot (warm gold)
		draw_rect(Rect2(PERFECT_LO * w, 3.0, (PERFECT_HI - PERFECT_LO) * w, h - 6.0), Color(0.92, 0.72, 0.22, 0.96), true)
		# Moving brick marker needle
		var nx := clampf(needle_ratio, 0.02, 0.98) * w
		draw_rect(Rect2(nx - 6.0, 2.0, 12.0, h - 4.0), Color(0.84, 0.26, 0.18, 1.0), true)
		draw_rect(Rect2(nx - 6.0, 2.0, 12.0, h - 4.0), Color(0.99, 0.94, 0.84, 1.0), false, 2.0)


var _title_lbl: Label = null
var _status_lbl: Label = null
var _bar_canvas: RhythmBarCanvas = null
var _feedback_lbl: Label = null
var _hit_btn: Button = null
var _close_btn: Button = null

var _shift_idx: int = 1
var _max_shifts: int = 4
var _active: bool = false
var _finished: bool = false
var _needle_pos: float = 0.08
var _needle_dir: float = 1.0
var _needle_speed: float = 1.08
var _beat_idx: int = 0
var _score_sum: float = 0.0
var _perfect_count: int = 0
var _combo: int = 0


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	custom_minimum_size = Vector2(560.0, 220.0)
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_title_lbl = Label.new()
	_title_lbl.text = "【双桥工地搬砖 · 第 1/4 班】"
	_title_lbl.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_title_lbl.add_theme_font_size_override("font_size", 18)
	root.add_child(_title_lbl)

	var hint := Label.new()
	hint.text = "趁红砖标块滑入中央【金色精准区】或【绿色稳当区】时按下 [Space] / 点击卸砖！"
	hint.custom_minimum_size = Vector2(512.0, 0.0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	hint.add_theme_font_size_override("font_size", 13)
	root.add_child(hint)

	_status_lbl = Label.new()
	_status_lbl.text = "第 1 / 6 趟 · 连击 0"
	_status_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_status_lbl.add_theme_font_size_override("font_size", 15)
	root.add_child(_status_lbl)

	_bar_canvas = RhythmBarCanvas.new()
	_bar_canvas.custom_minimum_size = Vector2(512.0, 44.0)
	_bar_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _active and not _finished:
				press_beat()
	)
	root.add_child(_bar_canvas)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "深吸一口气，准点拍稳！"
	_feedback_lbl.add_theme_color_override("font_color", RetroTownTheme.COOP_GREEN)
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	root.add_child(_feedback_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	root.add_child(foot)

	_hit_btn = RetroTownTheme.make_button("稳稳卸砖！ [Space / E]", "green")
	_hit_btn.pressed.connect(func() -> void:
		if _active and not _finished:
			press_beat()
	)
	foot.add_child(_hit_btn)

	_close_btn = RetroTownTheme.make_button("领钱收工 [Esc]", "wood")
	_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		visible = false
		_active = false
		close_requested.emit()
	)
	foot.add_child(_close_btn)


func start_shift(shift_idx: int, max_shifts: int) -> void:
	_shift_idx = shift_idx
	_max_shifts = max_shifts
	_active = true
	_finished = false
	_needle_pos = 0.12
	_needle_dir = 1.0
	_needle_speed = 1.05
	_beat_idx = 0
	_score_sum = 0.0
	_perfect_count = 0
	_combo = 0
	if _title_lbl:
		_title_lbl.text = "【双桥工地搬砖 · 第 %d/%d 班】" % [_shift_idx, _max_shifts]
	if _feedback_lbl:
		_feedback_lbl.text = "工头喊号子了：盯紧金区按 [Space] 或点击卸砖！"
	if _hit_btn:
		_hit_btn.visible = true
		_hit_btn.disabled = false
	if _close_btn:
		_close_btn.text = "放弃本班 [Esc]"
	_sync_ui()
	_center_in_viewport()


func _process(delta: float) -> void:
	if not visible or not _active or _finished:
		return
	_needle_pos += _needle_dir * _needle_speed * delta
	if _needle_pos >= 0.96:
		_needle_pos = 0.96
		_needle_dir = -1.0
	elif _needle_pos <= 0.04:
		_needle_pos = 0.04
		_needle_dir = 1.0
	if _bar_canvas:
		_bar_canvas.needle_ratio = _needle_pos
		_bar_canvas.queue_redraw()


func press_beat() -> Dictionary:
	return trigger_hit_at_ratio(_needle_pos)


func trigger_hit_at_ratio(ratio: float) -> Dictionary:
	if not _active or _finished:
		return {"ok": false}
	var grade := "失手"
	var pts := 0.22
	if ratio >= PERFECT_LO and ratio <= PERFECT_HI:
		grade = "漂亮！稳稳落垛"
		pts = 1.0
		_perfect_count += 1
		_combo += 1
	elif ratio >= GOOD_LO and ratio <= GOOD_HI:
		grade = "不错！力道刚好"
		pts = 0.72
		_combo += 1
	else:
		_combo = 0
	_score_sum += pts
	_beat_idx += 1
	_needle_speed = minf(1.55, 1.05 + float(_beat_idx) * 0.08)
	AudioManager.play_sfx("brick_hit", -4.0)
	if _feedback_lbl:
		_feedback_lbl.text = "%s（连击 %d）" % [grade, _combo]

	if _beat_idx >= TOTAL_BEATS:
		return _finish_shift()
	_sync_ui()
	return {"ok": true, "beat": _beat_idx, "grade": grade, "finished": false}


func _finish_shift() -> Dictionary:
	_finished = true
	_active = false
	var ratio := clampf(_score_sum / float(TOTAL_BEATS), 0.0, 1.0)
	var res := GameSession.complete_brick_shift(ratio, _perfect_count)
	AudioManager.play_sfx("brick_pay", -4.0)
	if _hit_btn:
		_hit_btn.visible = false
	if _close_btn:
		_close_btn.text = "领钱收工 [Space / E / Esc]"
	if bool(res.get("ok", false)):
		var pay := int(res.get("pay", 12))
		if _status_lbl:
			_status_lbl.text = "本班干完！精准 %d/%d · 到手现钱 +¥%d" % [_perfect_count, TOTAL_BEATS, pay]
		if _feedback_lbl:
			_feedback_lbl.text = "赵工头拍拍肩膀：“这批红砖码得真齐整，工钱收好！”"
	else:
		if _feedback_lbl:
			_feedback_lbl.text = str(res.get("reason", "今日班次已结算"))
	EventBus.brick_qte_finished.emit(res)
	_center_in_viewport()
	return res


func get_qte_state() -> Dictionary:
	return {
		"active": _active,
		"finished": _finished,
		"beat": _beat_idx,
		"total_beats": TOTAL_BEATS,
		"perfect_count": _perfect_count,
		"needle_ratio": _needle_pos,
	}


func _sync_ui() -> void:
	if _status_lbl:
		_status_lbl.text = "第 %d / %d 趟 · 精准 %d · 连击 %d" % [mini(_beat_idx + 1, TOTAL_BEATS), TOTAL_BEATS, _perfect_count, _combo]
	if _bar_canvas:
		_bar_canvas.needle_ratio = _needle_pos
		_bar_canvas.queue_redraw()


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
