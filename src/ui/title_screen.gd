class_name TitleScreen
extends Node2D
## Formal home/title screen featuring a live animated Shuangqiao town backdrop,
## retro game menu (New Game, conditional Continue Game, Quit), and a debug-only
## entry into the full-map MapDebugEditor.

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownWorldBuilder := preload("res://src/town_2d/town_world_builder.gd")

@onready var water_rect: ColorRect = $WaterOverlay
@onready var colliders_root: StaticBody2D = $CanalAndWorldColliders
@onready var ysort_world: Node2D = $YSortWorld
@onready var camera: Camera2D = $ShowcaseCamera

var _glide_time: float = 0.0
var _anchor_pos := Vector2(3420.0, 2560.0)

var _ui_layer: CanvasLayer = null
var _btn_continue: Button = null
var _btn_new: Button = null
var _btn_debug: Button = null
var _btn_quit: Button = null


func _ready() -> void:
	TownWorldBuilder.build(self, ysort_world, colliders_root, water_rect, null)
	_attach_shadows()
	if camera:
		camera.make_current()
		camera.global_position = _anchor_pos
	_build_title_ui()
	AudioManager.play_bgm("title", 0.5)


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


func _process(delta: float) -> void:
	_glide_time += delta
	if camera:
		camera.global_position = _anchor_pos + Vector2(sin(_glide_time * 0.16) * 260.0, cos(_glide_time * 0.11) * 90.0)


func start_new_game() -> void:
	GameSession.start_story_new_game()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func continue_game() -> void:
	if GameSession.has_save():
		GameSession.load_game()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func open_debug_editor() -> void:
	if not OS.is_debug_build():
		return
	get_tree().change_scene_to_file("res://scenes/dev/map_debug_editor.tscn")


func get_menu_buttons() -> Dictionary:
	return {
		"continue": _btn_continue,
		"new_game": _btn_new,
		"debug": _btn_debug,
		"quit": _btn_quit,
	}


func _build_title_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "TitleUILayer"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	# Soft warm-dark readability scrim letting the riverside town shine through
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.12, 0.09, 0.06, 0.36)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(scrim)

	var left_wash := ColorRect.new()
	left_wash.offset_left = 0.0
	left_wash.offset_top = 0.0
	left_wash.offset_right = 560.0
	left_wash.offset_bottom = 720.0
	left_wash.color = Color(0.10, 0.07, 0.05, 0.42)
	left_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(left_wash)

	# Title showcase column on the left-center
	var showcase := VBoxContainer.new()
	showcase.offset_left = 86.0
	showcase.offset_top = 128.0
	showcase.offset_right = 520.0
	showcase.add_theme_constant_override("separation", 12)
	_ui_layer.add_child(showcase)

	var era_lbl := Label.new()
	era_lbl.text = "1998 · 江南水乡小城记事"
	era_lbl.add_theme_color_override("font_color", Color(0.95, 0.87, 0.70, 0.96))
	era_lbl.add_theme_font_size_override("font_size", 18)
	showcase.add_child(era_lbl)

	var title_lbl := Label.new()
	title_lbl.name = "GameTitleLabel"
	title_lbl.text = "双桥镇往事"
	title_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88, 1.0))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.12, 0.07, 0.04, 0.85))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	title_lbl.add_theme_font_size_override("font_size", 62)
	showcase.add_child(title_lbl)

	var tagline := Label.new()
	tagline.text = "青石老街 · 粗布地摊 · 烟火人间"
	tagline.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72, 0.95))
	tagline.add_theme_font_size_override("font_size", 17)
	showcase.add_child(tagline)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 20.0)
	showcase.add_child(spacer)

	var menu_card := PanelContainer.new()
	menu_card.name = "TitleMenuCard"
	menu_card.custom_minimum_size = Vector2(310.0, 0.0)
	menu_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu_card.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	showcase.add_child(menu_card)

	var menu_vb := VBoxContainer.new()
	menu_vb.add_theme_constant_override("separation", 10)
	menu_card.add_child(menu_vb)

	_btn_continue = _make_menu_button("继续游戏", "wood")
	_btn_continue.name = "ContinueGameButton"
	_btn_continue.visible = GameSession.has_save()
	_btn_continue.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		continue_game()
	)
	menu_vb.add_child(_btn_continue)

	_btn_new = _make_menu_button("开始新游戏", "green")
	_btn_new.name = "NewGameButton"
	_btn_new.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		start_new_game()
	)
	menu_vb.add_child(_btn_new)

	_btn_debug = _make_menu_button("地图调试模式", "wood")
	_btn_debug.name = "DebugEditorButton"
	_btn_debug.visible = OS.is_debug_build()
	_btn_debug.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		AudioManager.stop_bgm(0.3)
		open_debug_editor()
	)
	menu_vb.add_child(_btn_debug)

	_btn_quit = _make_menu_button("退出游戏", "red")
	_btn_quit.name = "QuitGameButton"
	_btn_quit.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		get_tree().quit()
	)
	menu_vb.add_child(_btn_quit)

	var ver_lbl := Label.new()
	ver_lbl.text = "双桥镇往事 · 正式版"
	ver_lbl.offset_left = 1040.0
	ver_lbl.offset_top = 684.0
	ver_lbl.offset_right = 1262.0
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80, 0.78))
	ver_lbl.add_theme_font_size_override("font_size", 12)
	_ui_layer.add_child(ver_lbl)


func _make_menu_button(label_text: String, tone: String) -> Button:
	var b := RetroTownTheme.make_button(label_text, tone)
	b.custom_minimum_size = Vector2(268.0, 44.0)
	b.add_theme_font_size_override("font_size", 16)
	return b
