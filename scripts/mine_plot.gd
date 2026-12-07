extends Building
## Empty ground with a data-vein crack: room for a crypto mining rig. Usable once the town center
## is level 2 (town_level_needed) and the tree standing on it has been cut (Building.can_interact).
## Paid, a builder sets the rig up (build_time), then it becomes next_level (mining_rig.tscn).

const SITE := Vector2(34, 38) # art px of the rig, for the construction site


func _ready() -> void:
	super()
	slots.position.y = -40
	lock_icon.position = slots.position
	var art := Node2D.new()
	art.draw.connect(_draw_plot.bind(art))
	add_child(art)


func _site_size() -> Vector2:
	return SITE


## A cracked concrete pad with a faint cyan vein and a cut cable stub.
func _draw_plot(c: Node2D) -> void:
	c.draw_rect(Rect2(-14, -2, 28, 2), Color("#55555f"))
	c.draw_rect(Rect2(-14, -2, 28, 1), Color("#76747c"))
	c.draw_rect(Rect2(-14, -1, 1, 1), Color("#3a3a44"))
	for x in [-9, -5, -2, 3, 6, 10]:
		c.draw_rect(Rect2(x, -1, 2, 1), Color("#22a6c4"))
	c.draw_rect(Rect2(8, -6, 1, 4), Color("#313850"))
	c.draw_rect(Rect2(8, -7, 2, 1), Color("#5fe3f2"))
