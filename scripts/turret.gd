extends Building
## A turret faces away from the world center: it is flipped when it stands left of x = 0.
## It shoots fast, flat shots (bullet.gd) at enemies on its outward side, leading moving targets.
## Higher levels reach further and reload faster (set per scene).

@export var fire_range := 220.0
@export var reload_time := 1.5
## Chance a shot is aimed well; the rest go a little high or wide.
@export_range(0.0, 1.0) var hit_chance := 0.6

const BULLET := preload("res://scripts/bullet.gd")
const SHOT_SPEED := 420.0 # horizontal px/s
const MUZZLE_BELOW_TOP := 8.0 # px (art) under the top of the sprite

var reload := 0.0


func _ready() -> void:
	super()
	$AnimatedSprite2D.flip_h = global_position.x < 0
	Juice.glow(self, Color("#5fe3f2"), 30.0, $AnimatedSprite2D.position, 0.7)


func _outward() -> float:
	return -1.0 if global_position.x < 0 else 1.0


func _muzzle() -> Vector2:
	var s: AnimatedSprite2D = $AnimatedSprite2D
	var h := s.sprite_frames.get_frame_texture("default", 0).get_height()
	return to_global(Vector2(_outward() * 6, s.position.y - h / 2.0 + MUZZLE_BELOW_TOP))


func _process(delta: float) -> void:
	super(delta)
	if under_construction:
		return
	reload -= delta
	if reload > 0:
		return
	var enemy := _target()
	if enemy:
		reload = reload_time
		_shoot(enemy)


## Nearest enemy in range on the outward side (a little behind counts too, for ones that slipped past).
func _target() -> Node2D:
	var best: Node2D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		var dx: float = (e.global_position.x - global_position.x) * _outward()
		if dx > -20 and dx < fire_range and (best == null or absf(dx) < absf(best.global_position.x - global_position.x)):
			best = e
	return best


## Lead the target, then pick the vertical speed that lands on it despite bullet gravity.
func _shoot(enemy: Node2D) -> void:
	var from := _muzzle()
	var aim := enemy.global_position + Vector2(0, -10)
	for i in 2:
		aim.x = enemy.global_position.x + enemy.velocity.x * absf(aim.x - from.x) / SHOT_SPEED
	if randf() > hit_chance: # a visible near-miss
		aim += Vector2(randf_range(-14, 14), -randf_range(10, 22))
	var dx := aim.x - from.x
	if absf(dx) < 4:
		return
	var t := absf(dx) / SHOT_SPEED
	var b := Area2D.new()
	b.set_script(BULLET)
	b.position = from
	b.velocity = Vector2(signf(dx) * SHOT_SPEED, (aim.y - from.y) / t - 0.5 * BULLET.GRAVITY * t)
	get_parent().add_child(b)
	b.collision_mask = 2 | 8 # ground and enemies: the shot flies over our own walls
	Juice.burst(get_parent(), from, Color("#ffb347"), 5, 70.0)
	Sfx.play(self, "zap", from, -8.0, 0.8)
	Juice.squish_planted($AnimatedSprite2D, 0.08, 0.2)
