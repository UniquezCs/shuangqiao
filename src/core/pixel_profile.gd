class_name PixelProfile
extends RefCounted
## Declarative pixel profile loader for GDScript runtime & E2E verification gates.

const ACTIVE_PATH := "res://data/pixel_profiles/active.json"
const PROFILES_DIR := "res://data/pixel_profiles"

const _OUTLINED_PREFIXES: PackedStringArray = [
	"player/",
	"npcs/",
	"items/",
	"farm/",
	"brick_yard/",
	"yard/",
	"house/",
	"mountain/",
	"town/",
	"portraits/",
]


static func _read_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var txt := FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func get_active_profile_id() -> String:
	var cfg := _read_json_dict(ACTIVE_PATH)
	var pid := str(cfg.get("active_profile", ""))
	return pid if not pid.is_empty() else "scheme_a_64"


static func load_by_id(profile_id: String) -> Dictionary:
	var ppath := "%s/%s.json" % [PROFILES_DIR, profile_id]
	var profile := _read_json_dict(ppath)
	if profile.is_empty():
		return {}
	var pal_meta := profile.get("palette", {}) as Dictionary
	var pal_rel := str(pal_meta.get("file", ""))
	if not pal_rel.is_empty():
		var pal_path := pal_rel if pal_rel.begins_with("res://") else ("res://" + pal_rel)
		profile["_palette_cfg"] = _read_json_dict(pal_path)
	else:
		profile["_palette_cfg"] = {}
	return profile


static func load_active() -> Dictionary:
	return load_by_id(get_active_profile_id())


static func get_node_scale(profile: Dictionary, key: String) -> Vector2:
	var scales := profile.get("node_scales", {}) as Dictionary
	var raw: Variant = scales.get(key, [1.0, 1.0])
	if raw is Array and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return Vector2.ONE


static func get_camera_zoom(profile: Dictionary) -> Vector2:
	var cam := profile.get("camera", {}) as Dictionary
	var raw: Variant = cam.get("zoom", [1.0, 1.0])
	if raw is Array and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return Vector2.ONE


static func get_actor_cell_art(profile: Dictionary) -> int:
	var ch := profile.get("character", {}) as Dictionary
	return int(ch.get("cell_art", 64))


static func get_export_block(profile: Dictionary, rel_path: String) -> int:
	var blocks := profile.get("export_blocks", {}) as Dictionary
	var parts := rel_path.split("/")
	if parts.size() >= 2:
		var sub2 := "%s/%s" % [parts[0], parts[1]]
		if blocks.has(sub2):
			return int(blocks[sub2])
	if parts.size() >= 1 and blocks.has(parts[0]):
		return int(blocks[parts[0]])
	return 1


static func get_subset_limit(profile: Dictionary, rel_path: String) -> int:
	var pal_cfg := profile.get("_palette_cfg", {}) as Dictionary
	var pal_meta := profile.get("palette", {}) as Dictionary
	var limits: Dictionary = pal_cfg.get("subset_limits", {}) as Dictionary
	if limits.is_empty():
		limits = pal_meta.get("subset_limits", {}) as Dictionary
	var tool_paths := {}
	for p_v: Variant in (pal_cfg.get("character_tool_paths", []) as Array):
		tool_paths[str(p_v)] = true
	var small_props := {}
	for sp_v: Variant in (pal_cfg.get("small_prop_paths", []) as Array):
		small_props[str(sp_v)] = true

	if tool_paths.has(rel_path):
		return int(limits.get("character_tool", 32))
	if rel_path.begins_with("player/") or rel_path.begins_with("npcs/"):
		return int(limits.get("character_base", 24))
	if rel_path.begins_with("items/") or rel_path.begins_with("farm/") or small_props.has(rel_path):
		return int(limits.get("small_item_crop", 12))
	return int(limits.get("structure_tile_ui", 32))


static func get_outline_bucket(rel_path: String) -> String:
	if rel_path.begins_with("player/") or rel_path.begins_with("npcs/"):
		return "actors"
	if rel_path.begins_with("portraits/"):
		return "portraits"
	if rel_path.begins_with("items/") or rel_path.begins_with("farm/"):
		return "items_crops"
	if rel_path.begins_with("brick_yard/") or rel_path.begins_with("yard/") or rel_path.begins_with("house/") or rel_path.begins_with("mountain/") or rel_path.begins_with("town/"):
		return "world_objects"
	return ""


static func is_outlined_asset(profile: Dictionary, rel_path: String) -> bool:
	var pal_cfg := profile.get("_palette_cfg", {}) as Dictionary
	for ex_v: Variant in (pal_cfg.get("outline_exempt_paths", []) as Array):
		if str(ex_v) == rel_path:
			return false
	if rel_path.begins_with("town/tiles/") or rel_path.begins_with("maps/tiles/"):
		return false
	var matched := false
	for pfx: String in _OUTLINED_PREFIXES:
		if rel_path.begins_with(pfx):
			matched = true
			break
	if not matched:
		return false
	var outline_cfg := profile.get("outline", {}) as Dictionary
	var by_cat := outline_cfg.get("rules_by_category", {}) as Dictionary
	var bucket := get_outline_bucket(rel_path)
	if not bucket.is_empty() and by_cat.has(bucket):
		var rule := by_cat[bucket] as Dictionary
		return bool(rule.get("enabled", true))
	return true


static func get_outline_luma_max(profile: Dictionary, rel_path: String) -> float:
	var outline_cfg := profile.get("outline", {}) as Dictionary
	var by_cat := outline_cfg.get("rules_by_category", {}) as Dictionary
	var bucket := get_outline_bucket(rel_path)
	if not bucket.is_empty() and by_cat.has(bucket):
		var rule := by_cat[bucket] as Dictionary
		return float(rule.get("luma_max", 45.0))
	return 45.0


static func _hex_to_rgb_vec(hx: String) -> Vector3i:
	var clean := hx.strip_edges().trim_prefix("#")
	if clean.length() != 6:
		return Vector3i(-1, -1, -1)
	var r := clean.substr(0, 2).hex_to_int()
	var g := clean.substr(2, 2).hex_to_int()
	var b := clean.substr(4, 2).hex_to_int()
	return Vector3i(r, g, b)


static func get_outline_skip_rgbs(profile: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var outline_cfg := profile.get("outline", {}) as Dictionary
	var skips: Variant = outline_cfg.get("skip_hexes", [])
	if skips is Array:
		for s_v: Variant in (skips as Array):
			var v := _hex_to_rgb_vec(str(s_v))
			if v.x >= 0:
				out.append(v)
	return out
