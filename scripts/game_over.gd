extends CanvasLayer
## Game-over screen: an enemy carried the lifegem through a portal. Pauses the game;
## R starts the map again.


func _ready() -> void:
	add_to_group("game_over")
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS # keeps working while the game is paused
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.08, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var text := Label.new()
	text.text = "THE OUTPOST HAS FALLEN\n\nPress R to try again"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 32)
	text.add_theme_color_override("font_color", Color("#ff3b3b"))
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(text)


func game_over() -> void:
	visible = true
	get_tree().paused = true


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key and key.pressed and key.physical_keycode == KEY_R:
		get_tree().paused = false
		get_tree().reload_current_scene()
