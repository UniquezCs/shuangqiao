class_name ShopModal
extends PanelContainer
## Supply Coop & Grocery wholesale procurement and equipment upgrade modal driven by DataRegistry.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")

var _title_lbl: Label = null
var _cash_lbl: Label = null
var _list_box: VBoxContainer = null
var _feedback_lbl: Label = null
var _icon_cache: Dictionary = {}


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(760.0, 520.0)
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(false))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.text = "供销社批发部 · 进货补给"
	_title_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_title_lbl.add_theme_font_size_override("font_size", 18)
	header.add_child(_title_lbl)

	_cash_lbl = Label.new()
	_cash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cash_lbl.add_theme_color_override("font_color", RetroTownTheme.COOP_GREEN)
	_cash_lbl.add_theme_font_size_override("font_size", 15)
	header.add_child(_cash_lbl)

	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 7)
	scroll.add_child(_list_box)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_feedback_lbl = Label.new()
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	footer.add_child(_feedback_lbl)

	var close_b := RetroTownTheme.make_button("离开柜台 [E / Esc]", "wood")
	close_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		close_requested.emit()
	)
	footer.add_child(close_b)


func open_for_shop(shop_key: String) -> void:
	if _title_lbl:
		_title_lbl.text = "【供销社批发部 · 进货补给】" if shop_key == "coop" else "【便民副食百货 · 批零专柜】"
	if _feedback_lbl:
		_feedback_lbl.text = "挑些时鲜瓜果装进竹筐，再到街边按 [R] 铺毯摆摊。"
	refresh()


func refresh() -> void:
	if _list_box == null:
		return
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()

	_cash_lbl.text = "现有本金：¥%d" % GameSession.cash
	_list_box.add_child(_build_rumor_chalkboard())

	var world_cfg := DataRegistry.get_world_config()
	var catalog_raw: Variant = world_cfg.get("wholesale_catalog", [])
	if catalog_raw is Array:
		for raw_id in catalog_raw:
			var item_id := str(raw_id)
			var info := DataRegistry.get_item(item_id)
			if info.is_empty():
				continue
			_list_box.add_child(_build_wholesale_row(item_id, info))

	var shop_raw: Variant = world_cfg.get("shop_catalog", [])
	if shop_raw is Array and not (shop_raw as Array).is_empty():
		var s_lbl := Label.new()
		s_lbl.text = "菜籽果苗与农肥"
		s_lbl.add_theme_color_override("font_color", RetroTownTheme.COOP_GREEN)
		s_lbl.add_theme_font_size_override("font_size", 14)
		_list_box.add_child(s_lbl)
		for raw_sid in shop_raw:
			var sid := str(raw_sid)
			var sinfo := DataRegistry.get_item(sid)
			if not sinfo.is_empty():
				_list_box.add_child(_build_shop_catalog_row(sid, sinfo))

	var goods_raw: Variant = world_cfg.get("goods_catalog", [])
	if goods_raw is Array and not (goods_raw as Array).is_empty():
		var g_lbl := Label.new()
		g_lbl.text = "日常补给与礼品"
		g_lbl.add_theme_color_override("font_color", RetroTownTheme.COOP_GREEN)
		g_lbl.add_theme_font_size_override("font_size", 14)
		_list_box.add_child(g_lbl)
		for raw_gid in goods_raw:
			var gid := str(raw_gid)
			var ginfo := DataRegistry.get_item(gid)
			if not ginfo.is_empty():
				_list_box.add_child(_build_goods_row(gid, ginfo))

	var upgrades_raw: Variant = world_cfg.get("upgrades", [])
	if upgrades_raw is Array and not (upgrades_raw as Array).is_empty():
		var sec_lbl := Label.new()
		sec_lbl.text = "装备升级"
		sec_lbl.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
		sec_lbl.add_theme_font_size_override("font_size", 14)
		_list_box.add_child(sec_lbl)
		for u in upgrades_raw:
			if u is Dictionary:
				_list_box.add_child(_build_upgrade_row(u as Dictionary))

	_center_in_viewport()


