extends Node
## Loads and caches JSON data registries (items, crops, customers, world) and art resources.

var _items: Dictionary = {}
var _item_order: Array[String] = []
var _crops: Dictionary = {}
var _stage_sprites: Dictionary = {}
var _customers: Array[Dictionary] = []
var _customer_by_id: Dictionary = {}
var _world_cfg: Dictionary = {}
var _rumors_cfg: Dictionary = {}
var _day_scripts: Dictionary = {}
var _quests_cfg: Dictionary = {}
var _tex_cache: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_items.clear()
	_item_order.clear()
	_crops.clear()
	_stage_sprites.clear()
	_customers.clear()
	_customer_by_id.clear()
	_world_cfg.clear()

	var items_data := _read_json("res://data/items.json")
	var items_list: Variant = items_data.get("items", [])
	if items_list is Array:
		for raw in items_list:
			if raw is Dictionary:
				var d := raw as Dictionary
				var id := str(d.get("id", ""))
				if not id.is_empty():
					_items[id] = d
					_item_order.append(id)

	var crops_data := _read_json("res://data/crops.json")
	var crop_map: Variant = crops_data.get("crops", {})
	if crop_map is Dictionary:
		_crops = (crop_map as Dictionary).duplicate(true)
	var stages: Variant = crops_data.get("stage_sprites", {})
	if stages is Dictionary:
		_stage_sprites = (stages as Dictionary).duplicate(true)

	var cust_data := _read_json("res://data/customers.json")
	var cust_list: Variant = cust_data.get("customers", [])
	if cust_list is Array:
		for raw in cust_list:
			if raw is Dictionary:
				var d := (raw as Dictionary).duplicate(true)
				_customers.append(d)
				var cid := str(d.get("id", ""))
				if not cid.is_empty():
					_customer_by_id[cid] = d

	_world_cfg = _read_json("res://data/world.json")
	_rumors_cfg = _read_json("res://data/rumors.json") if FileAccess.file_exists("res://data/rumors.json") else {}
	_day_scripts = _read_json("res://data/dialogues/day_scripts.json") if FileAccess.file_exists("res://data/dialogues/day_scripts.json") else {}
	_quests_cfg = _read_json("res://data/quests/phase1_quests.json") if FileAccess.file_exists("res://data/quests/phase1_quests.json") else {}


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry: missing file %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("DataRegistry: invalid JSON object in %s" % path)
	return {}


func get_item(item_id: String) -> Dictionary:
	if _items.has(item_id):
		return (_items[item_id] as Dictionary).duplicate()
	return {}


func get_all_item_ids() -> Array[String]:
	return _item_order.duplicate()


func get_crop(crop_id: String) -> Dictionary:
	if _crops.has(crop_id):
		return (_crops[crop_id] as Dictionary).duplicate()
	return {}


func get_stage_sprite(stage_key: String) -> String:
	return str(_stage_sprites.get(stage_key, ""))


func get_customers() -> Array[Dictionary]:
	return _customers.duplicate(true)


func get_customer(customer_id: String) -> Dictionary:
	if _customer_by_id.has(customer_id):
		return (_customer_by_id[customer_id] as Dictionary).duplicate(true)
	return {}


func get_world_config() -> Dictionary:
	return _world_cfg.duplicate(true)


func get_rumors_config() -> Dictionary:
	return _rumors_cfg.duplicate(true)


func get_day_scripts() -> Dictionary:
	return _day_scripts.duplicate(true)


func get_quests_config() -> Dictionary:
	return _quests_cfg.duplicate(true)


func get_portrait_path(key: String) -> String:
	var portraits: Variant = _world_cfg.get("portraits", {})
	if portraits is Dictionary and (portraits as Dictionary).has(key):
		return str((portraits as Dictionary)[key])
	if _customer_by_id.has(key):
		return str((_customer_by_id[key] as Dictionary).get("portrait", ""))
	return ""


func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var res: Variant = ResourceLoader.load(path)
	if res is Texture2D:
		_tex_cache[path] = res
		return res as Texture2D
	return null


func load_sprite_frames(path: String) -> SpriteFrames:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res: Variant = ResourceLoader.load(path)
	if res is SpriteFrames:
		return res as SpriteFrames
	return null
