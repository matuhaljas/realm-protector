class_name Juice
## Small feel effects shared by the player, buildings, coins and the HUD purse.

const GOLD := Color(1.0, 0.84, 0.3)


## Squash-and-stretch wobble on a Node2D or Control. `amount` 0.2 = 20 % wider and flatter at
## the start, then it springs back. With `bottom_h` (sprite height in its own pixels) the bottom
## edge of a centered sprite stays put, so buildings squish into the ground instead of floating.
static func squish(node: CanvasItem, amount := 0.2, time := 0.3, bottom_h := 0.0) -> void:
	if not node.has_meta("juice_base"):
		node.set_meta("juice_base", node.get("scale"))
	if node.has_meta("juice_tw"):
		var old: Tween = node.get_meta("juice_tw")
		if old.is_valid():
			old.kill()
	var base: Vector2 = node.get_meta("juice_base")
	var set_at := func(t: float) -> void:
		var f := (1.0 - t) * (1.0 - t) * cos(t * PI * 3.0) * amount
		var s := base * Vector2(1.0 + f, 1.0 - f)
		node.set("scale", s)
		if bottom_h > 0:
			node.set("offset", Vector2(0, bottom_h / 2.0 * (base.y / s.y - 1.0)))
	var tw := node.create_tween()
	tw.tween_method(set_at, 0.0, 1.0, time)
	node.set_meta("juice_tw", tw)


## Squish an AnimatedSprite2D around its bottom edge (buildings standing on the ground).
static func squish_planted(sprite: AnimatedSprite2D, amount := 0.15, time := 0.35) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	squish(sprite, amount, time, float(tex.get_height()) if tex else 0.0)


## A one-shot puff of little squares at `at` (global), freed when done.
static func burst(parent: Node, at: Vector2, color := GOLD, count := 8, speed := 70.0) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.5
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 250)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	p.z_index = 20
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)


## Short camera shake on the active 2D camera.
static func shake(from: Node, strength := 3.0, time := 0.25) -> void:
	var cam := from.get_viewport().get_camera_2d()
	if cam == null:
		return
	var jolt := func(t: float) -> void:
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - t)
	var tw := cam.create_tween()
	tw.tween_method(jolt, 0.0, 1.0, time)
	tw.tween_callback(func() -> void: cam.offset = Vector2.ZERO)


static var _glow_tex: GradientTexture2D


## A soft coloured light on `node` that only shows at night: day_night.gd sets the energy of
## every "night_glow" light from its darkness. `radius` in world px, `offset` in the node's px.
static func glow(node: Node2D, color: Color, radius := 40.0, offset := Vector2.ZERO, strength := 1.0) -> PointLight2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
	var light := PointLight2D.new()
	light.texture = _glow_tex
	light.texture_scale = radius * 2.0 / _glow_tex.width / node.scale.x
	light.color = color
	light.position = offset
	light.energy = 0.0
	light.set_meta("strength", strength)
	light.add_to_group("night_glow")
	node.add_child(light)
	return light
