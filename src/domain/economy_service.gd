extends RefCounted
## Pure economy service handling daily ledger accounting, supply shop, lottery, and upgrades.

var daily_sales_revenue: int = 0
var daily_sales_count: int = 0
var daily_begging_income: int = 0
var daily_brick_income: int = 0
var daily_brick_shifts: int = 0
var daily_buyback_income: int = 0
var daily_hunt_count: int = 0
var daily_fish_count: int = 0
var daily_shop_spent: int = 0
var daily_lottery_spent: int = 0
var daily_lottery_won: int = 0
var daily_fines: int = 0
var lifetime_revenue: int = 0
var daily_items_sold: Dictionary = {}
var lifetime_haggle_wins: int = 0
var lifetime_inspector_escapes: int = 0
var lifetime_rumor_bonus_sales: int = 0
var lifetime_brick_shifts: int = 0
var lifetime_hunt_catches: int = 0
var lifetime_fish_catches: int = 0
var best_day_profit: int = 0


func reset_daily_ledger() -> void:
	daily_sales_revenue = 0
	daily_sales_count = 0
	daily_begging_income = 0
	daily_brick_income = 0
	daily_brick_shifts = 0
	daily_buyback_income = 0
	daily_hunt_count = 0
	daily_fish_count = 0
	daily_shop_spent = 0
	daily_lottery_spent = 0
	daily_lottery_won = 0
	daily_fines = 0
	daily_items_sold.clear()


func record_sale(item_id: String, qty: int, revenue: int) -> void:
	daily_sales_revenue += revenue
	daily_sales_count += qty
	lifetime_revenue += revenue
	daily_items_sold[item_id] = int(daily_items_sold.get(item_id, 0)) + qty


func record_buyback_sale(item_id: String, qty: int, revenue: int) -> void:
	daily_buyback_income += maxi(0, revenue)
	daily_sales_count += maxi(0, qty)
	lifetime_revenue += maxi(0, revenue)
	daily_items_sold[item_id] = int(daily_items_sold.get(item_id, 0)) + maxi(0, qty)


func record_brick_pay(amount: int) -> void:
	var pay := maxi(0, amount)
	daily_brick_income += pay
	daily_brick_shifts += 1
	lifetime_brick_shifts += 1
	lifetime_revenue += pay


func record_hunt_catch(qty: int = 1) -> void:
	var c := maxi(1, qty)
	daily_hunt_count += c
	lifetime_hunt_catches += c


func record_fish_catch(qty: int = 1) -> void:
	var c := maxi(1, qty)
	daily_fish_count += c
	lifetime_fish_catches += c


func record_begging_tip(amount: int) -> void:
	daily_begging_income += maxi(0, amount)
	lifetime_revenue += maxi(0, amount)


func record_shop_purchase(cost: int) -> void:
	daily_shop_spent += maxi(0, cost)


func record_lottery_play(cost: int, prize: int) -> void:
	daily_lottery_spent += maxi(0, cost)
	daily_lottery_won += maxi(0, prize)
	if prize > 0:
		lifetime_revenue += prize


func record_fine(amount: int) -> void:
	daily_fines += maxi(0, amount)


func draw_lottery(tiers: Array, rng: RandomNumberGenerator = null) -> Dictionary:
	var total_w := 0
	for t in tiers:
		if t is Dictionary:
			total_w += maxi(0, int((t as Dictionary).get("weight", 0)))
	if total_w <= 0:
		return {"name": "谢谢惠顾", "prize": 0}
	var roll := rng.randi_range(1, total_w) if rng != null else randi_range(1, total_w)
	var acc := 0
	for t in tiers:
		if t is Dictionary:
			var d := t as Dictionary
			acc += maxi(0, int(d.get("weight", 0)))
			if roll <= acc:
				return {"name": str(d.get("name", "")), "prize": int(d.get("prize", 0))}
	return {"name": "谢谢惠顾", "prize": 0}


func build_daily_summary(day_num: int, ending_cash: int) -> Dictionary:
	var total_income := daily_sales_revenue + daily_brick_income + daily_buyback_income + daily_begging_income + daily_lottery_won
	var total_expense := daily_shop_spent + daily_lottery_spent + daily_fines
	var net := total_income - total_expense
	if net > best_day_profit:
		best_day_profit = net
	return {
		"day": day_num,
		"sales_revenue": daily_sales_revenue,
		"sales_count": daily_sales_count,
		"brick_income": daily_brick_income,
		"brick_shifts": daily_brick_shifts,
		"buyback_income": daily_buyback_income,
		"hunt_count": daily_hunt_count,
		"fish_count": daily_fish_count,
		"begging_income": daily_begging_income,
		"lottery_won": daily_lottery_won,
		"shop_spent": daily_shop_spent,
		"lottery_spent": daily_lottery_spent,
		"fines": daily_fines,
		"net_profit": net,
		"ending_cash": ending_cash,
		"items_sold": daily_items_sold.duplicate(),
	}


