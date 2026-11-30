extends Building
## A turret faces away from the world center: it is flipped when it stands left of x = 0.


func _ready() -> void:
	super()
	$AnimatedSprite2D.flip_h = global_position.x < 0
