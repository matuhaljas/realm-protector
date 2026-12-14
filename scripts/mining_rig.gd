extends Building
## Crypto mining rig: the farm. Needs one villager to run it (it turns into a miner, miner.gd);
## while the miner stands at the rig it mines COINS_PER_BATCH coins every BATCH_TIME seconds,
## which pop out onto the ground. Villagers find it like a stand: free_items / claim / take_item.

const BATCH_TIME := 30.0
const COINS_PER_BATCH := 2
const WORK_RANGE := 26.0 # the miner must stand this close to the rig
const MINER := preload("res://scenes/miner.tscn")

var job_scene: PackedScene = MINER # what a villager that takes this job becomes
var operator: Node2D = null # the miner running it
var staffed := false # a villager took the job (the miner may still be on its way in)
var claimed := 0
var mined := 0.0
var art := Node2D.new()


func _ready() -> void:
	super()
	add_to_group("worksite")
	Juice.glow(self, Color("#5fe3f2"), 34.0, Vector2(0, -24), 0.6)
	slots.position.y = -62
	art.draw.connect(_draw_rig)
	add_child(art)


func needs_work() -> bool:
	return false # builders have nothing to do here once it stands


func can_interact() -> bool:
	return false


## Stand interface for villager.gd: one job, for one villager.
func free_items() -> int:
	return 0 if staffed or claimed > 0 else 1


func claim() -> void:
	claimed += 1


func release() -> void:
	claimed = maxi(claimed - 1, 0)


func take_item() -> void:
	release()
	staffed = true


## The miner left (robbed and turned vagrant, or gone): the job is free again.
func lose_operator() -> void:
	operator = null
	staffed = false


func running() -> bool:
	return operator != null and is_instance_valid(operator) and absf(operator.global_position.x - global_position.x) < WORK_RANGE


func _process(delta: float) -> void:
	super(delta)
	if running():
		mined += delta
		if mined >= BATCH_TIME:
			mined -= BATCH_TIME
			_payout()
	art.queue_redraw()


func _payout() -> void:
	for i in COINS_PER_BATCH:
		var coin: RigidBody2D = COIN_SCENE.instantiate()
		get_parent().add_child(coin)
		coin.global_position = global_position + Vector2(0, -50)
		coin.linear_velocity = Vector2(randf_range(-70, 70), randf_range(-180, -120))
	Juice.burst(get_parent(), global_position + Vector2(0, -50), Color("#5fe3f2"), 14, 100.0)
	Juice.burst(get_parent(), global_position + Vector2(0, -50), Juice.GOLD, 8, 80.0)
	Juice.squish(art, 0.18, 0.4)


## Two server racks with blinking lights, a cooling fan on top and, while running, a spinning
## hologram coin above. A thin bar shows the batch progress. Without a miner it sits dark.
func _draw_rig() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var on := running()
	# pad
	art.draw_rect(Rect2(-17, -3, 34, 3), Color("#55555f"))
	art.draw_rect(Rect2(-17, -3, 34, 1), Color("#76747c"))
	# racks
	for rx in [-14, 1]:
		art.draw_rect(Rect2(rx, -27, 13, 24), Color("#313850"))
		art.draw_rect(Rect2(rx, -27, 13, 1), Color("#687896"))
		art.draw_rect(Rect2(rx, -27, 1, 24), Color("#47526d"))
		art.draw_rect(Rect2(rx + 12, -27, 1, 24), Color("#1f2433"))
		for row in 5:
			var y := -24 + row * 4
			art.draw_rect(Rect2(rx + 2, y, 9, 2), Color("#1f2433"))
			var blink := on and fmod(t * (2.0 + row * 0.7) + rx * 0.3 + row, 1.0) < 0.5
			art.draw_rect(Rect2(rx + 2, y, 1, 1), Color("#a6dc58") if blink else Color("#3d6b24") if on else Color("#4a2a20"))
			art.draw_rect(Rect2(rx + 4, y, 1, 1), Color("#5fe3f2") if on and not blink else Color("#155a73"))
	# cooling unit and fan
	art.draw_rect(Rect2(-10, -32, 20, 5), Color("#47526d"))
	art.draw_rect(Rect2(-10, -32, 20, 1), Color("#a3b4cc"))
	var spin := t * 10.0 if on else 0.0
	for i in 3:
		var a := spin + i * TAU / 3.0
		art.draw_line(Vector2(0, -30), Vector2(0, -30) + Vector2(cos(a), sin(a) * 0.4) * 4, Color("#16131f"), 1.0)
	# hazard stripe and status lamp
	for i in range(-17, 17, 4):
		art.draw_rect(Rect2(i, -5, 2, 2), Color("#ffd84a"))
	art.draw_rect(Rect2(12, -35, 2, 3), Color("#a6dc58") if on else Color("#ff3b3b"))
	if on: # hologram coin, spinning (width follows cos), and the batch bar
		var w := absf(cos(t * 3.0)) * 5.0 + 1.0
		var y := -42.0 + sin(t * 2.0) * 1.5
		art.draw_rect(Rect2(-w / 2.0, y - 4, w, 8), Color("#5fe3f2", 0.55))
		art.draw_rect(Rect2(-w / 2.0, y - 4, w, 1), Color("#c8fbff", 0.8))
		art.draw_rect(Rect2(-0.5, y - 2, 1, 4), Color("#c8fbff", 0.7 if w > 3 else 0.0))
		art.draw_rect(Rect2(-12, -37, 24, 2), Color("#16131f"))
		art.draw_rect(Rect2(-12, -37, 24 * mined / BATCH_TIME, 2), Color("#5fe3f2"))
