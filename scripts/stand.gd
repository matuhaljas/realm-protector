extends Building
## A weapon or tool stand: every `cost` coins paid adds one item, up to `max_items`.
## The sprite shows the item count with the animations in STATES.
## Villagers come and take items: each item turns one villager into `job_scene`.

@export var max_items := 3
## What a villager becomes when it takes an item here (guard, builder).
@export var job_scene: PackedScene

const STATES := ["empty", "1_item", "2_item", "full"]

var items := 0
## Items a villager is already walking to, so two villagers never go for the same one.
var claimed := 0


func _ready() -> void:
	super()
	add_to_group("stand")
	_show_items()


## Usable while there is room for another item (and no tree on top, like other buildings).
func can_interact() -> bool:
	return items < max_items and not get_overlapping_areas().any(func(a): return a.is_in_group("tree"))


func _finish() -> void:
	items += 1
	_show_items()
	Juice.squish_planted($AnimatedSprite2D, 0.2, 0.4)
	Juice.burst(get_parent(), global_position + Vector2(0, -20), Juice.GOLD, 12, 90.0)
	_clear_slots()


func free_items() -> int:
	return items - claimed


func claim() -> void:
	claimed += 1


func release() -> void:
	claimed = maxi(claimed - 1, 0)


## A villager that claimed an item arrived and takes it.
func take_item() -> void:
	items = maxi(items - 1, 0)
	release()
	_show_items()


func _show_items() -> void:
	$AnimatedSprite2D.play(STATES[mini(items, STATES.size() - 1)])
