extends Control
## HUD coin purse: the player's coins as little physics coins inside a see-through purse.
## New coins drop in through the opening, spent coins are taken off the top of the pile.
## Runs in its own SubViewport + World2D, so these coins never touch the game world.

## Inner edge of the purse (open at the top), from the art generator, in purse pixels.
const WALL := [6, 0, 8, 2, 10, 4, 11, 6, 11, 8, 11, 10, 10, 12, 9, 14, 8, 16, 7, 18, 6, 20, 5, 22, 5, 24, 4, 26, 4, 28, 4, 30, 3, 32, 3, 34, 3, 36, 3, 38, 3, 40, 3, 42, 3, 44, 4, 46, 5, 48, 6, 50, 8, 52, 10, 54, 10, 53, 18, 53, 18, 54, 20, 52, 22, 50, 23, 48, 24, 46, 25, 44, 25, 42, 25, 40, 25, 38, 25, 36, 25, 34, 25, 32, 24, 30, 24, 28, 24, 26, 23, 24, 23, 22, 22, 20, 21, 18, 20, 16, 19, 14, 18, 12, 17, 10, 17, 8, 17, 6, 18, 4, 20, 2, 22, 0]
const PURSE_SIZE := Vector2i(28, 56)
const HEADROOM := 18 # room above the purse for the pile
const VIEW := Vector2i(PURSE_SIZE.x + 12, PURSE_SIZE.y + HEADROOM + 1)
const PURSE_AT := Vector2(6, HEADROOM) # top-left of the purse art in the viewport
const MOUTH_X := PURSE_SIZE.x / 2.0 # opening center, in purse pixels
const COIN_FRAMES := preload("res://assets/sprites/purse_coins.png") # 8 frames of 9x9: 0-4 gold, 5-7 silver
const SILVER_CHANCE := 0.2
const COIN_RADIUS := 2.6 # smaller than the 9 px art, so neighbouring coins overlap
const BACK_TEX := preload("res://assets/sprites/purse_back.png")
const FRONT_TEX := preload("res://assets/sprites/purse_front.png")
const DROP_EVERY := 0.12 # seconds between coins; slow enough for the single-file neck
const SHOW_AFTER := 3.0 # seconds the purse stays visible after the last coin moved
const FADE := 0.2 # seconds to fade in or out

@export var view_scale := 2
@export var gravity := 300.0

var target := 0
var show_time := 0.0
var drop_timer := 0.0
var viewport := SubViewport.new()
var coins := Node2D.new()


func _ready() -> void:
	modulate.a = 0.0
	var box := SubViewportContainer.new()
	box.scale = Vector2.ONE * view_scale
	box.size = VIEW
	add_child(box)
	# pinned to the top-left corner of the screen
	offset_left = 10
	offset_top = 4
	offset_right = 10 + VIEW.x * view_scale
	offset_bottom = 4 + VIEW.y * view_scale
	pivot_offset = Vector2(VIEW * view_scale) / 2.0

	viewport.size = VIEW
	viewport.transparent_bg = true
	viewport.world_2d = World2D.new()
	PhysicsServer2D.area_set_param(viewport.world_2d.space, PhysicsServer2D.AREA_PARAM_GRAVITY, gravity)
	box.add_child(viewport)

	var back := _sprite(BACK_TEX)
	back.z_index = -1
	viewport.add_child(back)
	var walls := StaticBody2D.new()
	walls.add_child(_segments(WALL, PURSE_AT))
	# invisible floor and sides, so a coin that rolls off the pile stays in view
	walls.add_child(_segments([0, 0, 0, VIEW.y - 1, VIEW.x, VIEW.y - 1, VIEW.x, 0], Vector2.ZERO))
	viewport.add_child(walls)
	viewport.add_child(coins)
	var front := _sprite(FRONT_TEX)
	front.z_index = 10
	viewport.add_child(front)


func _sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = PURSE_AT
	return s


## An open chain of wall segments through the points (flat x, y list).
func _segments(xy: Array, offset: Vector2) -> CollisionShape2D:
	var seg := PackedVector2Array()
	for i in range(0, xy.size() - 2, 2):
		seg.append(Vector2(xy[i], xy[i + 1]) + offset)
		seg.append(Vector2(xy[i + 2], xy[i + 3]) + offset)
	var shape := ConcavePolygonShape2D.new()
	shape.segments = seg
	var c := CollisionShape2D.new()
	c.shape = shape
	return c


func set_count(n: int) -> void:
	if n < target:
		Juice.squish(self, 0.15, 0.3) # the purse flinches when coins are spent
	target = n
	# spent coins come off the top of the pile right away
	while coins.get_child_count() > target:
		var top: Node2D = coins.get_children().reduce(func(a, b): return a if a.position.y < b.position.y else b)
		coins.remove_child(top)
		top.queue_free()
		show_time = SHOW_AFTER


func _process(delta: float) -> void:
	# Visible while coins move (and SHOW_AFTER s after), or while the player touches something usable.
	show_time = maxf(show_time - delta, 0)
	var player = get_tree().get_first_node_in_group("player")
	var wanted: bool = show_time > 0 or (player != null and player.focus != null)
	modulate.a = move_toward(modulate.a, 1.0 if wanted else 0.0, delta / FADE)

	_return_strays()
	if coins.get_child_count() >= target:
		return
	drop_timer -= delta
	if drop_timer <= 0:
		drop_timer = DROP_EVERY
		_drop_coin()


## A coin that bounced off the lip and fell down beside the purse goes back to the mouth.
func _return_strays() -> void:
	for c: RigidBody2D in coins.get_children():
		var beside := c.position.x < PURSE_AT.x or c.position.x > PURSE_AT.x + PURSE_SIZE.x
		if beside and c.position.y > PURSE_AT.y + 4:
			c.position = _mouth()
			c.linear_velocity = Vector2.ZERO


func _mouth() -> Vector2:
	return Vector2(PURSE_AT.x + MOUTH_X + randf_range(-0.5, 0.5), 3)


func _drop_coin() -> void:
	var body := RigidBody2D.new()
	body.angular_velocity = randf_range(-8, 8) # tumbles, so coins land at different angles
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.45
	body.physics_material_override.bounce = 0.0
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = COIN_RADIUS
	body.add_child(shape)
	var s := Sprite2D.new()
	s.texture = COIN_FRAMES
	s.hframes = 8
	s.frame = randi_range(5, 7) if randf() < SILVER_CHANCE else randi_range(0, 4)
	s.z_index = randi_range(0, 3) # newer coins do not always cover older ones
	body.add_child(s)
	body.position = _mouth() # single file down the narrow neck
	coins.add_child(body)
	show_time = SHOW_AFTER
