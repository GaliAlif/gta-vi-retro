class_name StatusOverlay
extends ColorRect

## Pixel-styled WASTED / BUSTED / PAUSE / M6 ENDING A vs B overlay (640x360).

signal resume_pressed
signal restart_pressed
signal ending_chosen(choice: String)

var _title: Label
var _body: Label
var _btn_a: Button
var _btn_b: Button
var _btn_resume: Button
var _font: Font

func _ready() -> void:
	visible = false
	color = Color(0.04, 0.03, 0.09, 0.86)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	var vb := VBoxContainer.new()
	vb.position = Vector2(110, 96)
	vb.custom_minimum_size = Vector2(420, 170)
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font != null:
		_title.add_theme_font_override("font", _font)
		_title.add_theme_font_size_override("font_size", 16)
	vb.add_child(_title)

	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font != null:
		_body.add_theme_font_override("font", _font)
		_body.add_theme_font_size_override("font_size", 8)
	vb.add_child(_body)

	_btn_resume = Button.new()
	_btn_resume.text = "CONTINUE"
	_style_btn(_btn_resume)
	_btn_resume.pressed.connect(func(): visible = false; resume_pressed.emit())
	vb.add_child(_btn_resume)

	_btn_a = Button.new()
	_btn_a.text = "ENDING A: BROADCAST 4625 (+$30,000)"
	_btn_a.visible = false
	_style_btn(_btn_a)
	_btn_a.pressed.connect(func(): visible = false; ending_chosen.emit("A"))
	vb.add_child(_btn_a)

	_btn_b = Button.new()
	_btn_b.text = "ENDING B: SELL FRAME #13 (+$50,000)"
	_btn_b.visible = false
	_style_btn(_btn_b)
	_btn_b.pressed.connect(func(): visible = false; ending_chosen.emit("B"))
	vb.add_child(_btn_b)

func _style_btn(b: Button) -> void:
	if _font != null:
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 8)

func show_card(title: String, body: String, tint: Color = Color(0.04, 0.03, 0.09, 0.86), show_endings: bool = false) -> void:
	color = tint
	_title.text = title.to_upper()
	_body.text = body.to_upper()
	_btn_resume.visible = not show_endings
	_btn_a.visible = show_endings
	_btn_b.visible = show_endings
	visible = true
