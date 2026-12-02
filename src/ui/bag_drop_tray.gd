class_name BagDropTray
extends ScrollContainer
## Drop target wrapping the backpack drag cards so placed stall items can be dragged back to backpack.

signal item_dropped_back(uid: int)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("source", "")) == "stall_grid"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var uid := int((data as Dictionary).get("uid", -1))
	if uid > 0 and GameSession.return_stall_placement_to_inventory(uid):
		item_dropped_back.emit(uid)
