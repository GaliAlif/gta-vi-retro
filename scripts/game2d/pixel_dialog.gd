class_name PixelDialog
extends CanvasLayer

## Pixel-art story cutscene & conversation box with 48x48 expressive portraits,
## neon frame, portrait bob, typewriter text, audio blips, and multi-line queue.

signal queue_finished

var active: bool = false
var _queue: Array[Dictionary] = [] # {speaker, portrait, text, color}
var _cur_idx: int = 0
var _shown_chars: float = 0.0
var _blip_cd: float = 0.0
var _portraits: Dictionary = {}
var _font: Font
var _panel: Control
var _done_callback: Callable = Callable()

func _ready() -> void:
	layer = 30
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	for pid in ["lucia", "jason", "max_zero", "chief_red", "vance", "uncle_bob", "clerk", "crypto_razz", "jane_vesper"]:
		var p := "res://assets/sprites/portrait_%s.png" % pid
		if ResourceLoader.exists(p):
			_portraits[pid] = load(p) as Texture2D
	_panel = _DialogDrawer.new(self)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)

func play_lines(lines: Array, on_done: Callable = Callable()) -> void:
	if lines.is_empty():
		return
	_queue.clear()
	for l in lines:
		_queue.append(l)
	_cur_idx = 0
	_shown_chars = 0.0
	_done_callback = on_done
	active = true
	_panel.visible = true
	GameState.ui_modal_open = true

func advance() -> void:
	if not active:
		return
	var line: Dictionary = _queue[_cur_idx]
	var full_len := str(line.get("text", "")).length()
	if int(_shown_chars) < full_len:
		_shown_chars = float(full_len)
		return
	_cur_idx += 1
	if _cur_idx >= _queue.size():
		active = false
		_panel.visible = false
		var cb := _done_callback
		_done_callback = Callable()
		queue_finished.emit()
		if cb.is_valid():
			cb.call()
	else:
		_shown_chars = 0.0
		RadioAudio.play_sfx("sfx_ui_click", -8.0, 1.2)

func _process(delta: float) -> void:
	if not active:
		return
	var line: Dictionary = _queue[_cur_idx]
	var full_len := str(line.get("text", "")).length()
	if int(_shown_chars) < full_len:
		_shown_chars = minf(float(full_len), _shown_chars + delta * 42.0)
		_blip_cd -= delta
		if _blip_cd <= 0.0:
			_blip_cd = 0.075
			var pk := str(line.get("portrait", "lucia"))
			if pk == "max_zero":
				RadioAudio.play_sfx("sfx_static_glitch" if randf() < 0.25 else "sfx_ui_click", -18.0, randf_range(0.62, 1.72))
			else:
				var pitch := 1.45 if pk == "lucia" else (0.78 if pk in ["vance", "chief_red"] else (1.05 if pk == "uncle_bob" else (1.32 if pk == "crypto_razz" else 1.18)))
				RadioAudio.play_sfx("sfx_ui_click", -16.0, pitch + randf_range(-0.08, 0.08))
	_panel.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("handbrake") or event.is_action_pressed("interact"):
		advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		advance()
		get_viewport().set_input_as_handled()

class _DialogDrawer extends Control:
	var owner_ref: PixelDialog
	func _init(o: PixelDialog) -> void:
		owner_ref = o
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			owner_ref.advance()
	func _draw() -> void:
		if not owner_ref.active or owner_ref._queue.is_empty():
			return
		var line: Dictionary = owner_ref._queue[owner_ref._cur_idx]
		var box := Rect2(20, 266, 600, 78)
		# Dark pixel frame with double neon border
		draw_rect(Rect2(box.position - Vector2(2, 2), box.size + Vector2(4, 4)), Color(0.04, 0.02, 0.08, 0.96), true)
		var accent: Color = line.get("color", Color(0.0, 0.94, 1.0))
		draw_rect(box, accent, false, 2.0)
		draw_rect(Rect2(box.position + Vector2(2, 2), box.size - Vector2(4, 4)), Color(0.08, 0.05, 0.16, 0.95), true)
		# Portrait 48x48 (scaled crisp 64x64 with talking bob)
		var pkey: String = str(line.get("portrait", "lucia"))
		var bob := sin(Time.get_ticks_msec() * 0.018) * 1.5 if int(owner_ref._shown_chars) < str(line.get("text", "")).length() else 0.0
		var prect := Rect2(box.position.x + 8, box.position.y + 7 + bob, 64, 64)
		if owner_ref._portraits.has(pkey):
			draw_texture_rect(owner_ref._portraits[pkey], prect, false)
			if pkey == "max_zero":
				for sy in range(int(prect.position.y), int(prect.end.y), 4):
					draw_line(Vector2(prect.position.x, sy), Vector2(prect.end.x, sy), Color(0.0, 1.0, 1.0, 0.22), 1.0)
		draw_rect(prect, accent, false, 1.0)
		# Speaker name + typewriter text wrapped cleanly
		if owner_ref._font != null:
			var spk: String = str(line.get("speaker", "???")).to_upper()
			draw_string(owner_ref._font, Vector2(box.position.x + 82, box.position.y + 18), spk, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, accent)
			var full_txt: String = str(line.get("text", "")).to_upper()
			var shown := full_txt.substr(0, int(owner_ref._shown_chars))
			var words := shown.split(" ")
			var rows: Array[String] = []
			var cur := ""
			for w in words:
				if (cur + " " + w).length() > 78:
					rows.append(cur)
					cur = w
				else:
					cur = w if cur == "" else (cur + " " + w)
			if cur != "":
				rows.append(cur)
			for i in range(mini(4, rows.size())):
				draw_string(owner_ref._font, Vector2(box.position.x + 82, box.position.y + 34 + i * 11), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.96, 0.96, 0.98))
			# Blinking prompt arrow
			if fmod(Time.get_ticks_msec() * 0.005, 2.0) < 1.0:
				draw_string(owner_ref._font, Vector2(box.end.x - 98, box.end.y - 8), "[SPACE] NEXT >", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.92, 0.30))
