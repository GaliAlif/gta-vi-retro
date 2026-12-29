class_name PixelHUD
extends CanvasLayer

## Authentic GTA 1 / GTA 2 pixel-art HUD rendered at crisp 640x360 with retro_pixel.fnt:
## Wanted stars, Cash, Combo Multiplier (x2..x8), Retro Pager banner, Minimap, Frenzy bar, and Title/Pause.

var _font: Font
var _drawer: _HUDCanvas
var main_ref: Node2D = null

func _ready() -> void:
	layer = 15
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	_drawer = _HUDCanvas.new(self)
	_drawer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drawer)

func _process(_delta: float) -> void:
	_drawer.queue_redraw()

class _HUDCanvas extends Control:
	var hud: PixelHUD
	func _init(h: PixelHUD) -> void:
		hud = h
	func _draw() -> void:
		var m = hud.main_ref
		var f: Font = hud._font
		if m == null or f == null:
			return
		# Weather overlay (rain & lightning)
		m.fx.draw_weather_screen(self, Vector2(640, 360), GameState.weather_state == "TROPICAL_STORM")
		if not GameState.is_game_started:
			_draw_title(f)
			return
		# Top-left: Retro Pager objective / mission ticker
		var pager: String = m.get_pager_text()
		if pager != "":
			draw_rect(Rect2(10, 8, 360, 18), Color(0.05, 0.08, 0.06, 0.88), true)
			draw_rect(Rect2(10, 8, 360, 18), Color(0.28, 1.0, 0.56), false, 1.0)
			draw_string(f, Vector2(16, 20), pager.to_upper().substr(0, 56), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.55, 1.0, 0.72))
		# Top-right: 5★ wanted + Cash + Multiplier + Biome
		var stars := ""
		for i in range(5):
			stars += "*" if i < GameState.wanted_stars else "-"
		var scol := Color.WHITE
		if GameState.wanted_stars > 0:
			scol = Color(1.0, 0.20, 0.28) if (GameState.wanted_spotted and fmod(Time.get_ticks_msec() * 0.01, 2.0) < 1.0) else (Color(0.28, 0.68, 1.0) if GameState.wanted_spotted else Color(1.0, 0.92, 0.30))
		draw_rect(Rect2(476, 8, 154, 42), Color(0.05, 0.04, 0.12, 0.85), true)
		draw_rect(Rect2(476, 8, 154, 42), Color(1.0, 0.28, 0.68), false, 1.0)
		var heli_tag := " HELI" if DispatchManager.heli_active else ""
		draw_string(f, Vector2(484, 20), ("BUSTED? %s%s" if (GameState.wanted_stars > 0 and GameState.wanted_spotted) else "WANTED: %s%s") % [stars, heli_tag], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, scol)
		draw_string(f, Vector2(484, 32), "$%07d  X%d" % [GameState.cash, m.combo_mult], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.38, 1.0, 0.56))
		var bname := MiniLeonidaLayout.get_biome_name_at(Vector3(m.player_pos_m.x, 0, m.player_pos_m.y))
		draw_string(f, Vector2(484, 44), "%s %s" % [bname.substr(0, 14), m.day_night.get_clock_text()], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.92, 1.0))

		# Boss / Frenzy bar top-center
		if m.boss_active:
			_draw_bar(f, Rect2(200, 32, 240, 12), m.boss_hp / maxf(m.boss_max_hp, 1.0), Color(1.0, 0.20, 0.28), "CAPT. VANCE")
		elif m.frenzy_timer > 0.0:
			_draw_bar(f, Rect2(200, 32, 240, 12), m.frenzy_timer / 30.0, Color(1.0, 0.58, 0.12), "KILL FRENZY %d/%d" % [m.frenzy_kills, m.frenzy_goal])

		# Bottom-left: Crisp 108x108 readable pixel Minimap with roads, bridges, GPS & heading arrow
		_draw_minimap(m, f, Rect2(8, 244, 108, 108))

		# Bottom-right: Protagonist badge + HP/ARM + Weapon + Speed + Radio
		draw_rect(Rect2(432, 294, 198, 56), Color(0.05, 0.04, 0.12, 0.88), true)
		var pcol := Color(1.0, 0.36, 0.68) if GameState.active_protagonist == "lucia" else Color(0.0, 0.94, 1.0)
		draw_rect(Rect2(432, 294, 198, 56), pcol, false, 1.0)
		draw_string(f, Vector2(440, 306), "%s  HP:%d ARM:%d" % [GameState.active_protagonist.to_upper(), int(GameState.hp), int(GameState.armor)], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, pcol)
		var w := GameState.active_weapon
		var am := "INF" if w == "pistol" else str(GameState.ammo.get(w, 0))
		draw_string(f, Vector2(440, 318), "WPN:%s %s  SCORE:%d" % [w.to_upper(), am, m.arcade_score], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.95, 0.55))
		draw_string(f, Vector2(440, 330), "R:%s" % RadioAudio.get_station_name().substr(0, 24), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.68, 0.92, 1.0))
		var vtxt := "ON FOOT"
		if m.player_vehicle != null:
			vtxt = "%s %dKMH" % [m.player_vehicle["name"], int(m.player_vehicle["speed"] * 3.6)]
			if m.player_vehicle["domain"] == "air":
				vtxt += " A%d" % int(m.player_vehicle["alt"])
		draw_string(f, Vector2(440, 342), "%s  [M]MAP [J]LOG [Q]SWP" % vtxt.substr(0, 30), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.88, 0.94))

		# Bottom-center contextual prompt
		var pr: String = m.get_prompt_text()
		if pr != "" and not m.dialog.active:
			var pw := pr.length() * 6 + 14
			var px := 320.0 - pw * 0.5
			draw_rect(Rect2(px, 328, pw, 18), Color(0.05, 0.04, 0.12, 0.90), true)
			draw_rect(Rect2(px, 328, pw, 18), Color(1.0, 0.92, 0.28), false, 1.0)
			draw_string(f, Vector2(px + 7, 340), pr.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.95, 0.45))

		# Pause/Wasted flash banner
		if m.banner_timer > 0.0:
			draw_rect(Rect2(140, 148, 360, 48), Color(0.05, 0.02, 0.08, 0.88), true)
			draw_rect(Rect2(140, 148, 360, 48), m.banner_color, false, 2.0)
			draw_string(f, Vector2(180, 178), m.banner_text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, m.banner_color)

	func _draw_bar(f: Font, r: Rect2, frac: float, col: Color, label: String) -> void:
		draw_rect(r, Color(0.06, 0.04, 0.10, 0.9), true)
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clampf(frac, 0.0, 1.0), r.size.y - 2)), col, true)
		draw_rect(r, Color.WHITE, false, 1.0)
		draw_string(f, r.position + Vector2(6, 9), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

	func _draw_minimap(m, f: Font, rect: Rect2) -> void:
		draw_rect(rect, Color(0.03, 0.06, 0.12, 0.94), true)
		var rng_m := 280.0
		var sc := rect.size.x / (rng_m * 2.0)
		var c := rect.get_center()
		var pp: Vector2 = m.player_pos_m
		for ry in range(MiniLeonidaLayout.GRID_CHUNKS):
			for cx in range(MiniLeonidaLayout.GRID_CHUNKS):
				var cc := Vector2i(cx, ry)
				var biome := MiniLeonidaLayout.get_biome(cc)
				var tl := c + (Vector2(cx * 256.0, ry * 256.0) - pp) * sc
				var full_cell := Rect2(tl, Vector2(256.0, 256.0) * sc)
				var cell := full_cell.intersection(rect)
				if cell.size.x > 0 and cell.size.y > 0:
					draw_rect(cell, MiniLeonidaLayout.biome_color(biome), true)
					draw_rect(cell, Color(0.0, 0.0, 0.0, 0.22), false, 1.0)
					var mid := full_cell.get_center()
					if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.DOWNTOWN, MiniLeonidaLayout.Biome.LITTLE_HAVANA, MiniLeonidaLayout.Biome.PORT_AIRSTRIP, MiniLeonidaLayout.Biome.VICE_KEYS]:
						# Arterial cross-roads clipped inside minimap
						var rv := Rect2(mid.x - 1.5, full_cell.position.y, 3.0, full_cell.size.y).intersection(rect)
						var rh := Rect2(full_cell.position.x, mid.y - 1.5, full_cell.size.x, 3.0).intersection(rect)
						if rv.size.x > 0 and rv.size.y > 0:
							draw_rect(rv, Color(0.14, 0.15, 0.19), true)
						if rh.size.x > 0 and rh.size.y > 0:
							draw_rect(rh, Color(0.14, 0.15, 0.19), true)
					if MiniLeonidaLayout.is_bridge_chunk(cc):
						var br := (Rect2(mid.x - 2.0, full_cell.position.y, 4.0, full_cell.size.y) if cc == Vector2i(3, 3) else Rect2(full_cell.position.x, mid.y - 2.0, full_cell.size.x, 4.0)).intersection(rect)
						if br.size.x > 0 and br.size.y > 0:
							draw_rect(br, Color(0.95, 0.95, 0.95), true)
					if cc == Vector2i(4, 2):
						var pier := Rect2(full_cell.position.x, mid.y - 2.0, full_cell.size.x * 0.55, 4.0).intersection(rect)
						if pier.size.x > 0 and pier.size.y > 0:
							draw_rect(pier, Color(0.76, 0.56, 0.36), true)

		# GPS Route polyline (bright yellow)
		if m._gps_points.size() >= 2:
			var gpts := PackedVector2Array()
			for gp in m._gps_points:
				var p2 := c + (Vector2(gp.x, gp.z) - pp) * sc
				gpts.append(p2.clamp(rect.position + Vector2(2, 2), rect.end - Vector2(2, 2)))
			draw_polyline(gpts, Color(1.0, 0.92, 0.22), 2.0)

		# Safe houses (green H), Spray & Pay (yellow), Businesses (cyan)
		for sh in MiniLeonidaLayout.get_safehouses():
			var sp := c + (Vector2(sh["pos"].x, sh["pos"].z) - pp) * sc
			if rect.has_point(sp):
				draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(0.20, 1.0, 0.45) if sh["id"] in GameState.unlocked_safehouses else Color(0.5, 0.6, 0.5), true)
		for sp_d in MiniLeonidaLayout.get_spray_shops():
			var spt := c + (Vector2(sp_d["pos"].x, sp_d["pos"].z) - pp) * sc
			if rect.has_point(spt):
				draw_rect(Rect2(spt - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.92, 0.28), true)

		# Active mission / nav target pin (clamped to rim with pulse!)
		if m._nav_label != "":
			var raw_dp: Vector2 = c + ((m._nav_target as Vector2) - pp) * sc
			var clamped_dp: Vector2 = raw_dp.clamp(rect.position + Vector2(4, 4), rect.end - Vector2(4, 4))
			var pulse_sz := 4.5 if fmod(Time.get_ticks_msec() * 0.008, 2.0) < 1.0 else 3.0
			draw_circle(clamped_dp, pulse_sz, m._nav_color)
			draw_arc(clamped_dp, pulse_sz + 1.0, 0, TAU, 10, Color.WHITE, 1.0)

		# Police flashing dots
		var fb := fmod(Time.get_ticks_msec() * 0.01, 2.0) < 1.0
		for cop in m.cops:
			var cp: Vector2 = c + ((cop["pos"] as Vector2) - pp) * sc
			if rect.has_point(cp):
				draw_rect(Rect2(cp - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.22, 0.28) if fb else Color(0.25, 0.62, 1.0), true)

		# Player directional triangle arrow (shows exact forward heading!)
		var pfwd := Vector2.from_angle(float(m.player_angle))
		var porth := pfwd.orthogonal()
		var ptri := PackedVector2Array([c + pfwd * 5.5, c - pfwd * 3.5 - porth * 3.5, c - pfwd * 3.5 + porth * 3.5])
		draw_colored_polygon(ptri, Color.WHITE)
		draw_polyline(PackedVector2Array([ptri[0], ptri[1], ptri[2], ptri[0]]), Color.BLACK, 1.0)
		draw_rect(rect, Color(0.0, 0.94, 1.0), false, 1.5)
		# Crisp N compass tag
		draw_rect(Rect2(c.x - 5, rect.position.y - 5, 10, 9), Color(0.05, 0.04, 0.12), true)
		draw_string(f, Vector2(c.x - 2, rect.position.y + 3), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.92, 0.30))

	func _draw_title(f: Font) -> void:
		draw_rect(Rect2(130, 62, 380, 170), Color(0.05, 0.02, 0.10, 0.86), true)
		draw_rect(Rect2(130, 62, 380, 170), Color(1.0, 0.28, 0.68), false, 2.0)
		draw_rect(Rect2(134, 66, 372, 162), Color(0.0, 0.94, 1.0), false, 1.0)
		draw_string(f, Vector2(174, 102), "GTA VI RETRO : MINI-LEONIDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.34, 0.72))
		draw_string(f, Vector2(198, 120), "TRUE 2D PIXEL ART EDITION", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.0, 0.96, 1.0))
		draw_string(f, Vector2(180, 146), "FREQUENCY 4625  *  7 BIOMES", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.92, 0.35))
		draw_string(f, Vector2(172, 166), "LAND  *  SEA  *  AIR  *  5-STAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.90, 0.96))
		if fmod(Time.get_ticks_msec() * 0.004, 2.0) < 1.0:
			draw_string(f, Vector2(204, 206), "PRESS [SPACE] OR CLICK TO PLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.38, 1.0, 0.56))
