class_name TownLayoutStore
extends RefCounted
## Permanent delta persistence and unified node spawner for custom town building & prop layouts.
## Saves modifications/deletions/additions into res://data/town_layout_overrides.json (when writable)
## with user:// fallback, and applies overrides unconditionally at world build time in all builds.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")

const RES_OVERRIDE_PATH := "res://data/town_layout_overrides.json"
const USER_FALLBACK_PATH := "user://town_layout_overrides.json"

const BLDG_LABELS := {
	"coop": "供销社",
	"grocery": "副食店",
	"dept_arcade": "百货大楼",
	"noodle_shop": "老面馆",
	"barber_photo": "理发照相",
	"lottery": "彩票亭",
	"clinic": "卫生院",
	"post_office": "邮政所",
	"school": "中心小学",
	"town_gov": "镇政府",
	"bus_station": "汽车站",
	"factory_gate": "纺织厂",
	"courtyard_house": "江南民居",
	"apartment_stucco": "白墙住宅",
	"apartment_brick": "红砖宿舍",
}

const PROP_LABELS := {
	"wooden_bench": "木长椅",
	"flower_planter": "石花坛",
	"cargo_crates": "木货箱",
	"willow_tree": "垂柳",
	"osmanthus_tree": "桂花树",
	"street_lamp": "铸铁街灯",
	"stone_bollard": "青石柱",
	"mailbox": "绿邮筒",
	"trash_bin": "果皮箱",
	"utility_pole": "电线杆",
	"notice_board": "宣传栏",
	"phone_booth": "电话亭",
	"newsstand": "报刊亭",
	"fire_hydrant": "消防栓",
	"stone_lantern": "石灯笼",
	"water_pump": "压水井",
	"ceramic_jar": "大水缸",
	"bamboo_drying_rack": "竹晒架",
}


static func get_read_path(custom_path: String = "") -> String:
	if not custom_path.is_empty():
		return custom_path if FileAccess.file_exists(custom_path) else ""
	if FileAccess.file_exists(RES_OVERRIDE_PATH):
		return RES_OVERRIDE_PATH
	var abs_res := ProjectSettings.globalize_path(RES_OVERRIDE_PATH)
	if FileAccess.file_exists(abs_res):
		return abs_res
	if FileAccess.file_exists(USER_FALLBACK_PATH):
		return USER_FALLBACK_PATH
	return ""


static func load_overrides(custom_path: String = "") -> Dictionary:
	var path := get_read_path(custom_path)
	if path.is_empty():
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func clear_overrides(custom_path: String = "") -> bool:
	var removed_any := false
	var candidates: Array[String] = []
	if not custom_path.is_empty():
		candidates.append(custom_path)
	else:
		candidates.append(ProjectSettings.globalize_path(RES_OVERRIDE_PATH))
		candidates.append(ProjectSettings.globalize_path(USER_FALLBACK_PATH))
	for p in candidates:
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(p) == OK:
				removed_any = true
	return removed_any


