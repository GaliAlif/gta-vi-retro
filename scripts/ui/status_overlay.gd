class_name StatusOverlay
extends ColorRect

## Displays WASTED / BUSTED / PAUSE / STORY BEAT / M6 ENDING A vs B cards.

signal resume_pressed
signal restart_pressed
signal ending_chosen(choice: String)

var _title: Label
var _body: Label
var _btn_a: Button
var _btn_b: Button
var _btn_resume: Button

func _ready() -> void:
	visible = false
	color = Color(0.04, 0.04, 0.08, 0.78)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.position = Vector2(360, 220)
	vb.custom_minimum_size = Vector2(560, 260)
	add_child(vb)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 32)
	vb.add_child(_title)

	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_body)

	_btn_resume = Button.new()
	_btn_resume.text = "CONTINUE"
	_btn_resume.pressed.connect(func(): visible = false; resume_pressed.emit())
	vb.add_child(_btn_resume)

	_btn_a = Button.new()
	_btn_a.text = "ENDING A: BROADCAST 4625 (+$30,000)"
	_btn_a.visible = false
	_btn_a.pressed.connect(func(): visible = false; ending_chosen.emit("A"))
	vb.add_child(_btn_a)

	_btn_b = Button.new()
	_btn_b.text = "ENDING B: SELL FRAME #13 (+$50,000)"
	_btn_b.visible = false
	_btn_b.pressed.connect(func(): visible = false; ending_chosen.emit("B"))
	vb.add_child(_btn_b)

func show_card(title: String, body: String, tint: Color = Color(0.04, 0.04, 0.08, 0.78), show_endings: bool = false) -> void:
	color = tint
	_title.text = title
	_body.text = body
	_btn_resume.visible = not show_endings
	_btn_a.visible = show_endings
	_btn_b.visible = show_endings
	visible = true
