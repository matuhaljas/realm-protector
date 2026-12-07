extends CharacterBody2D


const WALK_SPEED := 150.0
## Hold Shift to sprint. Stamina lasts SPRINT_TIME seconds and refills at the same rate.
const SPRINT_SPEED := 250.0
const SPRINT_TIME := 5.0
## After stamina runs out, sprint starts again only at this much stamina, so holding Shift
## at 0 does not switch between walk and sprint every frame.
const SPRINT_RESTART := 1.0

## Coins the purse holds. Coins over this fall out of the player.
const CAPACITY := 40
const COIN_SCENE := preload("res://scenes/coin.tscn")
const LIFEGEM_SCENE := preload("res://scenes/lifegem.tscn")
## Without the lifegem the hover platform runs in low power: walk and sprint at this factor.
const LOW_POWER_SPEED := 0.5
## Seconds after an enemy hit in which more hits do nothing.
const HIT_COOLDOWN := 1.0
## Speed gained / lost per second, so starting and stopping glide instead of snapping.
const ACCEL := 1100.0
const DECEL := 1400.0
## Half the collider width (24 px * 1.5 scale): keeps the whole player over the ground.
const HALF_WIDTH := 18.0
const SPRITE_Y := -18.0
## Stamina bar over the head, in world pixels (same pixel style as the wall HP bar).
const BAR_WIDTH := 20.0
const BAR_Y := -40.0 # player-local, just above the sprite
const BAR_FRAME := Color("#16131f")
const BAR_FULL := Color("#e8c547")
const BAR_TIRED := Color("#d94a3a") # after running out, until sprint is allowed again
const BAR_EMPTY := Color("#3a3a44")

var coins := 3 # testing-phase start
var stamina := SPRINT_TIME
var exhausted := false
var has_lifegem := true
var hit_cooldown := 0.0
## Buildings and trees the player overlaps. They add and remove themselves.
var nearby: Array[Area2D] = []
## The one that shows its slots and takes coins: the usable one nearest along x.
var focus: Area2D = null
## Seconds E has been held (game time, like the building's pay timer); below 0 = E is up.
## A release before Building.PAY_DELAY is a tap.
var e_held := -1.0
## Left and right end of the ground (global x). The player cannot hover past them.
var map_left := -INF
var map_right := INF
var bob_time := 0.0
## Manning the town hall mortar (mortar.gd): no moving, no coin drops.
var docked := false
## Shown only while stamina is below full.
var stamina_bar := Node2D.new()


func _ready() -> void:
	add_coins(0)
	stamina_bar.position.y = BAR_Y
	stamina_bar.scale = Vector2.ONE / scale # 1 unit = 1 world pixel whatever the player's scale
	stamina_bar.visible = false
	stamina_bar.draw.connect(_draw_stamina)
	add_child(stamina_bar)
	var ground := get_parent().get_node_or_null("TileMapLayer") as TileMapLayer
	if ground:
		var cells := ground.get_used_rect()
		var half_tile := ground.tile_set.tile_size.x / 2.0
		map_left = ground.to_global(ground.map_to_local(cells.position)).x - half_tile
		map_right = ground.to_global(ground.map_to_local(cells.end - Vector2i.ONE)).x + half_tile
		var cam := get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = int(map_left)
			cam.limit_right = int(map_right)


func add_coins(n: int) -> void:
	coins += n
	if n != 0:
		Juice.squish($AnimatedSprite2D, 0.18 if n < 0 else 0.1, 0.3)
	if coins > CAPACITY:
		for i in coins - CAPACITY:
			_drop_coin()
		coins = CAPACITY
	$HUD/CoinPurse.set_count(coins)


## A coin falls out of the player: tossed up and sideways, and not picked up again for a moment.
func _drop_coin() -> void:
	_toss(COIN_SCENE.instantiate())


## Throw a coin or the lifegem out of the player; it cannot be picked up for 1 s.
func _toss(thing: RigidBody2D) -> void:
	thing.pickup_delay = 1.0
	get_parent().add_child.call_deferred(thing)
	thing.position = global_position + Vector2(0, -30)
	thing.linear_velocity = Vector2(randf_range(-90, 90), randf_range(-220, -150))


## An enemy jumped at the player: lose one coin, or the lifegem when there are no coins.
func hit_by_enemy() -> void:
	if hit_cooldown > 0:
		return
	hit_cooldown = HIT_COOLDOWN
	if coins > 0:
		add_coins(-1)
		_drop_coin()
	elif has_lifegem:
		set_lifegem(false)
		_toss(LIFEGEM_SCENE.instantiate())


