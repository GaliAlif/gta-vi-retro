class_name JournalUI
extends PanelContainer

## Pixel-styled [J] Story & exploration journal: clues, duo_trust, SM-A/SM-B hints, collectibles.

var _label: RichTextLabel
var _font: Font

func _ready() -> void:
	visible = false
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.11, 0.95)
	sb.border_color = Color(0.0, 0.94, 1.0)
	sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(520, 290)
	position = Vector2(60, 35)
	var vb := VBoxContainer.new()
	add_child(vb)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = false
	if _font != null:
		_label.add_theme_font_override("normal_font", _font)
		_label.add_theme_font_size_override("normal_font_size", 8)
	_label.custom_minimum_size = Vector2(490, 240)
	vb.add_child(_label)
	var close_b := Button.new()
	close_b.text = "CLOSE [J]"
	if _font != null:
		close_b.add_theme_font_override("font", _font)
		close_b.add_theme_font_size_override("font_size", 8)
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

func refresh() -> void:
	var txt := "FREQUENCY 4625 — JOURNAL\n"
	txt += "DUO TRUST: %d/10 (%s)\n" % [GameState.duo_trust, StoryData.get_trust_tier(GameState.duo_trust)]
	txt += "HEISTS:%d/6  TOWERS:%d/8  STASH:%d/15  STUNTS:%d/12\n\n" % [
		GameState.completed_heists.size(),
		GameState.collected_towers.size(),
		GameState.collected_stashes.size(),
		GameState.completed_stunts.size(),
	]
	txt += "CLUES COLLECTED:\n"
	if GameState.clues.is_empty():
		txt += "- NONE YET. VISIT OCEAN VIEW DINER (SOUTH).\n"
	else:
		for c in GameState.clues:
			txt += "- %s\n" % str(StoryData.CLUES.get(c, c)).to_upper()
	txt += "\nSIDE MYSTERIES:\n"
	if "M1" in GameState.completed_heists:
		txt += "- %s (%d/3)\n" % [str(StoryData.SIDE_MYSTERY_HINTS["SM-A"]).to_upper(), GameState.sm_a_cases.size()]
	if "M2" in GameState.completed_heists:
		txt += "- %s (%s)\n" % [str(StoryData.SIDE_MYSTERY_HINTS["SM-B"]).to_upper(), "DONE" if GameState.sm_b_done else "ACTIVE"]
	if not GameState.badges.is_empty():
		txt += "\nBADGES: %s\n" % (", ".join(GameState.badges)).to_upper()
	_label.text = txt
