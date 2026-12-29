class_name EconomyManager
extends Node

## Manages 3 Safe Houses (purchase, fast travel), 3 passive businesses,
## 3 Ammu-Bay restocks, and 3 Spray & Pay shops.

func interact_nearby(pos: Vector3, player_vehicle = null) -> Dictionary:
	# 1. Safe Houses
	for sh in MiniLeonidaLayout.get_safehouses():
		if pos.distance_to(sh["pos"]) < 10.0:
			if sh["id"] in GameState.unlocked_safehouses:
				GameState.active_safehouse = sh["id"]
				GameState.hp = GameState.get_max_hp()
				GameState.armor = 100.0
				GameState.ammo["pistol"] = 999
				GameState.toast.emit("SAFE HOUSE: %s — HEALED" % sh["name"])
				return {"kind": "safehouse_open", "id": sh["id"]}
			else:
				if GameState.unlock_safehouse(sh["id"]):
					return {"kind": "safehouse_bought", "id": sh["id"]}
				GameState.toast.emit("NEED $%d FOR %s" % [sh["cost"], sh["name"]])
				return {"kind": "insufficient", "id": sh["id"]}

	# 2. Businesses
	for biz in MiniLeonidaLayout.get_businesses():
		if pos.distance_to(biz["pos"]) < 11.0:
			if biz["id"] in GameState.owned_properties:
				var got := GameState.collect_business_income(biz["id"])
				return {"kind": "biz_collect", "id": biz["id"], "amount": got, "spawn_vehicle": biz["spawn_vehicle"]}
			else:
				if GameState.buy_business(biz["id"]):
					return {"kind": "biz_bought", "id": biz["id"], "spawn_vehicle": biz["spawn_vehicle"]}
				GameState.toast.emit("NEED $%d FOR %s" % [biz["cost"], biz["name"]])
				return {"kind": "insufficient", "id": biz["id"]}

	# 3. Spray & Pay
	for sp in MiniLeonidaLayout.get_spray_shops():
		if pos.distance_to(sp["pos"]) < 10.0:
			if DispatchManager.apply_spray_and_pay(sp["pos"]):
				if player_vehicle != null:
					var nc: Color = GameState.PAINT_SWATCHES[randi() % GameState.PAINT_SWATCHES.size()]
					if player_vehicle is Dictionary:
						player_vehicle["tint"] = nc
						player_vehicle["hp"] = float(player_vehicle.get("max_hp", 100.0))
					elif player_vehicle.has_method("repair_and_repaint"):
						player_vehicle.repair_and_repaint(nc)
				GameState.toast.emit("SPRAY & PAY: CLEAN!")
				return {"kind": "spray", "id": sp["id"]}
			return {"kind": "spray_blocked", "id": sp["id"]}

	# 4. Ammu-Bay
	for am in MiniLeonidaLayout.get_ammu_shops():
		if pos.distance_to(am["pos"]) < 9.0:
			if GameState.spend_cash(100):
				GameState.ammo["smg"] = int(GameState.ammo.get("smg", 0)) + 60
				GameState.ammo["shotgun"] = int(GameState.ammo.get("shotgun", 0)) + 12
				RadioAudio.play_sfx("sfx_cash")
				GameState.toast.emit("AMMO RESTOCKED (-$100)")
				return {"kind": "ammu", "id": am["id"]}
			GameState.toast.emit("NEED $100 FOR AMMO")
			return {"kind": "insufficient", "id": am["id"]}

	return {}

func fast_travel_to(sh_id: String, player: Node) -> bool:
	if GameState.wanted_stars > 0:
		GameState.toast.emit("LOSE WANTED FIRST TO FAST TRAVEL!")
		return false
	if not (sh_id in GameState.unlocked_safehouses):
		return false
	for sh in MiniLeonidaLayout.get_safehouses():
		if sh["id"] == sh_id:
			if player.is_in_vehicle():
				player.exit_vehicle()
			player.global_position = sh["pos"] + Vector3(0, 0.2, 4.0)
			if player.partner_ref != null:
				player.partner_ref.global_position = sh["pos"] + Vector3(-2.5, 0.2, 4.0)
			GameState.active_safehouse = sh_id
			GameState.toast.emit("FAST TRAVELED TO %s" % sh["name"])
			return true
	return false
