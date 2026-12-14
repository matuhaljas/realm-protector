extends Node2D
## A rift portal at the edge of the world. Dim by day; pulses at night. Enemies queued with
## release() come out one by one, as long as fewer than the Waves cap are alive.

const ENEMY := preload("res://scenes/enemy.tscn")
const RELEASE_EVERY := 0.4
const SHIELD_FROM_DAY := 3 # first night with shielded enemies (only the mortar can pop a shield)

var queue := 0
var timer := 0.0
var t := 0.0
@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("portal")
	Juice.glow(self, Color("#9a3fe0"), 90.0, sprite.position, 1.2)


func release(n: int) -> void:
	queue += n


func _process(delta: float) -> void:
	t += delta
	var dn := get_tree().get_first_node_in_group("day_night")
	var night: bool = dn != null and dn.is_night
	var pulse := 0.5 + 0.5 * sin(t * 2.5)
	sprite.modulate = Color(1, 1, 1).lerp(Color(1.3, 0.9, 1.5), pulse) if night else Color(0.6, 0.6, 0.6)
	sprite.scale = Vector2.ONE * 1.5 * (1.0 + (0.03 * pulse if night else 0.0))

	if not night:
		queue = 0 # enemies not out by dawn stay on the other side
	if queue <= 0:
		return
	timer -= delta
	if timer > 0:
		return
	var waves := get_tree().get_first_node_in_group("waves")
	var cap: int = waves.max_alive if waves else 40
	if get_tree().get_nodes_in_group("enemy").size() >= cap:
		return # full: wait until some die or leave
	timer = RELEASE_EVERY
	queue -= 1
	var e: Node2D = ENEMY.instantiate()
	e.shielded = dn.day >= SHIELD_FROM_DAY and randf() < minf(0.3, 0.05 * (dn.day - SHIELD_FROM_DAY + 1))
	e.position = Vector2(global_position.x + randf_range(-6, 6), global_position.y - 20)
	get_parent().add_child(e)