func _build_rumor_chalkboard() -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.24, 0.19, 0.96)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.55, 0.40, 0.24, 1.0)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var rumor := GameSession.get_current_rumor()
	var weather_zh := "小雨" if GameSession.is_rainy_today() else "晴朗"
	var head := Label.new()
	head.text = "今日行情小黑板 · 第%d天 (%s) · %s" % [GameSession.clock.day, weather_zh, str(rumor.get("title", "街市平稳"))]
	head.add_theme_color_override("font_color", Color(0.99, 0.91, 0.62, 1.0))
	head.add_theme_font_size_override("font_size", 14)
	vbox.add_child(head)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = str(rumor.get("hint", "各条街坊客流平稳，勤快出摊就有进账。"))
	body.add_theme_color_override("font_color", Color(0.93, 0.96, 0.91, 1.0))
	body.add_theme_font_size_override("font_size", 12)
	vbox.add_child(body)

	if GameSession.bill.status == "pending":
		var rem_days := maxi(0, GameSession.bill.due_day - GameSession.clock.day)
		var bill_lbl := Label.new()
		bill_lbl.text = "家用账单：第%d天结清老陈药费 ¥%d（还剩 %d 天）" % [GameSession.bill.due_day, GameSession.bill.amount, rem_days]
		bill_lbl.add_theme_color_override("font_color", Color(0.98, 0.72, 0.56, 1.0))
		bill_lbl.add_theme_font_size_override("font_size", 12)
		vbox.add_child(bill_lbl)
	return card


