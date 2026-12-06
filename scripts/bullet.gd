extends Area2D
## A guard's shot: flies in an arc under gravity. Kills an enemy it hits; walls and the ground stop it.

const GRAVITY := 500.0
const TEX := preload("res://assets/sprites/bullet.png")

var velocity := Vector2.ZERO
var life := 3.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 | 4 | 8 # ground, wall_block, enemy
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 2.5 # a little forgiving, so a close shot still counts
	add_child(shape)
	var s := Sprite2D.new()
	s.texture = TEX
	s.scale = Vector2.ONE * 1.5
	add_child(s)
	z_index = 6
	body_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	velocity.y += GRAVITY * delta
	position += velocity * delta
	rotation = velocity.angle()
	life -= delta
	if life <= 0:
		queue_free()


func _on_hit(body: Node) -> void:
	if body.is_in_group("enemy"):
		body.take_damage(1)
	queue_free() # enemy, wall or ground: the shot ends here
