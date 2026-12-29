class_name PixelFX
extends Node2D

## Crisp GTA 1/2 juice layer: bullet tracers, muzzle flashes, 6-frame explosions,
## smoke puffs, persistent skid marks, blood decals, floating arcade popups, and storm rain.

var tracers: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var smokes: Array[Dictionary] = []
var skids: Array[Dictionary] = []
var decals: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var wakes: Array[Dictionary] = []
var _exp_tex: Texture2D
var _muzzle_tex: Texture2D
var _blood_tex: Texture2D
var _wake_tex: Texture2D
var _font: Font
var _lightning_alpha: float = 0.0
var _rain_seed: int = 0

func _ready() -> void:
	z_index = 40
	_exp_tex = _load_tex("res://assets/sprites/fx_explosion.png")
	_muzzle_tex = _load_tex("res://assets/sprites/fx_muzzle.png")
	_blood_tex = _load_tex("res://assets/sprites/fx_blood.png")
	_wake_tex = _load_tex("res://assets/sprites/fx_wake.png")
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font

func _load_tex(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

func add_tracer(from_p: Vector2, to_p: Vector2, col: Color = Color(1.0, 0.96, 0.45)) -> void:
	tracers.append({"a": from_p, "b": to_p, "col": col, "t": 0.09})
	flashes.append({"pos": from_p, "ang": (to_p - from_p).angle(), "t": 0.06})

func add_explosion(pos: Vector2, scale_f: float = 1.6) -> void:
	explosions.append({"pos": pos, "t": 0.0, "dur": 0.48, "s": scale_f})
	for _i in range(6):
		var v := Vector2(randf_range(-42, 42), randf_range(-42, 42))
		smokes.append({"pos": pos, "vel": v, "t": 0.0, "dur": randf_range(0.5, 0.9), "col": Color(0.18, 0.16, 0.18, 0.75)})

func add_smoke(pos: Vector2, col: Color = Color(0.86, 0.86, 0.90, 0.55), vel: Vector2 = Vector2.ZERO) -> void:
	smokes.append({"pos": pos, "vel": vel + Vector2(randf_range(-8, 8), randf_range(-8, 8)), "t": 0.0, "dur": 0.45, "col": col})
	if smokes.size() > 140:
		smokes.remove_at(0)

func add_skid(a: Vector2, b: Vector2) -> void:
	skids.append({"a": a, "b": b, "alpha": 0.58})
	if skids.size() > 320:
		skids.remove_at(0)

func add_blood(pos: Vector2) -> void:
	decals.append({"pos": pos, "rot": randf() * TAU})
	if decals.size() > 120:
		decals.remove_at(0)

func add_wake(pos: Vector2, ang: float) -> void:
	wakes.append({"pos": pos, "ang": ang, "t": 0.0, "dur": 0.45})
	if wakes.size() > 60:
		wakes.remove_at(0)

func add_popup(pos: Vector2, text: String, col: Color = Color(1.0, 0.94, 0.30)) -> void:
	popups.append({"pos": pos, "text": text.to_upper(), "col": col, "t": 0.0, "dur": 1.15})

func trigger_lightning() -> void:
	_lightning_alpha = 0.55

func clear_decals() -> void:
	skids.clear()
	decals.clear()
	explosions.clear()
	smokes.clear()

func tick(delta: float) -> void:
	_rain_seed = (_rain_seed + 1) % 99999
	_lightning_alpha = maxf(0.0, _lightning_alpha - delta * 2.8)
	tracers = tracers.filter(func(x): x["t"] -= delta; return x["t"] > 0.0)
	flashes = flashes.filter(func(x): x["t"] -= delta; return x["t"] > 0.0)
	explosions = explosions.filter(func(x): x["t"] += delta; return x["t"] < x["dur"])
	wakes = wakes.filter(func(x): x["t"] += delta; return x["t"] < x["dur"])
	smokes = smokes.filter(func(x):
		x["t"] += delta
		x["pos"] += x["vel"] * delta
		return x["t"] < x["dur"]
	)
	popups = popups.filter(func(x):
		x["t"] += delta
		x["pos"].y -= 26.0 * delta
		return x["t"] < x["dur"]
	)
	queue_redraw()

func draw_ground_decals(target: CanvasItem) -> void:
	if _wake_tex != null:
		for wk in wakes:
			var k: float = wk["t"] / wk["dur"]
			target.draw_set_transform(wk["pos"], wk["ang"], Vector2.ONE * (1.0 + k * 0.6))
			target.draw_texture(_wake_tex, Vector2(-12, -6), Color(1, 1, 1, 1.0 - k))
		target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in skids:
		target.draw_line(s["a"], s["b"], Color(0.06, 0.06, 0.08, s["alpha"]), 2.5)
	if _blood_tex != null:
		for d in decals:
			target.draw_texture(_blood_tex, d["pos"] - Vector2(8, 8))

func _draw() -> void:
	for sm in smokes:
		var k: float = sm["t"] / sm["dur"]
		var col: Color = sm["col"]
		col.a *= (1.0 - k)
		draw_rect(Rect2(sm["pos"] - Vector2.ONE * (2.5 + k * 5.0), Vector2.ONE * (5.0 + k * 10.0)), col, true)

	for tr in tracers:
		draw_line(tr["a"], tr["b"], tr["col"], 2.0)

	if _muzzle_tex != null:
		for fl in flashes:
			draw_set_transform(fl["pos"], fl["ang"], Vector2.ONE)
			draw_texture(_muzzle_tex, Vector2(-2, -6))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _exp_tex != null:
		for ex in explosions:
			var frame := clampi(int((ex["t"] / ex["dur"]) * 6.0), 0, 5)
			var sz := 32.0 * float(ex["s"])
			var dst := Rect2(ex["pos"] - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
			draw_texture_rect_region(_exp_tex, dst, Rect2(frame * 32, 0, 32, 32))

	if _font != null:
		for pp in popups:
			var k: float = pp["t"] / pp["dur"]
			var c: Color = pp["col"]
			c.a = 1.0 - k * 0.7
			draw_string(_font, pp["pos"] + Vector2(1, 1), pp["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 8, Color(0, 0, 0, c.a))
			draw_string(_font, pp["pos"], pp["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 8, c)

func draw_weather_screen(target: CanvasItem, view_size: Vector2, is_storm: bool) -> void:
	if is_storm:
		var rng := RandomNumberGenerator.new()
		rng.seed = _rain_seed
		for _i in range(42):
			var rx := rng.randf_range(0, view_size.x)
			var ry := rng.randf_range(0, view_size.y)
			target.draw_line(Vector2(rx, ry), Vector2(rx + 6, ry + 18), Color(0.75, 0.90, 1.0, 0.35), 1.0)
	if _lightning_alpha > 0.01:
		target.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.92, 0.96, 1.0, _lightning_alpha), true)
