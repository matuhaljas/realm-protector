extends Node2D
## A mortar shell: flies in a high arc and blows up on the ground or on the first enemy it
## touches. Every enemy inside BLAST_RADIUS takes DAMAGE. Walls, NPCs and the player are safe.

const GRAVITY := 700.0
const GROUND_Y := 4.0 # world y of the ground surface
const BLAST_RADIUS := 40.0
const DAMAGE := 3
const HIT_RADIUS := 10.0 # an enemy this close to the shell sets it off

var velocity := Vector2.ZERO
var life := 6.0


func _ready() -> void:
	z_index = 6


func _physics_process(delta: float) -> void:
	velocity.y += GRAVITY * delta
	position += velocity * delta
	rotation = velocity.angle()
	life -= delta
	if global_position.y >= GROUND_Y or life <= 0 or _enemy_near(HIT_RADIUS).size() > 0:
		_explode()


func _draw() -> void:
	if has_meta("ring"): # exploded: only the shock ring, growing to the blast radius and fading
		var t: float = get_meta("ring")
		draw_circle(Vector2.ZERO, BLAST_RADIUS * t * 0.6, Color(1, 0.85, 0.5, 0.5 * (1.0 - t)))
		draw_arc(Vector2.ZERO, BLAST_RADIUS * t, 0, TAU, 32, Color(1, 0.7, 0.3, 1.0 - t), 2.0)
		return
	draw_rect(Rect2(-3, -2, 6, 4), Color("#313850"))
	draw_rect(Rect2(1, -2, 2, 4), Color("#5fe3f2"))
	draw_rect(Rect2(-5, -1, 2, 2), Color("#ffb347", 0.8)) # fuse glow


## Enemies whose middle is within r of the shell.
func _enemy_near(r: float) -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e):
		return not e.is_queued_for_deletion() and (e.global_position + Vector2(0, -12)).distance_to(global_position) < r)


func _explode() -> void:
	set_physics_process(false)
	var at := Vector2(global_position.x, minf(global_position.y, GROUND_Y))
	global_position = at
	for e in _enemy_near(BLAST_RADIUS):
		e.take_damage(DAMAGE)
	var parent := get_parent()
	Juice.burst(parent, at, Color("#ffb347"), 26, 220.0)
	Juice.burst(parent, at, Color("#ff3b3b"), 10, 140.0)
	Juice.burst(parent, at, Color(0.55, 0.45, 0.35), 16, 120.0) # dirt
	Juice.shake(self, 7.0, 0.4)
	Sfx.play(self, "boom", at)
	rotation = 0.0
	var grow := func(t: float) -> void:
		set_meta("ring", t)
		queue_redraw()
	var tw := create_tween()
	tw.tween_method(grow, 0.0, 1.0, 0.35)
	tw.tween_callback(queue_free)
