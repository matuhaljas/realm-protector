extends "res://scripts/npc.gd"
## Took a weapon from the weapon stand. Day: roams around the outermost wall on its side.
## Night: stands guard 50 px inside that wall. Any time: shoots enemies in range, arcing over walls.

const BULLET := preload("res://scripts/bullet.gd")
const VILLAGER := "res://scenes/villager.tscn"
const POST_INSIDE := 50.0 # how far inside the wall (center) the guard stands; walls are up to 51 px wide
const RANGE := 250.0
const RELOAD := 1.2
## Chance that a shot is aimed well (it still has to fly there). The rest are visible near-misses.
@export_range(0.0, 1.0) var hit_chance := 0.5
const WALL_MARGIN := 10.0 # how far above the wall top the shot must pass
const SHOT_GRAVITY := 500.0
const MUZZLE := Vector2(0, -24)

var reload := 0.0


const DAY_ROAM := 80.0 # by day it roams this far either side of its outer wall


func _ready() -> void:
	super()
	wander_range = DAY_ROAM


## By day: its side's outer wall (or the town center when there are no walls).
func home_x() -> float:
	var wall := _side_wall()
	return wall.global_position.x if wall else town_x()


func _physics_process(delta: float) -> void:
	super(delta)
	reload -= delta
	if reload <= 0:
		var enemy := _nearest_enemy()
		if enemy:
			reload = RELOAD
			shoot_at(enemy)


func _walk(delta: float) -> void:
	var post = _night_post()
	if post == null:
		super(delta)
		return
	var dx: float = post - global_position.x
	if absf(dx) < 2.0:
		velocity.x = 0.0
		sprite.pause()
		sprite.flip_h = post < town_x() # face outward, toward the enemies
		return
	velocity.x = signf(dx) * speed * 1.5 # hurry to the wall
	sprite.flip_h = dx < 0
	sprite.play()


## At night: x of the post behind the outermost wall on this guard's side, else null.
func _night_post():
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null or not dn.is_night:
		return null
	var wall := _side_wall()
	if wall == null:
		return null
	return wall.global_position.x - signf(wall.global_position.x - town_x()) * POST_INSIDE


## The outermost wall on this guard's side. Guards split by id: every other one goes left.
func _side_wall() -> Node2D:
	var town := town_x()
	var left: Node2D = null
	var right: Node2D = null
	for w in get_tree().get_nodes_in_group("wall"):
		if w.global_position.x < town and (left == null or w.global_position.x < left.global_position.x):
			left = w
		elif w.global_position.x > town and (right == null or w.global_position.x > right.global_position.x):
			right = w
	if left == null and right == null:
		return null
	var guards := get_tree().get_nodes_in_group("npc").filter(func(n): return n.get_script() == get_script())
	guards.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var go_left := guards.find(self) % 2 == 0
	if left == null:
		go_left = false
	elif right == null:
		go_left = true
	return left if go_left else right


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		var d := absf(e.global_position.x - global_position.x)
		if d <= RANGE and (best == null or d < absf(best.global_position.x - global_position.x)):
			best = e
	return best


## Aim where the enemy will be when the shot lands (it keeps walking). With chance 1 - hit_chance
## the guard misses: the shot goes 16-32 px beside the enemy and over its head instead.
func shoot_at(enemy: Node2D) -> void:
	var target := enemy.global_position + Vector2(0, -12)
	var aim := target
	for i in 4: # the flight time depends on the distance, so refine the lead a few times
		var arc = _arc(aim)
		if arc == null:
			return
		aim.x = target.x + enemy.velocity.x * arc[1]
	if randf() > hit_chance:
		aim += Vector2(randf_range(16, 32) * (1 if randf() < 0.5 else -1), -randf_range(16, 32))
	var shot = _arc(aim)
	if shot == null:
		return
	var v: Vector2 = shot[0]
	var b := Area2D.new()
	b.set_script(BULLET)
	b.position = global_position + MUZZLE
	b.velocity = v
	get_parent().add_child(b)
	Sfx.play(self, "zap", b.position, -10.0)
	sprite.flip_h = aim.x < global_position.x


## Launch velocity and flight time for an arc from the muzzle to `target`, high enough to clear
## any wall in between: [velocity, seconds], or null if the target is right above us.
func _arc(target: Vector2):
	var from := global_position + MUZZLE
	var dx := target.x - from.x
	if absf(dx) < 4.0:
		return null
	var rise := from.y - target.y # target height above the muzzle (y is down)
	var wall = _wall_between(from.x, target.x) # {"x0", "x1", "top"} or null
	var vy := 120.0 # upward launch speed; raised until the arc clears the wall
	while vy < 700.0:
		var t := (vy + sqrt(maxf(vy * vy - 2.0 * SHOT_GRAVITY * rise, 0.0))) / SHOT_GRAVITY
		if wall == null:
			break
		var clear := true
		for edge in [wall.x0, wall.x1]: # the arc must be above the wall top at both of its edges
			var tw: float = (edge - from.x) / dx * t
			var height := vy * tw - 0.5 * SHOT_GRAVITY * tw * tw # above the muzzle
			if height < from.y - wall.top + WALL_MARGIN:
				clear = false
		if clear:
			break
		vy += 10.0
	var flight := (vy + sqrt(maxf(vy * vy - 2.0 * SHOT_GRAVITY * rise, 0.0))) / SHOT_GRAVITY
	return [Vector2(dx / flight, -vy), flight]


## The nearest standing wall between two x positions: {x0, x1 (its edges), top (y)}, or null.
func _wall_between(x0: float, x1: float):
	var best = null
	var best_d := INF
	for w in get_tree().get_nodes_in_group("wall"):
		var x: float = w.global_position.x
		if w.broken or x <= minf(x0, x1) or x >= maxf(x0, x1) or absf(x - x0) >= best_d:
			continue
		var tex: Texture2D = w.sprite.sprite_frames.get_frame_texture("default", 0)
		var half: float = tex.get_width() / 2.0 * w.scale.x
		best_d = absf(x - x0)
		best = {"x0": x - half, "x1": x + half, "top": w.to_global(Vector2(0, w.sprite.position.y - tex.get_height() / 2.0)).y}
	return best


func hit_by_enemy() -> void:
	drop_item("weapon")
	become(load(VILLAGER))
