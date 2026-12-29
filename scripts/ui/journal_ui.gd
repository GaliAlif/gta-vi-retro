class_name JournalUI
extends PanelContainer

## [J] Story & exploration journal: clues, duo_trust, SM-A/SM-B hints, collectibles.

var _label: RichTextLabel

func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(560, 420)
	position = Vector2(360, 140)
	var vb := VBoxContainer.new()
	add_child(vb)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.custom_minimum_size = Vector2(520, 360)
	vb.add_child(_label)
	var close_b := Button.new()
	close_b.text = "CLOSE [J]"
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

func refresh() -> void:
	var txt := "[b]FREQUENCY 4625 — JOURNAL[/b]\n"
	txt += "DUO TRUST: %d/10 (%s)\n" % [GameState.duo_trust, StoryData.get_trust_tier(GameState.duo_trust)]
	txt += "HEISTS: %d/6 | TOWERS: %d/8 | STASHES: %d/15 | STUNTS: %d/12\n\n" % [
		GameState.completed_heists.size(),
		GameState.collected_towers.size(),
		GameState.collected_stashes.size(),
		GameState.completed_stunts.size(),
	]
	txt += "[b]CLUES COLLECTED:[/b]\n"
	if GameState.clues.is_empty():
		txt += "- None yet. Visit Ocean View Diner (Vice Beach S).\n"
	else:
		for c in GameState.clues:
			txt += "- %s\n" % StoryData.CLUES.get(c, c)
	txt += "\n[b]SIDE MYSTERIES:[/b]\n"
	if "M1" in GameState.completed_heists:
		txt += "- %s (%d/3)\n" % [StoryData.SIDE_MYSTERY_HINTS["SM-A"], GameState.sm_a_cases.size()]
	if "M2" in GameState.completed_heists:
		txt += "- %s (%s)\n" % [StoryData.SIDE_MYSTERY_HINTS["SM-B"], "DONE" if GameState.sm_b_done else "ACTIVE"]
	if not GameState.badges.is_empty():
		txt += "\n[b]BADGES:[/b] %s\n" % ", ".join(GameState.badges)
	_label.text = txt