static func save_from_world(buildings_container: Node2D, props_container: Node2D, custom_path: String = "") -> Dictionary:
	var default_bldgs := {}
	for b in TownLayoutData.get_buildings():
		default_bldgs[str(b["id"])] = b

	var default_props := {}
	var prop_specs := TownLayoutData.get_scattered_props()
	for idx in range(prop_specs.size()):
		var ps := prop_specs[idx]
		var pname := "Prop_%s_%d" % [str(ps.get("type", "")), idx]
		default_props[pname] = ps

	var b_modified := {}
	var b_deleted: Array[String] = []
	var b_added: Array[Dictionary] = []

	var seen_bldgs := {}
	if buildings_container:
		for ch in buildings_container.get_children():
			if not (ch is Node2D):
				continue
			var n := ch as Node2D
			var nm := str(n.name)
			seen_bldgs[nm] = true
			var tw := float(n.get_meta("dev_target_w", 280.0))
			if default_bldgs.has(nm):
				var db: Dictionary = default_bldgs[nm]
				var dpos: Vector2 = db["pos"]
				var dw := float(db.get("target_w", 280.0))
				if n.position.distance_to(dpos) > 0.5 or absf(tw - dw) > 0.5:
					b_modified[nm] = {
						"x": snappedf(n.position.x, 0.1),
						"y": snappedf(n.position.y, 0.1),
						"w": snappedf(tw, 0.1),
					}
			else:
				b_added.append({
					"id": nm,
					"tex_key": str(n.get_meta("dev_bldg_style", "courtyard_house")),
					"label": str(n.get_meta("dev_label", BLDG_LABELS.get(str(n.get_meta("dev_bldg_style", "courtyard_house")), nm))),
					"category": str(n.get_meta("dev_category", "home")),
					"interact_id": str(n.get_meta("dev_interact_id", "")),
					"x": snappedf(n.position.x, 0.1),
					"y": snappedf(n.position.y, 0.1),
					"w": snappedf(tw, 0.1),
				})
	for db_id in default_bldgs.keys():
		if not seen_bldgs.has(str(db_id)):
			b_deleted.append(str(db_id))

	var p_modified := {}
	var p_deleted: Array[String] = []
	var p_added: Array[Dictionary] = []

	var seen_props := {}
	if props_container:
		for ch in props_container.get_children():
			if not (ch is Node2D):
				continue
			var n := ch as Node2D
			var nm := str(n.name)
			seen_props[nm] = true
			var tw := float(n.get_meta("dev_target_w", 64.0))
			if default_props.has(nm):
				var dp: Dictionary = default_props[nm]
				var dpos: Vector2 = dp["pos"]
				var dw := float(dp.get("target_w", 64.0))
				if n.position.distance_to(dpos) > 0.5 or absf(tw - dw) > 0.5:
					p_modified[nm] = {
						"x": snappedf(n.position.x, 0.1),
						"y": snappedf(n.position.y, 0.1),
						"w": snappedf(tw, 0.1),
					}
			else:
				p_added.append({
					"id": nm,
					"type": str(n.get_meta("dev_prop_type", "wooden_bench")),
					"x": snappedf(n.position.x, 0.1),
					"y": snappedf(n.position.y, 0.1),
					"w": snappedf(tw, 0.1),
				})
	for dp_name in default_props.keys():
		if not seen_props.has(str(dp_name)):
			p_deleted.append(str(dp_name))

	var payload := {
		"version": 2,
		"buildings": {
			"modified": b_modified,
			"deleted": b_deleted,
			"added": b_added,
		},
		"props": {
			"modified": p_modified,
			"deleted": p_deleted,
			"added": p_added,
		},
	}

	var target_path := custom_path
	if target_path.is_empty():
		target_path = ProjectSettings.globalize_path(RES_OVERRIDE_PATH)
	var parent_dir := target_path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var file := FileAccess.open(target_path, FileAccess.WRITE)
	if file == null and custom_path.is_empty():
		target_path = USER_FALLBACK_PATH
		file = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "path": target_path, "summary": {}}

	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	return {
		"ok": true,
		"path": target_path,
		"summary": {
			"b_modified": b_modified.size(),
			"b_deleted": b_deleted.size(),
			"b_added": b_added.size(),
			"p_modified": p_modified.size(),
			"p_deleted": p_deleted.size(),
			"p_added": p_added.size(),
		},
	}


static func spawn_building_node(spec: Dictionary, tex: Texture2D) -> StaticBody2D:
	var tex_key := str(spec.get("tex_key", "courtyard_house"))
	var target_w := float(spec.get("target_w", TownLayoutData.DEFAULT_WEIGHTS.get(tex_key, 280.0)))
	var sc := target_w / maxf(1.0, float(tex.get_width()))
	var vis_h := float(tex.get_height()) * sc
	var pos: Vector2 = spec["pos"]

	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.name = str(spec["id"])
	body.position = pos
	body.set_meta("dev_bldg_style", tex_key)
	body.set_meta("dev_target_w", target_w)
	body.set_meta("dev_label", str(spec.get("label", BLDG_LABELS.get(tex_key, tex_key))))
	body.set_meta("dev_category", str(spec.get("category", "home")))
	body.set_meta("dev_interact_id", str(spec.get("interact_id", "")))
	body.add_to_group("cast_shadow")
	body.set_meta("shadow_scale", Vector2(clampf(target_w / 100.0, 2.2, 5.2), 1.6))
	body.set_meta("shadow_offset", Vector2(0.0, 2.0))

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.scale = Vector2(sc, sc)
	spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	body.add_child(spr)

	var col := CollisionShape2D.new()
	var rect_sh := RectangleShape2D.new()
	var col_h := clampf(vis_h * 0.34, 72.0, 140.0)
	rect_sh.size = Vector2(maxf(40.0, target_w - 10.0), col_h)
	col.shape = rect_sh
	col.position = Vector2(0.0, -col_h * 0.5 - 4.0)
	body.add_child(col)

	var interact_id := str(spec.get("interact_id", ""))
	if not interact_id.is_empty():
		body.add_to_group("shop_glow_anchor")
		body.set_meta("glow_pos", Vector2(0.0, -vis_h * 0.25))
		body.set_meta("glow_scale", Vector2(clampf(target_w / 120.0, 2.0, 3.8), 1.8))

		var area := Area2D.new()
		area.name = "InteractArea"
		area.position = Vector2(0.0, 20.0)
		area.add_to_group("interact_trigger")
		area.set_meta("interact_id", interact_id)
		area.set_meta("interact_title", str(spec.get("label", interact_id)))
		var acol := CollisionShape2D.new()
		var acirc := CircleShape2D.new()
		acirc.radius = 68.0
		acol.shape = acirc
		area.add_child(acol)
		body.add_child(area)

	return body


