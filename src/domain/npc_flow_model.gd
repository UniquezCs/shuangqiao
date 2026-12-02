extends RefCounted
## Lightweight customer spawning & decision evaluator driven by town population archetypes.


func pick_customer_archetype(customers: Array[Dictionary], rng: RandomNumberGenerator = null) -> Dictionary:
	if customers.is_empty():
		return {}
	var total_w := 0
	for c in customers:
		total_w += maxi(1, int(c.get("spawn_weight", 1)))
	var roll := rng.randi_range(1, total_w) if rng != null else randi_range(1, total_w)
	var acc := 0
	for c in customers:
		acc += maxi(1, int(c.get("spawn_weight", 1)))
		if roll <= acc:
			return c
	return customers[0]


func evaluate_stall_offer(
	archetype: Dictionary,
	stocked_entries: Array[Dictionary],
	item_lookup: Callable,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	## Evaluates stocked items against customer preferences, budget, and price tolerance.
	if stocked_entries.is_empty():
		return {"decision": "empty"}

	var prefs: Array = archetype.get("preferred_items", [])
	var budget := float(archetype.get("budget_max", 20))
	var tol := float(archetype.get("price_tolerance", 1.15))

	var preferred_candidates: Array[Dictionary] = []
	var general_candidates: Array[Dictionary] = []

	for entry in stocked_entries:
		var item_id := str(entry.get("item_id", ""))
		var price := float(entry.get("unit_price", 1))
		var base_price := 10.0
		if item_lookup.is_valid():
			var info: Variant = item_lookup.call(item_id)
			if info is Dictionary:
				base_price = maxf(1.0, float((info as Dictionary).get("base_sell_price", 10)))
		var ratio := price / base_price
		if price <= budget and ratio <= tol:
			if prefs.has(item_id):
				preferred_candidates.append(entry)
			else:
				general_candidates.append(entry)

	if not preferred_candidates.is_empty():
		var idx := (rng.randi_range(0, preferred_candidates.size() - 1) if rng != null else randi_range(0, preferred_candidates.size() - 1))
		return {"decision": "buy", "entry": preferred_candidates[idx]}

	if not general_candidates.is_empty():
		var chance := rng.randf() if rng != null else randf()
		if chance <= 0.65:
			var idx := (rng.randi_range(0, general_candidates.size() - 1) if rng != null else randi_range(0, general_candidates.size() - 1))
			return {"decision": "buy", "entry": general_candidates[idx]}

	return {"decision": "expensive", "entry": stocked_entries[0]}
