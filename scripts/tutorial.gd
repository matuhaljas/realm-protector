extends CanvasLayer
## First-steps hint at the top of the screen: what to spend coins on to get the base going.
## Steps only move forward; when the last one is done the banner says so and fades away for good.

const FADE := 0.4
const DONE_HOLD := 4.0
## Pointer to the current target: pinned to the screen edge while the target is off screen,
## bobbing above it once it is on screen. Hidden when the player is this close (world px).
const ARRIVED := 40.0
const EDGE_MARGIN := 24.0 # screen px from the edge, and the on-screen test
const ABOVE := 10.0 # gap between the target's top and the arrow tip
const BOB := 4.0
const ARROW_FILL := Color("#ffe9a8") # same as the banner text
const ARROW_OUTLINE := Color.BLACK

## [text, done check, where to point (group or "" for none)], in order.
var steps := [
	["Your colony ship crash-landed. Rebuild the outpost before the rift opens at night", _intro_read, ""],
	["Hold E at the wrecked command core to reboot it", _town_built, "town_center"],
	["Tap E to drop a credit near a drifter in the forest to hire them", _has_villager, "vagrant"],
	["Pay the tool stand: a colonist takes the welder and becomes an engineer", _has_job.bind("builder"), "tool"],
	["Pay the weapon stand: a colonist takes the blaster and becomes a trooper", _has_job.bind("guard"), "weapon"],
	["Raise a barrier on each side before nightfall", _wall_built, "wall"],
]
var step := 0
var label := Label.new()
var panel := PanelContainer.new()
var arrow := Node2D.new()
var bob_time := 0.0
var elapsed := 0.0
const INTRO_TIME := 6.0 # seconds the story line stays up before the first real step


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
	arrow.visible = false
	arrow.draw.connect(_draw_arrow)
	add_child(arrow)


func _process(delta: float) -> void:
	if step > steps.size():
		arrow.visible = false
		return
	while step < steps.size() and steps[step][1].call():
		step += 1
		panel.pivot_offset = panel.size / 2.0
		Juice.squish(panel, 0.12, 0.3)
	if step == steps.size():
		step += 1
		label.text = "The outpost is online. Keep it growing!"
		var tw := create_tween()
		tw.tween_interval(DONE_HOLD)
		tw.tween_property(panel, "modulate:a", 0.0, FADE)
		arrow.visible = false
		return
	label.text = steps[step][0]
	panel.modulate.a = move_toward(panel.modulate.a, 1.0, delta / FADE)
	bob_time += delta
	elapsed += delta
	_place_arrow(steps[step][2])


## The nearest thing to use, so the player knows which way to walk.
func _place_arrow(kind: String) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var best: Node2D = null
	if player:
		for n in _targets(kind):
			if best == null or absf(n.global_position.x - player.global_position.x) < absf(best.global_position.x - player.global_position.x):
				best = n
	arrow.visible = best != null and absf(best.global_position.x - player.global_position.x) >= ARRIVED
	if not arrow.visible:
		return
	arrow.modulate.a = panel.modulate.a
	# World to screen: this CanvasLayer draws in screen space, the camera is in the canvas transform.
	var screen := get_viewport().get_visible_rect().size
	var top := get_viewport().get_canvas_transform() * _top_of(best)
	var bob := sin(bob_time * 5.0) * BOB
	if top.x < EDGE_MARGIN or top.x > screen.x - EDGE_MARGIN:
		# Off screen: stick to that edge, pointing out toward the target, nudging sideways.
		var side := -1.0 if top.x < EDGE_MARGIN else 1.0
		arrow.rotation = -PI / 2 * side
		arrow.position = Vector2(EDGE_MARGIN if side < 0 else screen.x - EDGE_MARGIN,
				clampf(top.y, EDGE_MARGIN, screen.y - EDGE_MARGIN)) + Vector2(side * bob, 0)
	else:
		# On screen: point down at the target from just above it.
		arrow.rotation = 0.0
		arrow.position = Vector2(top.x, maxf(top.y - ABOVE + bob, EDGE_MARGIN))
	arrow.queue_redraw()


## World position of the top middle of a target's sprite.
func _top_of(n: Node2D) -> Vector2:
	var sprite := n.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return n.global_position
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var half := (tex.get_height() / 2.0 if tex else 0.0) * sprite.global_scale.y
	return sprite.global_position + Vector2(0, -half) # all target sprites are centered


## Arrow pointing down (+y), tip at the node's origin; rotation turns it toward the edge.
func _draw_arrow() -> void:
	var head := PackedVector2Array([Vector2(0, 0), Vector2(-9, -10), Vector2(-3, -10),
			Vector2(-3, -20), Vector2(3, -20), Vector2(3, -10), Vector2(9, -10)])
	arrow.draw_colored_polygon(head, ARROW_FILL)
	head.append(head[0])
	arrow.draw_polyline(head, ARROW_OUTLINE, 2.0)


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


func _intro_read() -> bool:
	return elapsed >= INTRO_TIME or _town_built()


func _town_built() -> bool:
	return Building.town_level(get_tree()) >= 1


func _has_villager() -> bool:
	return not (_npcs("villager") + _npcs("builder") + _npcs("guard")).is_empty()


func _has_job(job: String) -> bool:
	return not _npcs(job).is_empty()


## Any wall that is more than the starting wall.tscn marker.
func _wall_built() -> bool:
	return get_tree().get_nodes_in_group("wall").any(func(w): return w.scene_file_path != "res://scenes/wall.tscn")