static func spawn_prop_node(p_spec: Dictionary, prop_name: String, p_tex: Texture2D) -> Node2D:
	var p_type := str(p_spec.get("type", "wooden_bench"))
	var p_tw := float(p_spec.get("target_w", 64.0))
	var p_sc := p_tw / maxf(1.0, float(p_tex.get_width()))
	var p_vh := float(p_tex.get_height()) * p_sc
	var is_solid := bool(p_spec.get("solid", true))

	var node: Node2D = StaticBody2D.new() if is_solid else Node2D.new()
	if node is StaticBody2D:
		(node as StaticBody2D).collision_layer = 1
		(node as StaticBody2D).collision_mask = 0
	node.name = prop_name
	node.position = p_spec["pos"]
	node.set_meta("dev_prop_type", p_type)
	node.set_meta("dev_target_w", p_tw)
	node.add_to_group("cast_shadow")
	node.set_meta("shadow_scale", p_spec.get("shadow_scale", Vector2(1.0, 0.6)))
	node.set_meta("shadow_offset", Vector2(0.0, 2.0))

	if bool(p_spec.get("is_lamp", false)):
		node.add_to_group("shop_glow_anchor")
		var glow_x := 0.0 if p_type == "stone_lantern" else 14.0
		var glow_y := -p_vh * (0.70 if p_type == "stone_lantern" else 0.78)
		node.set_meta("glow_pos", Vector2(glow_x, glow_y))
		node.set_meta("glow_scale", Vector2(1.6, 1.3) if p_type == "stone_lantern" else Vector2(2.0, 1.6))

	var pspr := Sprite2D.new()
	pspr.texture = p_tex
	pspr.scale = Vector2(p_sc, p_sc)
	pspr.offset = Vector2(0.0, -float(p_tex.get_height()) * 0.5 + 4.0)
	node.add_child(pspr)

	if is_solid:
		var pcol := CollisionShape2D.new()
		var col_sz: Vector2 = p_spec.get("col_size", Vector2(12.0, 12.0))
		if str(p_spec.get("col_type", "circle")) == "circle":
			var csh := CircleShape2D.new()
			csh.radius = col_sz.x
			pcol.shape = csh
			pcol.position = Vector2(0.0, -4.0)
		else:
			var rsh := RectangleShape2D.new()
			rsh.size = col_sz
			pcol.shape = rsh
			pcol.position = Vector2(0.0, -col_sz.y * 0.4)
		node.add_child(pcol)

	return node


static func resize_node_width(node: Node2D, new_w: float) -> void:
	if node == null or new_w <= 0.0:
		return
	var clean_w := clampf(new_w, 24.0, 960.0)
	var spr: Sprite2D = null
	for ch in node.get_children():
		if ch is Sprite2D and (ch as Sprite2D).texture != null:
			spr = ch as Sprite2D
			break
	if spr != null and spr.texture != null:
		var sc := clean_w / maxf(1.0, float(spr.texture.get_width()))
		spr.scale = Vector2(sc, sc)
		node.set_meta("dev_target_w", clean_w)
		if node.has_meta("dev_bldg_style"):
			var vis_h := float(spr.texture.get_height()) * sc
			for ch in node.get_children():
				if ch is CollisionShape2D and (ch as CollisionShape2D).shape is RectangleShape2D:
					var rsh := (ch as CollisionShape2D).shape as RectangleShape2D
					var col_h := clampf(vis_h * 0.34, 72.0, 140.0)
					rsh.size = Vector2(maxf(40.0, clean_w - 10.0), col_h)
					(ch as CollisionShape2D).position = Vector2(0.0, -col_h * 0.5 - 4.0)
					break


