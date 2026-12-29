class_name GameHUD
extends CanvasLayer

## Crisp native-resolution HUD overlay: 5★ wanted, biome tag, cash, weather/clock,
## objective/boss HP bars, HP/armor/weapon/radio, minimap, and toast banner.

var minimap: Minimap
var _lbl_cash: Label
var _lbl_wanted: Label
var _lbl_meta: Label
var _lbl_objective: Label
var _lbl_bottom_r: Label
var _lbl_prompt: Label
var _lbl_toast: Label
var _boss_bar: ProgressBar
var _toast_timer: float = 0.0

func _ready() -> void:
	_lbl_wanted = _make_label(Vector2(980, 18), Vector2(280, 28), HORIZONTAL_ALIGNMENT_RIGHT, 20)
	_lbl_cash = _make_label(Vector2(980, 46), Vector2(280, 26), HORIZONTAL_ALIGNMENT_RIGHT, 18)
	_lbl_meta = _make_label(Vector2(920, 74), Vector2(340, 26), HORIZONTAL_ALIGNMENT_RIGHT, 13)
	_lbl_objective = _make_label(Vector2(340, 18), Vector2(600, 34), HORIZONTAL_ALIGNMENT_CENTER, 16)
	_lbl_prompt = _make_label(Vector2(390, 668), Vector2(500, 30), HORIZONTAL_ALIGNMENT_CENTER, 15)
	_lbl_toast = _make_label(Vector2(340, 60), Vector2(600, 30), HORIZONTAL_ALIGNMENT_CENTER, 14)
	_lbl_bottom_r = _make_label(Vector2(860, 610), Vector2(400, 96), HORIZONTAL_ALIGNMENT_RIGHT, 14)

	_boss_bar = ProgressBar.new()
	_boss_bar.position = Vector2(390, 52)
	_boss_bar.size = Vector2(500, 18)
	_boss_bar.visible = false
	add_child(_boss_bar)

	minimap = Minimap.new()
	minimap.position = Vector2(18, 522)
	add_child(minimap)

	GameState.toast.connect(show_toast)

func _make_label(pos: Vector2, sz: Vector2, align: HorizontalAlignment, font_sz: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)
	return l

func show_toast(msg: String) -> void:
	_lbl_toast.text = msg
	_toast_timer = 3.2

func set_boss_hp(visible_flag: bool, hp: float = 0.0, max_hp: float = 1.0) -> void:
	_boss_bar.visible = visible_flag
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp

func update_hud(player: Protagonist, dnc: DayNightCycle, obj_text: String, prompt_text: String, delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_lbl_toast.text = ""

	var star_str := ""
	for i in range(5):
		star_str += "★" if i < GameState.wanted_stars else "☆"
	var w_col := Color.WHITE
	if GameState.wanted_stars > 0:
		if GameState.wanted_spotted:
			w_col = Color(1.0, 0.25, 0.30) if fmod(Time.get_ticks_msec() * 0.008, 2.0) < 1.0 else Color(0.28, 0.62, 1.0)
		else:
			w_col = Color(1.0, 0.92, 0.45)
	_lbl_wanted.text = ("%s  HELI" % star_str) if DispatchManager.heli_active else star_str
	_lbl_wanted.add_theme_color_override("font_color", w_col)
	_lbl_cash.text = "$%d" % GameState.cash
	_lbl_cash.add_theme_color_override("font_color", Color(0.35, 1.0, 0.56))

	var biome_str := MiniLeonidaLayout.get_biome_name_at(player.global_position) if player != null else "VICE BEACH"
	_lbl_meta.text = "%s | %s | %s" % [biome_str, dnc.get_clock_text(), GameState.weather_state.replace("_", " ")]
	_lbl_objective.text = obj_text
	_lbl_prompt.text = prompt_text

	if player != null:
		var veh_txt := "ON FOOT"
		if player.is_in_vehicle():
			var v := player.current_vehicle
			veh_txt = "%s  %d KM/H" % [v.get_display_name(), int(v.current_speed * 3.6)]
			if v.domain == "air":
				veh_txt += "  ALT %dm" % int(v.position.y)
		var w_id := GameState.active_weapon
		var ammo_txt := "INF" if w_id == "pistol" else str(GameState.ammo.get(w_id, 0))
		_lbl_bottom_r.text = "%s  HP:%d  ARM:%d\n%s [%s]  |  %s\n%s  |  [M] MAP  [J] JOURNAL  [R] RADIO" % [
			player.char_id.to_upper(), int(GameState.hp), int(GameState.armor),
			w_id.to_upper(), ammo_txt, RadioAudio.get_station_name(), veh_txt,
		]
