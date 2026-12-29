class_name GarageUI
extends PanelContainer

## Safe House Garage & Trunk UI: paint swatches, outfits, 3-tier upgrades, and trunk ammo swap.

signal outfit_changed
signal vehicle_customized(paint: Color)

var _status: Label

func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(460, 380)
	position = Vector2(410, 160)
	var vb := VBoxContainer.new()
	add_child(vb)

	var t := Label.new()
	t.text = "GARAGE, OUTFITS & TRUNK"
	vb.add_child(t)

	_status = Label.new()
	vb.add_child(_status)

	var p_row := HBoxContainer.new()
	vb.add_child(p_row)
	for i in range(GameState.PAINT_SWATCHES.size()):
		var b := Button.new()
		b.text = "P%d" % (i + 1)
		b.modulate = GameState.PAINT_SWATCHES[i]
		b.pressed.connect(func():
			vehicle_customized.emit(GameState.PAINT_SWATCHES[i])
			refresh()
		)
		p_row.add_child(b)

	for stat in ["engine", "armor", "handling"]:
		var ub := Button.new()
		ub.text = "Upgrade %s (+1 Tier)" % stat.to_upper()
		ub.pressed.connect(func():
			if GameState.upgrade_garage_vehicle(GameState.active_safehouse, 0, stat):
				GameState.toast.emit("%s UPGRADED!" % stat.to_upper())
			else:
				GameState.toast.emit("MAX TIER OR INSUFFICIENT CASH")
			refresh()
		)
		vb.add_child(ub)

	var ob := Button.new()
	ob.text = "Cycle Duo Outfit"
	ob.pressed.connect(func():
		var max_o := GameState.OUTFIT_PRESETS.size() if GameState.secret_jacket_unlocked else GameState.OUTFIT_PRESETS.size() - 1
		GameState.outfit_idx = (GameState.outfit_idx + 1) % max_o
		outfit_changed.emit()
		refresh()
	)
	vb.add_child(ob)

	var tb1 := Button.new()
	tb1.text = "Trunk -> Equip SMG (+30)"
	tb1.pressed.connect(func(): GameState.swap_trunk_ammo("smg", false, 30); refresh())
	vb.add_child(tb1)

	var tb2 := Button.new()
	tb2.text = "Equip SMG -> Trunk (+30)"
	tb2.pressed.connect(func(): GameState.swap_trunk_ammo("smg", true, 30); refresh())
	vb.add_child(tb2)

	var close_b := Button.new()
	close_b.text = "CLOSE"
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

func refresh() -> void:
	var list: Array = GameState.garages.get(GameState.active_safehouse, [])
	var slot_txt := "No stored car"
	if not list.is_empty():
		var e: Dictionary = list[0]
		slot_txt = "%s | ENG:%d ARM:%d HND:%d" % [e.get("model", "?"), e.get("engine", 0), e.get("armor", 0), e.get("handling", 0)]
	var oname: String = GameState.OUTFIT_PRESETS[clampi(GameState.outfit_idx, 0, GameState.OUTFIT_PRESETS.size() - 1)]["name"]
	_status.text = "Cash: $%d | Outfit: %s\nSlot 1: %s\nCarry SMG:%d SG:%d | Trunk SMG:%d SG:%d" % [
		GameState.cash, oname, slot_txt,
		GameState.ammo.get("smg", 0), GameState.ammo.get("shotgun", 0),
		GameState.trunk_ammo.get("smg", 0), GameState.trunk_ammo.get("shotgun", 0),
	]
