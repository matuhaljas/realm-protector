extends "res://scripts/npc.gd"
## A villager that took a mining rig job. Stays at its rig and runs it (mining_rig.gd);
## robbed by an enemy it drops a coin, the rig is free again and it is a vagrant.

const STAND_OFF := 14.0 # stands beside the rig, not inside it

var rig: Node2D = null


func _ready() -> void:
	super()
	# the rig whose job was just taken and has nobody yet: the nearest such one
	for r in get_tree().get_nodes_in_group("worksite"):
		if r.staffed and r.operator == null and (rig == null or absf(r.global_position.x - global_position.x) < absf(rig.global_position.x - global_position.x)):
			rig = r
	if rig:
		rig.operator = self
	# a yellow hard hat with a cyan head lamp, so miners stand out from villagers
	var hat := Node2D.new()
	var draw_hat := func() -> void:
		hat.draw_rect(Rect2(-4, -21, 8, 2), Color("#e8c547"))
		hat.draw_rect(Rect2(-3, -22, 6, 1), Color("#ffd84a"))
		hat.draw_rect(Rect2(3, -21, 2, 1), Color("#5fe3f2"))
	hat.draw.connect(draw_hat)
	sprite.add_child(hat)
	hat.position = -sprite.position


func home_x() -> float:
	return rig.global_position.x + STAND_OFF if rig and is_instance_valid(rig) else town_x()


func _walk(delta: float) -> void:
	var dx := home_x() - global_position.x
	if absf(dx) > 2.0:
		velocity.x = signf(dx) * speed
		sprite.flip_h = dx < 0
		sprite.play()
		return
	velocity.x = 0.0
	sprite.flip_h = true # faces the rig
	sprite.pause()
	idle -= delta
	if idle <= 0: # taps at the console now and then
		idle = randf_range(0.8, 1.6)
		Juice.squish(sprite, 0.1, 0.25)


func _exit_tree() -> void:
	if rig and is_instance_valid(rig) and rig.operator == self:
		rig.lose_operator()


func hit_by_enemy() -> void:
	drop_item("coin")
	become(load("res://scenes/vargrant.tscn"))
