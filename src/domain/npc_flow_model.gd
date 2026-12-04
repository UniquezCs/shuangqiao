extends RefCounted
## Lightweight customer spawning, stall evaluation, and trade offer builder driven by town population archetypes.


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


func desire_bonus_for_stock(stocked_entries: Array[Dictionary], preferred_items: Variant = []) -> float:
	## Computes a modest stock-appeal bonus (0..28) based on item variety and preferred-item matches.
	if stocked_entries.is_empty():
		return 0.0
	var pref_set: Dictionary = {}
	if preferred_items is Array or preferred_items is PackedStringArray:
		for p in preferred_items:
			pref_set[str(p)] = true
	var distinct_ids: Dictionary = {}
	var pref_hits := 0
	for entry in stocked_entries:
		var item_id := str(entry.get("item_id", ""))
		if item_id.is_empty() or distinct_ids.has(item_id):
			continue
		distinct_ids[item_id] = true
		if pref_set.has(item_id):
			pref_hits += 1
	var variety_bonus := minf(12.0, float(distinct_ids.size()) * 3.0)
	var pref_bonus := minf(16.0, float(pref_hits) * 8.0)
	return variety_bonus + pref_bonus


func build_stall_trade_offer(
	archetype: Dictionary,
	stocked_entries: Array[Dictionary],
	item_lookup: Callable,
	rng: RandomNumberGenerator = null,
	force_haggle: bool = false,
	prefer_item: String = "",
	price_mult: float = 1.0,
	zone_id: String = "street"
) -> Dictionary:
	## Selects an item on the blanket stall and builds a concrete customer trade/haggle offer with placement uid.
	if stocked_entries.is_empty():
		return {}

	var chosen: Dictionary = {}
	if not prefer_item.is_empty():
		for entry in stocked_entries:
			if str(entry.get("item_id", "")) == prefer_item:
				chosen = entry
				break

	var prefs: Array = archetype.get("preferred_items", [])
	if chosen.is_empty():
		for pref in prefs:
			for entry in stocked_entries:
				if str(entry.get("item_id", "")) == str(pref):
					chosen = entry
					break
			if not chosen.is_empty():
				break

	if chosen.is_empty():
		chosen = stocked_entries[0]

	var item_id := str(chosen.get("item_id", ""))
	if item_id.is_empty():
		return {}
	var listed_price := maxi(1, int(chosen.get("unit_price", 1)))
	var info: Dictionary = {}
	if item_lookup.is_valid():
		var res: Variant = item_lookup.call(item_id)
		if res is Dictionary:
			info = res as Dictionary

	var item_name := str(info.get("name", item_id))
	var base_sell := maxi(1, int(round(float(info.get("base_sell_price", 10)) * maxf(0.5, price_mult))))
	var zone_bonus := 1.18 if (zone_id == "school" and item_id in ["apple", "banana", "grape", "pear", "peach", "persimmon", "orange", "plum", "loquat", "watermelon", "chestnut"]) else 1.0
	var arch_id := str(archetype.get("id", ""))
	var price_tol := float(archetype.get("price_tolerance", 1.15)) * zone_bonus
	var haggle_prob := float(archetype.get("haggle_chance", 0.50))
	var max_accept := int(round(float(base_sell) * 1.45 * zone_bonus))

	if not force_haggle and listed_price > max_accept:
		return {}

	var roll_haggle := rng.randf() if rng != null else randf()
	var is_haggle := force_haggle or (
		listed_price > 1 and (
			listed_price > int(round(float(base_sell) * price_tol))
			or roll_haggle < haggle_prob
		)
	)
	var offer_price := listed_price
	if is_haggle:
		var trim_roll := rng.randi_range(1, 3) if rng != null else randi_range(1, 3)
		var trim := mini(listed_price - 1, trim_roll)
		offer_price = maxi(1, listed_price - trim)

	var is_regular := (arch_id == "grandma" or arch_id == "worker") and is_haggle
	return {
		"uid": int(chosen.get("uid", -1)),
		"item_id": item_id,
		"item_name": item_name,
		"listed_price": listed_price,
		"offer_price": offer_price,
		"is_haggle": is_haggle,
		"is_regular_haggle": is_regular,
		"zone_id": zone_id,
		"qty": 1,
	}


func resolve_regular_haggle(offer: Dictionary, choice_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	## 3-choice bargaining for regular customers (hold=insist listed price, meet=accept customer trim, bonus=slight discount+goodwill).
	var listed := maxi(1, int(offer.get("listed_price", 10)))
	var trimmed := maxi(1, int(offer.get("offer_price", listed)))
	match choice_id:
		"hold":
			var roll := rng.randf() if rng != null else randf()
			if roll < 0.60:
				return {"accepted": true, "final_price": listed, "rep_delta": 0, "reply": "行吧行吧，看你货好我按原价 ¥%d 拿了！" % listed}
			return {"accepted": false, "final_price": 0, "rep_delta": 0, "reply": "一分不让那我先去前头转转~"}
		"meet":
			return {"accepted": true, "final_price": trimmed, "rep_delta": 1, "reply": "爽快！¥%d 成交，下回还照顾你摊子！" % trimmed}
		"bonus":
			var mid := maxi(1, int(floor(float(listed + trimmed) * 0.5)))
			return {"accepted": true, "final_price": mid, "rep_delta": 2, "reply": "还会多添个小头！¥%d 收好了，这孩子真讲究！" % mid}
		_:
			return {"accepted": false, "final_price": 0, "rep_delta": 0, "reply": "改天再看吧~"}