func _build_shop_catalog_row(item_id: String, info: Dictionary) -> PanelContainer:
	var buy_p := int(info.get("buy_price", 6))
	var in_bag := GameSession.inventory.count_item(item_id)
	var crop_id := str(info.get("crop_id", ""))
	var tag_txt := "加快成熟+增产"
	if not crop_id.is_empty():
		var cinfo := DataRegistry.get_crop(crop_id)
		var gdays := int(cinfo.get("growth_days", 1))
		tag_txt = "约%d天成熟" % gdays

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(30.0, 30.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = _get_item_icon(item_id)
	hbox.add_child(ico)

	var name_lbl := Label.new()
	name_lbl.text = str(info.get("name", item_id))
	name_lbl.custom_minimum_size = Vector2(128, 0)
	name_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	name_lbl.add_theme_font_size_override("font_size", 14)
	hbox.add_child(name_lbl)

	var price_lbl := Label.new()
	price_lbl.text = "¥%d · %s · 已有 %d" % [buy_p, tag_txt, in_bag]
	price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	price_lbl.add_theme_font_size_override("font_size", 13)
	hbox.add_child(price_lbl)

	var b1 := RetroTownTheme.make_button("购买 +1 (¥%d)" % buy_p, "green")
	b1.pressed.connect(func() -> void: _buy_wholesale(item_id, 1))
	hbox.add_child(b1)
	return card


func _build_goods_row(item_id: String, info: Dictionary) -> PanelContainer:
	var buy_p := int(info.get("buy_price", 6))
	var in_bag := GameSession.inventory.count_item(item_id)
	var restore_amt := int(round(float(info.get("restore_stamina", 0.0))))
	var tag_txt := "体力+%d · 在筐点击食用" % restore_amt if restore_amt > 0 else "送给女儿的礼物"

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(30.0, 30.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = _get_item_icon(item_id)
	hbox.add_child(ico)

	var name_lbl := Label.new()
	name_lbl.text = str(info.get("name", item_id))
	name_lbl.custom_minimum_size = Vector2(128, 0)
	name_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	name_lbl.add_theme_font_size_override("font_size", 14)
	hbox.add_child(name_lbl)

	var price_lbl := Label.new()
	price_lbl.text = "¥%d · %s · 已有 %d" % [buy_p, tag_txt, in_bag]
	price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	price_lbl.add_theme_font_size_override("font_size", 13)
	hbox.add_child(price_lbl)

	var b1 := RetroTownTheme.make_button("购买 ¥%d" % buy_p, "wood")
	b1.pressed.connect(func() -> void: _buy_wholesale(item_id, 1))
	hbox.add_child(b1)
	return card


func _build_wholesale_row(item_id: String, info: Dictionary) -> PanelContainer:
	var buy_p := int(info.get("buy_price", 10))
	var sell_p := int(info.get("base_sell_price", 12))
	var in_bag := GameSession.inventory.count_item(item_id)
	var sz := GameSession.get_item_stall_size(item_id)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(30.0, 30.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = _get_item_icon(item_id)
	hbox.add_child(ico)

	var name_lbl := Label.new()
	name_lbl.text = "%s (%d×%d)" % [str(info.get("name", item_id)), sz.x, sz.y]
	name_lbl.custom_minimum_size = Vector2(128, 0)
	name_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	name_lbl.add_theme_font_size_override("font_size", 14)
	hbox.add_child(name_lbl)

	var price_lbl := Label.new()
	price_lbl.text = "进价 ¥%d · 参卖 ¥%d · 已有 %d" % [buy_p, sell_p, in_bag]
	price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	price_lbl.add_theme_font_size_override("font_size", 13)
	hbox.add_child(price_lbl)

	var b1 := RetroTownTheme.make_button("进货 +1 (¥%d)" % buy_p, "wood")
	b1.pressed.connect(func() -> void: _buy_wholesale(item_id, 1))
	hbox.add_child(b1)

	var b3 := RetroTownTheme.make_button("进货 +3 (¥%d)" % (buy_p * 3), "red")
	b3.pressed.connect(func() -> void: _buy_wholesale(item_id, 3))
	hbox.add_child(b3)
	return card


func _build_upgrade_row(up: Dictionary) -> PanelContainer:
	var uid := str(up.get("id", ""))
	var uname := str(up.get("name", uid))
	var price := int(up.get("price", 0))
	var desc := str(up.get("description", ""))
	var owned := bool(GameSession.owned_upgrades.get(uid, false))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 2)
	hbox.add_child(info_col)

	var title_lbl := Label.new()
	title_lbl.text = "%s · ¥%d" % [uname, price]
	title_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	title_lbl.add_theme_font_size_override("font_size", 14)
	info_col.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc
	desc_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	info_col.add_child(desc_lbl)

	var btn := RetroTownTheme.make_button("已拥有" if owned else "升级 (¥%d)" % price, "green" if not owned else "wood")
	btn.disabled = owned
	btn.pressed.connect(func() -> void: _buy_upgrade(uid))
	hbox.add_child(btn)
	return card


func _buy_wholesale(item_id: String, qty: int) -> void:
	var res := GameSession.buy_shop_item(item_id, qty)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("coin", -5.0)
		_feedback_lbl.text = "进货成功：%s ×%d，花费 ¥%d" % [str(res.get("name", item_id)), qty, int(res.get("cost", 0))]
	else:
		AudioManager.play_sfx("ui_click", -6.0)
		_feedback_lbl.text = "进货失败：%s" % str(res.get("reason", ""))
	refresh()


func _buy_upgrade(upgrade_id: String) -> void:
	var res := GameSession.buy_upgrade(upgrade_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("coin", -5.0)
		_feedback_lbl.text = "升级成功：已购置【%s】！" % str(res.get("name", upgrade_id))
	else:
		AudioManager.play_sfx("ui_click", -6.0)
		_feedback_lbl.text = "升级失败：%s" % str(res.get("reason", ""))
	refresh()


func _get_item_icon(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D
	var info := DataRegistry.get_item(item_id)
	var tex := DataRegistry.load_texture(str(info.get("icon", "")))
	if tex != null:
		_icon_cache[item_id] = tex
	return tex


func _center_in_viewport() -> void:
	reset_size()
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp_size = get_viewport().get_visible_rect().size
	position = Vector2(
		maxf(12.0, (vp_size.x - size.x) * 0.5),
		maxf(12.0, (vp_size.y - size.y) * 0.5)
	)