static func apply_to_world(buildings_container: Node2D, props_container: Node2D, tex_cache: Dictionary, prop_cache: Dictionary, custom_path: String = "") -> Dictionary:
	var data := load_overrides(custom_path)
	if data.is_empty():
		return {"applied": false}

	var b_cfg: Dictionary = data.get("buildings", {}) as Dictionary if data.get("buildings") is Dictionary else {}
	var p_cfg: Dictionary = data.get("props", {}) as Dictionary if data.get("props") is Dictionary else {}

	if buildings_container != null:
		for del_id in (b_cfg.get("deleted", []) as Array):
			var dn := buildings_container.get_node_or_null(str(del_id))
			if dn != null:
				buildings_container.remove_child(dn)
				dn.queue_free()

		var b_mod: Dictionary = b_cfg.get("modified", {}) as Dictionary if b_cfg.get("modified") is Dictionary else {}
		for bid in b_mod.keys():
			var bn := buildings_container.get_node_or_null(str(bid)) as Node2D
			if bn == null or not (b_mod[bid] is Dictionary):
				continue
			var entry := b_mod[bid] as Dictionary
			bn.position = Vector2(float(entry.get("x", bn.position.x)), float(entry.get("y", bn.position.y)))
			var new_w := float(entry.get("w", 0.0))
			if new_w > 0.0:
				resize_node_width(bn, new_w)

		for add_raw in (b_cfg.get("added", []) as Array):
			if not (add_raw is Dictionary):
				continue
			var ad := add_raw as Dictionary
			var style := str(ad.get("tex_key", ad.get("style", "courtyard_house")))
			var tex: Texture2D = tex_cache.get(style, tex_cache.get("grocery", null))
			if tex == null:
				continue
			var spec := {
				"id": str(ad.get("id", "DevBldg_Added")),
				"tex_key": style,
				"label": str(ad.get("label", BLDG_LABELS.get(style, style))),
				"category": str(ad.get("category", "home")),
				"interact_id": str(ad.get("interact_id", "")),
				"pos": Vector2(float(ad.get("x", TownLayoutData.PLAYER_START_POS.x)), float(ad.get("y", TownLayoutData.PLAYER_START_POS.y - 62.0))),
				"target_w": float(ad.get("w", TownLayoutData.DEFAULT_WEIGHTS.get(style, 280.0))),
			}
			var bn := spawn_building_node(spec, tex)
			buildings_container.add_child(bn)

	if props_container != null:
		for del_id in (p_cfg.get("deleted", []) as Array):
			var dn := props_container.get_node_or_null(str(del_id))
			if dn != null:
				props_container.remove_child(dn)
				dn.queue_free()

		var p_mod: Dictionary = p_cfg.get("modified", {}) as Dictionary if p_cfg.get("modified") is Dictionary else {}
		for pid in p_mod.keys():
			var pn := props_container.get_node_or_null(str(pid)) as Node2D
			if pn == null or not (p_mod[pid] is Dictionary):
				continue
			var entry := p_mod[pid] as Dictionary
			pn.position = Vector2(float(entry.get("x", pn.position.x)), float(entry.get("y", pn.position.y)))
			var new_w := float(entry.get("w", 0.0))
			if new_w > 0.0:
				resize_node_width(pn, new_w)

		for add_raw in (p_cfg.get("added", []) as Array):
			if not (add_raw is Dictionary):
				continue
			var ad := add_raw as Dictionary
			var ptype := str(ad.get("type", "wooden_bench"))
			var ptex: Texture2D = prop_cache.get(ptype, null)
			if ptex == null:
				continue
			var pspec := TownLayoutData._prop_spec(ptype, Vector2(float(ad.get("x", TownLayoutData.PLAYER_START_POS.x)), float(ad.get("y", TownLayoutData.PLAYER_START_POS.y))))
			var custom_w := float(ad.get("w", 0.0))
			if custom_w > 0.0:
				pspec["target_w"] = custom_w
			var pn := spawn_prop_node(pspec, str(ad.get("id", "DevProp_Added")), ptex)
			props_container.add_child(pn)

	return {"applied": true}