func build_slice_report(days_played: int, ending_cash: int, bill_dict: Dictionary, family_flags: Dictionary) -> Dictionary:
	var bill_paid := str(bill_dict.get("status", "pending")) == "paid"
	var debt := int(bill_dict.get("favor_debt", 0))
	var daughter_gifts: Array = family_flags.get("daughter_gifts", family_flags.get("sister_gifts", [])) as Array
	var titles: Array[String] = []
	if bill_paid and debt == 0:
		titles.append("双桥孝子")
	if best_day_profit >= 35 or lifetime_rumor_bonus_sales >= 2:
		titles.append("秋雨屯菜王")
	if lifetime_inspector_escapes >= 1:
		titles.append("飞毛腿摊主")
	if lifetime_haggle_wins >= 2:
		titles.append("算盘小机灵")
	if lifetime_brick_shifts >= 4:
		titles.append("工地红旗手")
	if lifetime_hunt_catches >= 3:
		titles.append("后山小猎手")
	if lifetime_fish_catches >= 3:
		titles.append("运河钓翁")
	if not daughter_gifts.is_empty():
		titles.append("暖心好父亲")
	if titles.is_empty():
		titles.append("双桥新秀")
	return {
		"days_played": days_played,
		"lifetime_revenue": lifetime_revenue,
		"best_day_profit": best_day_profit,
		"ending_cash": ending_cash,
		"inspector_escapes": lifetime_inspector_escapes,
		"haggle_wins": lifetime_haggle_wins,
		"brick_shifts": lifetime_brick_shifts,
		"hunt_catches": lifetime_hunt_catches,
		"fish_catches": lifetime_fish_catches,
		"bill_paid": bill_paid,
		"favor_debt": debt,
		"daughter_gifts": daughter_gifts.duplicate(),
		"titles": titles,
	}


func to_dict() -> Dictionary:
	return {
		"lifetime_revenue": lifetime_revenue,
		"daily_sales_revenue": daily_sales_revenue,
		"daily_sales_count": daily_sales_count,
		"daily_brick_income": daily_brick_income,
		"daily_brick_shifts": daily_brick_shifts,
		"daily_buyback_income": daily_buyback_income,
		"daily_hunt_count": daily_hunt_count,
		"daily_fish_count": daily_fish_count,
		"daily_begging_income": daily_begging_income,
		"daily_shop_spent": daily_shop_spent,
		"daily_lottery_spent": daily_lottery_spent,
		"daily_lottery_won": daily_lottery_won,
		"daily_fines": daily_fines,
		"daily_items_sold": daily_items_sold.duplicate(),
		"lifetime_haggle_wins": lifetime_haggle_wins,
		"lifetime_inspector_escapes": lifetime_inspector_escapes,
		"lifetime_rumor_bonus_sales": lifetime_rumor_bonus_sales,
		"lifetime_brick_shifts": lifetime_brick_shifts,
		"lifetime_hunt_catches": lifetime_hunt_catches,
		"lifetime_fish_catches": lifetime_fish_catches,
		"best_day_profit": best_day_profit,
	}


func from_dict(data: Dictionary) -> void:
	lifetime_revenue = int(data.get("lifetime_revenue", 0))
	daily_sales_revenue = int(data.get("daily_sales_revenue", 0))
	daily_sales_count = int(data.get("daily_sales_count", 0))
	daily_brick_income = int(data.get("daily_brick_income", 0))
	daily_brick_shifts = int(data.get("daily_brick_shifts", 0))
	daily_buyback_income = int(data.get("daily_buyback_income", 0))
	daily_hunt_count = int(data.get("daily_hunt_count", 0))
	daily_fish_count = int(data.get("daily_fish_count", 0))
	daily_begging_income = int(data.get("daily_begging_income", 0))
	daily_shop_spent = int(data.get("daily_shop_spent", 0))
	daily_lottery_spent = int(data.get("daily_lottery_spent", 0))
	daily_lottery_won = int(data.get("daily_lottery_won", 0))
	daily_fines = int(data.get("daily_fines", 0))
	lifetime_haggle_wins = int(data.get("lifetime_haggle_wins", 0))
	lifetime_inspector_escapes = int(data.get("lifetime_inspector_escapes", 0))
	lifetime_rumor_bonus_sales = int(data.get("lifetime_rumor_bonus_sales", 0))
	lifetime_brick_shifts = int(data.get("lifetime_brick_shifts", 0))
	lifetime_hunt_catches = int(data.get("lifetime_hunt_catches", 0))
	lifetime_fish_catches = int(data.get("lifetime_fish_catches", 0))
	best_day_profit = int(data.get("best_day_profit", 0))
	daily_items_sold = {}
	var sold: Variant = data.get("daily_items_sold", {})
	if sold is Dictionary:
		daily_items_sold = (sold as Dictionary).duplicate()
