extends CharacterBody2D


const SPEED = 300.0

## Coins the purse holds. Coins over this fall out of the player.
const CAPACITY := 40
const COIN_SCENE := preload("res://scenes/coin.tscn")

var coins := 3 # testing-phase start
## Buildings and trees the player overlaps. They add and remove themselves.
var nearby: Array[Area2D] = []
## The one that shows its slots and takes coins: the usable one nearest along x.
var focus: Area2D = null
## Seconds E has been held (game time, like the building's pay timer); below 0 = E is up.
## A release before Building.PAY_DELAY is a tap.
var e_held := -1.0


func _ready() -> void:
	add_coins(0)


func add_coins(n: int) -> void:
	coins += n
	if coins > CAPACITY:
		for i in coins - CAPACITY:
			_drop_coin()
		coins = CAPACITY
	$HUD/CoinPurse.set_count(coins)


## A coin falls out of the player: tossed up and sideways, and not picked up again for a moment.
func _drop_coin() -> void:
	var coin: RigidBody2D = COIN_SCENE.instantiate()
	coin.pickup_delay = 1.0
	get_parent().add_child.call_deferred(coin)
	coin.position = global_position + Vector2(0, -30)
	coin.linear_velocity = Vector2(randf_range(-90, 90), randf_range(-220, -150))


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
	if tap and coins > 0:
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


func _physics_process(delta: float) -> void:
	# Gravity keeps the player on the ground.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
		$AnimatedSprite2D.flip_h = direction < 0 # keeps the last facing when the player stops
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
	$AnimatedSprite2D.play("move" if velocity.x != 0 else "idle")

	focus = null
	for n in nearby:
		if n.can_interact() and (focus == null or absf(n.global_position.x - global_position.x) < absf(focus.global_position.x - global_position.x)):
			focus = n
