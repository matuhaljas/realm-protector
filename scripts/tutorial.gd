extends CanvasLayer
## First-steps hint at the top of the screen: what to spend coins on to get the base going.
## Steps only move forward; when the last one is done the banner says so and fades away for good.

const FADE := 0.4
const DONE_HOLD := 4.0

## [text, done check, where to point (group or "" for none)], in order.
var steps := [
	["Hold E at the broken town center to rebuild it", _town_built, "town_center"],
	["Tap E to drop a coin near a vagrant in the forest to recruit them", _has_villager, "vagrant"],
	["Pay the tool stand: a villager takes the hammer and becomes a builder", _has_job.bind("builder"), "tool"],
	["Pay the weapon stand: a villager takes the weapon and becomes a guard", _has_job.bind("guard"), "weapon"],
	["Build up a wall on each side before nightfall", _wall_built, "wall"],
]
var step := 0
var label := Label.new()
var panel := PanelContainer.new()


func _ready() -> void:
	layer = 50
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.086, 0.075, 0.122, 0.7)
	box.set_corner_radius_all(4)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", box)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#ffe9a8"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	panel.add_child(label)
	add_child(panel)
	panel.modulate.a = 0.0


func _process(delta: float) -> void:
	if step > steps.size():
		return
	while step < steps.size() and steps[step][1].call():
		step += 1
		panel.pivot_offset = panel.size / 2.0
		Juice.squish(panel, 0.12, 0.3)
	if step == steps.size():
		step += 1
		label.text = "The base is up and running. Keep it growing!"
		var tw := create_tween()
		tw.tween_interval(DONE_HOLD)
		tw.tween_property(panel, "modulate:a", 0.0, FADE)
		return
	label.text = steps[step][0] + _arrow(steps[step][2])
	panel.modulate.a = move_toward(panel.modulate.a, 1.0, delta / FADE)


## "  <-" or "  ->" toward the nearest thing to use, so the player knows which way to walk.
func _arrow(kind: String) -> String:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return ""
	var best: Node2D = null
	for n in _targets(kind):
		if best == null or absf(n.global_position.x - player.global_position.x) < absf(best.global_position.x - player.global_position.x):
			best = n
	if best == null or absf(best.global_position.x - player.global_position.x) < 40:
		return ""
	return "   →" if best.global_position.x > player.global_position.x else "   ←"


func _targets(kind: String) -> Array:
	match kind:
		"town_center", "wall":
			return get_tree().get_nodes_in_group(kind)
		"vagrant":
			return _npcs("vargrant")
		"tool", "weapon":
			var job := "builder" if kind == "tool" else "guard"
			return get_tree().get_nodes_in_group("stand").filter(func(s): return s.job_scene and s.job_scene.resource_path.contains(job))
	return []


## NPCs made from scenes/<name>.tscn.
func _npcs(scene: String) -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n): return n.scene_file_path.get_file().get_basename() == scene)


func _town_built() -> bool:
	return Building.town_level(get_tree()) >= 1


func _has_villager() -> bool:
	return not (_npcs("villager") + _npcs("builder") + _npcs("guard")).is_empty()


func _has_job(job: String) -> bool:
	return not _npcs(job).is_empty()


## Any wall that is more than the starting wall.tscn marker.
func _wall_built() -> bool:
	return get_tree().get_nodes_in_group("wall").any(func(w): return w.scene_file_path != "res://scenes/wall.tscn")
