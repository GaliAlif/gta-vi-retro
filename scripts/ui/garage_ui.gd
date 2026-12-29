class_name GarageUI
extends PanelContainer

## Pixel-styled Safe House Garage & Trunk UI: paint swatches, outfits, 3-tier upgrades, trunk swap.

signal outfit_changed
signal vehicle_customized(paint: Color)
signal upgrade_applied(stat: String)

var _status: Label
var _font: Font

func _ready() -> void:
	visible = false
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.11, 0.95)
	sb.border_color = Color(1.0, 0.30, 0.68)
	sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(440, 270)
	position = Vector2(100, 44)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	add_child(vb)

	var t := Label.new()
	t.text = "GARAGE, OUTFITS & TRUNK"
	_style_lbl(t, Color(1.0, 0.36, 0.72))
	vb.add_child(t)

	_status = Label.new()
	_style_lbl(_status, Color(0.92, 0.96, 1.0))
	vb.add_child(_status)

	var p_row := HBoxContainer.new()
	vb.add_child(p_row)
	for i in range(GameState.PAINT_SWATCHES.size()):
		var b := Button.new()
		b.text = "P%d" % (i + 1)
		b.modulate = GameState.PAINT_SWATCHES[i]
		_style_btn(b)
		b.pressed.connect(func():
			vehicle_customized.emit(GameState.PAINT_SWATCHES[i])
			refresh()
		)
		p_row.add_child(b)

	for stat in ["engine", "armor", "handling"]:
		var ub := Button.new()
		ub.text = "UPGRADE %s (+1 TIER)" % stat.to_upper()
		_style_btn(ub)
		ub.pressed.connect(func():
			if GameState.upgrade_garage_vehicle(GameState.active_safehouse, 0, stat):
				GameState.toast.emit("%s UPGRADED!" % stat.to_upper())
				upgrade_applied.emit(stat)
			else:
				GameState.toast.emit("MAX TIER OR NO CASH")
			refresh()
		)
		vb.add_child(ub)

	var ob := Button.new()
	ob.text = "CYCLE DUO OUTFIT"
	_style_btn(ob)
	ob.pressed.connect(func():
		var max_o := GameState.OUTFIT_PRESETS.size() if GameState.secret_jacket_unlocked else GameState.OUTFIT_PRESETS.size() - 1
		GameState.outfit_idx = (GameState.outfit_idx + 1) % max_o
		outfit_changed.emit()
		refresh()
	)
	vb.add_child(ob)

	var trk := HBoxContainer.new()
	vb.add_child(trk)
	var tb1 := Button.new()
	tb1.text = "TRUNK -> SMG +30"
	_style_btn(tb1)
	tb1.pressed.connect(func(): GameState.swap_trunk_ammo("smg", false, 30); refresh())
	trk.add_child(tb1)
	var tb2 := Button.new()
	tb2.text = "SMG +30 -> TRUNK"
	_style_btn(tb2)
	tb2.pressed.connect(func(): GameState.swap_trunk_ammo("smg", true, 30); refresh())
	trk.add_child(tb2)

	var close_b := Button.new()
	close_b.text = "CLOSE [G]"
	_style_btn(close_b)
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

func _style_lbl(l: Label, col: Color) -> void:
	if _font != null:
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)

func _style_btn(b: Button) -> void:
	if _font != null:
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 8)

func refresh() -> void:
	var list: Array = GameState.garages.get(GameState.active_safehouse, [])
	var slot_txt := "NONE"
	if not list.is_empty():
		var e: Dictionary = list[0]
		slot_txt = "%s ENG:%d ARM:%d HND:%d" % [str(e.get("model", "?")).to_upper(), e.get("engine", 0), e.get("armor", 0), e.get("handling", 0)]
	var oname: String = GameState.OUTFIT_PRESETS[clampi(GameState.outfit_idx, 0, GameState.OUTFIT_PRESETS.size() - 1)]["name"]
	_status.text = "CASH:$%d | OUTFIT:%s\n%s\nSMG:%d SG:%d | TRUNK SMG:%d SG:%d" % [
		GameState.cash, oname, slot_txt,
		GameState.ammo.get("smg", 0), GameState.ammo.get("shotgun", 0),
		GameState.trunk_ammo.get("smg", 0), GameState.trunk_ammo.get("shotgun", 0),
	]
