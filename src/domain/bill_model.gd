class_name BillModel
extends RefCounted
## Tracks milestone household bills (Day 5 ¥60 father medicine bill) with non-fatal favor-debt fallback.

var due_day: int = 5
var amount: int = 60
var title: String = "父亲抓药费"
var status: String = "pending"  # "pending", "paid", "debt_helped"
var favor_debt: int = 0
var resolved_day: int = 0


func configure(cfg: Dictionary) -> void:
	due_day = maxi(1, int(cfg.get("due_day", 5)))
	amount = maxi(1, int(cfg.get("amount", 60)))
	title = str(cfg.get("title", "父亲抓药费"))


func days_remaining(current_day: int) -> int:
	return maxi(0, due_day - current_day)


func is_settled() -> bool:
	return status == "paid"


func resolve_due_day(current_day: int, available_cash: int) -> Dictionary:
	if status != "pending" or current_day < due_day:
		return {"triggered": false}
	resolved_day = current_day
	var clean_cash := maxi(0, available_cash)
	if clean_cash >= amount:
		status = "paid"
		favor_debt = 0
		return {
			"triggered": true,
			"branch": "paid",
			"paid_cash": amount,
			"favor_debt": 0,
		}
	var shortfall := amount - clean_cash
	status = "debt_helped"
	favor_debt = shortfall
	return {
		"triggered": true,
		"branch": "debt_helped",
		"paid_cash": clean_cash,
		"favor_debt": favor_debt,
	}


func repay_debt(pay_amount: int) -> int:
	if favor_debt <= 0 or pay_amount <= 0:
		return 0
	var actual := mini(favor_debt, pay_amount)
	favor_debt -= actual
	if favor_debt <= 0:
		favor_debt = 0
		status = "paid"
	return actual


func to_dict() -> Dictionary:
	return {
		"due_day": due_day,
		"amount": amount,
		"title": title,
		"status": status,
		"favor_debt": favor_debt,
		"resolved_day": resolved_day,
	}


func from_dict(data: Dictionary) -> void:
	due_day = maxi(1, int(data.get("due_day", 5)))
	amount = maxi(1, int(data.get("amount", 60)))
	title = str(data.get("title", "父亲抓药费"))
	status = str(data.get("status", "pending"))
	favor_debt = maxi(0, int(data.get("favor_debt", 0)))
	resolved_day = maxi(0, int(data.get("resolved_day", 0)))
