extends Area2D
## A chest. When the player walks into it, it opens and throws out min_coins..max_coins coins,
## then fades away fade_after seconds later.

const COIN_SCENE := preload("res://scenes/coin.tscn")

@export var min_coins := 4
@export var max_coins := 10
@export var fade_after := 2.0
@export var fade_time := 0.6

var opened := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if opened or not body.is_in_group("player"):
		return
	opened = true
	$AnimatedSprite2D.play("open")
	for i in randi_range(min_coins, max_coins):
		_throw_coin()
	var tw := create_tween()
	tw.tween_interval(fade_after)
	tw.tween_property(self, "modulate:a", 0.0, fade_time)
	tw.tween_callback(queue_free)


## One coin tossed up and to the side, so the coins spread out before the player picks them up.
func _throw_coin() -> void:
	var coin: RigidBody2D = COIN_SCENE.instantiate()
	coin.pickup_delay = 0.4
	get_parent().add_child.call_deferred(coin)
	coin.position = global_position + Vector2(randf_range(-6, 6), -20)
	coin.linear_velocity = Vector2(randf_range(-80, 80), randf_range(-220, -140))
