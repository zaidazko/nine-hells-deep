extends "res://pickups/pickup.gd"


func _award() -> void:
	var payout := value
	if target.get("boon_coin_mult") != null:
		payout = maxi(int(round(float(value) * float(target.boon_coin_mult))), 1)
	target.add_coins(payout)
