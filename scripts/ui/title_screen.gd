class_name TitleScreen
extends Control

## Retro neon title screen over live rotating Mini-Leonida camera.

signal play_pressed
signal reset_pressed
signal quit_pressed

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.position = Vector2(460, 210)
	vb.custom_minimum_size = Vector2(360, 260)
	add_child(vb)

	var t := Label.new()
	t.text = "VICE BEACH '26\nMINI-LEONIDA"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 40)
	t.add_theme_color_override("font_color", Color(1.0, 0.30, 0.68))
	t.add_theme_color_override("font_outline_color", Color(0.0, 0.94, 1.0))
	t.add_theme_constant_override("outline_size", 4)
	vb.add_child(t)

	var sub := Label.new()
	sub.text = "FREQUENCY 4625  •  7 BIOMES  •  5★ WANTED"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	vb.add_child(sub)

	var b_play := Button.new()
	b_play.text = "PLAY"
	b_play.pressed.connect(func(): play_pressed.emit())
	vb.add_child(b_play)

	var b_reset := Button.new()
	b_reset.text = "RESET SAVE"
	b_reset.pressed.connect(func(): reset_pressed.emit())
	vb.add_child(b_reset)

	var b_quit := Button.new()
	b_quit.text = "QUIT"
	b_quit.pressed.connect(func(): quit_pressed.emit())
	vb.add_child(b_quit)