## With the lifegem: full speed and normal sprites. Without: low power (half speed, dim platform).
func set_lifegem(on: bool) -> void:
	has_lifegem = on


## Tap E (shorter than Building.PAY_DELAY): drop one coin in front of the player, also next to
## a building. Holding E longer pays the building instead (building.gd).
## The coin is not picked up again until the player has stepped off it once.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.physical_keycode != KEY_E or key.echo:
		return
	if key.pressed:
		e_held = 0.0
		return
	var tap := e_held >= 0 and e_held < Building.PAY_DELAY
	e_held = -1.0
	if tap and coins > 0 and not docked:
		add_coins(-1)
		var coin: RigidBody2D = COIN_SCENE.instantiate()
		coin.wait_for_exit = true
		coin.pickup_delay = 0.3 # lets the overlap check see the player before deciding they stepped off
		var facing := -1.0 if $AnimatedSprite2D.flip_h else 1.0
		get_parent().add_child.call_deferred(coin)
		coin.position = global_position + Vector2(facing * 12, -20)
		coin.linear_velocity = Vector2(facing * randf_range(30, 70), randf_range(-100, -60)) # lands a little differently each time


## Same clock as Building._process, so one E press is either a tap (drop) or a hold (pay), never both.
func _process(delta: float) -> void:
	if e_held >= 0:
		e_held += delta
	hit_cooldown = maxf(hit_cooldown - delta, 0.0)


## Uses up stamina while sprinting, refills it otherwise. True while the player sprints.
# ponytail: hardcoded Shift key, like E; move to an Input Map action if controller support is needed.
func _sprinting(moving: bool, delta: float) -> bool:
	if exhausted and stamina >= SPRINT_RESTART:
		exhausted = false
	var sprinting := moving and not exhausted and stamina > 0 and Input.is_physical_key_pressed(KEY_SHIFT)
	if sprinting:
		stamina = maxf(stamina - delta, 0.0)
		exhausted = stamina == 0.0
	else:
		stamina = minf(stamina + delta, SPRINT_TIME)
	return sprinting


## 1 px dark frame around a fill that shrinks from the right.
func _draw_stamina() -> void:
	var x := -BAR_WIDTH / 2.0
	stamina_bar.draw_rect(Rect2(x - 1, -1, BAR_WIDTH + 2, 4), BAR_FRAME)
	stamina_bar.draw_rect(Rect2(x, 0, BAR_WIDTH, 2), BAR_EMPTY)
	stamina_bar.draw_rect(Rect2(x, 0, BAR_WIDTH * stamina / SPRINT_TIME, 2), BAR_TIRED if exhausted else BAR_FULL)


func _physics_process(delta: float) -> void:
	# Gravity keeps the player on the ground.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Arrow keys (ui_left/right) or A/D. Physical keys, so A/D sit in the same place on AZERTY.
	var direction := clampf(Input.get_axis("ui_left", "ui_right")
			+ float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), -1.0, 1.0)
	if docked:
		direction = 0.0 # the arrow keys aim the mortar
	var sprinting := _sprinting(direction != 0, delta)
	stamina_bar.visible = stamina < SPRINT_TIME
	if stamina_bar.visible:
		stamina_bar.queue_redraw()
	var power := 1.0 if has_lifegem else LOW_POWER_SPEED
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	if direction:
		var target := direction * (SPRINT_SPEED if sprinting else WALK_SPEED) * power
		velocity.x = move_toward(velocity.x, target, ACCEL * delta)
		sprite.flip_h = direction < 0 # keeps the last facing when the player stops
	else:
		velocity.x = move_toward(velocity.x, 0, DECEL * delta)

	move_and_slide()
	# The ground ends: stop at the edge instead of hovering off the map.
	var x := clampf(global_position.x, map_left + HALF_WIDTH, map_right - HALF_WIDTH)
	if x != global_position.x:
		global_position.x = x
		velocity.x = 0
	sprite.play(("move" if absf(velocity.x) > 5 else "idle") + ("" if has_lifegem else "_low"))
	# Hover platform: a gentle bob, and a lean into the direction of travel.
	bob_time += delta
	sprite.position.y = SPRITE_Y + sin(bob_time * 4.0) * 1.0
	sprite.rotation = lerpf(sprite.rotation, velocity.x / SPRINT_SPEED * 0.08, 10 * delta)

	focus = null
	for n in nearby:
		if not docked and n.can_interact() and (focus == null or absf(n.global_position.x - global_position.x) < absf(focus.global_position.x - global_position.x)):
			focus = n
