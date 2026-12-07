extends SceneTree
# Self-check for the mortar, mine plot -> rig -> miner income, construction site and wallet.
# Run: Godot --headless --path . -s tools/check_features.gd   (prints ALL OK)

func _initialize() -> void:
	var map: Node = load("res://scenes/playtest_map.tscn").instantiate()
	root.add_child(map)
	await create_timer(0.5).timeout
	var player: Node2D = map.get_node("Player")
	var mortar: Node2D = map.get_node("Mortar")
	assert(not mortar.visible, "mortar hidden while town center broken")
	# town center to level 2
	for i in 2:
		get_first_node_in_group("town_center")._complete()
		await create_timer(0.2).timeout
	assert(Building.town_level(self) == 2)
	await process_frame
	assert(mortar.visible, "mortar shows at level 1+")
	# dock and fire at enemies
	player.global_position.x = 0
	await create_timer(0.3).timeout
	mortar._set_docked(true)
	assert(player.docked)
	var land: Vector2 = mortar._arc()[-1]
	print("landing x ", land.x)
	for i in 3:
		var e: Node2D = load("res://scenes/enemy.tscn").instantiate()
		map.add_child(e)
		e.global_position = Vector2(land.x + (i - 1) * 15, 0)
		e.set_physics_process(false)
	var far: Node2D = load("res://scenes/enemy.tscn").instantiate()
	map.add_child(far)
	far.global_position = Vector2(land.x + 200, 0)
	far.set_physics_process(false)
	mortar._fire()
	mortar._fire() # reloading: ignored
	assert(get_nodes_in_group("enemy").size() == 4)
	await create_timer(4.0).timeout
	var left := get_nodes_in_group("enemy").filter(func(e): return not e.is_queued_for_deletion())
	assert(left.size() == 1 and left[0] == far, "blast kills the 3 close enemies only, left %d" % left.size())
	mortar._set_docked(false)
	assert(not player.docked)
	far.queue_free()

	# mine plot: blocked by the tree, then buildable
	var plot: Node = map.get_node("mine_plot_L462")
	player.global_position.x = -462
	await create_timer(0.3).timeout
	assert(not plot.can_interact(), "tree blocks the plot")
	for t in get_nodes_in_group("tree"):
		if absf(t.global_position.x + 462) < 50:
			t.free()
	await physics_frame
	await physics_frame
	assert(plot.can_interact(), "plot usable after the tree is gone")
	plot._finish()
	assert(plot.under_construction)
	await create_timer(0.5).timeout
	assert(plot.site.visible, "construction site shows")
	plot.work(10.0)
	await process_frame
	var rig: Node = get_nodes_in_group("worksite")[0]
	assert(rig.free_items() == 1)
	# a villager should take the job
	var v: Node2D = load("res://scenes/villager.tscn").instantiate()
	map.add_child(v)
	v.global_position = Vector2(-430, -10)
	for n in get_nodes_in_group("stand"):
		n.items = 0
	await create_timer(3.0).timeout
	assert(rig.operator != null and rig.running(), "miner runs the rig")
	player.global_position.x = 200
	await create_timer(0.2).timeout
	var coins_before := get_nodes_in_group("coin").size()
	rig.mined = rig.BATCH_TIME - 0.1
	await create_timer(0.3).timeout
	assert(get_nodes_in_group("coin").size() == coins_before + 2, "2 coins per batch")
	rig.operator.hit_by_enemy()
	await create_timer(0.2).timeout
	assert(rig.free_items() == 1, "job free again after the miner is robbed")

	# mortar range grows with the town hall
	var near_land: float = absf(mortar._arc()[-1].x - mortar.global_position.x)
	get_first_node_in_group("town_center")._complete()
	await create_timer(0.3).timeout
	var far_land: float = absf(mortar._arc()[-1].x - mortar.global_position.x)
	assert(far_land > near_land + 40, "level 3 mortar reaches further (%d -> %d)" % [near_land, far_land])
	# at 45 degrees each level lands past its wall ring on both sides (3rd ring: x -781 / 980)
	for side in [-1.0, 1.0]:
		mortar.aim = side * PI / 4
		var reach_x: float = absf(mortar._arc()[-1].x - mortar.global_position.x)
		print("level 3 reach ", side, ": ", reach_x)
		assert(reach_x > (781.0 if side < 0 else 980.0), "level 3 shell lands past the third wall")
	for n in 4:
		mortar.level = n + 1
		mortar.aim = PI / 4
		print("level ", n + 1, " reach ", absf(mortar._arc()[-1].x - mortar.global_position.x))
	mortar.level = 3

	# turret: built on the scrap pile at x 374, shoots an enemy walking in
	var scrap: Node
	for c in map.get_children():
		if c is Node2D and c.scene_file_path.ends_with("scrap_pile.tscn") and absf(c.global_position.x - 374) < 5:
			scrap = c
	scrap._complete()
	await create_timer(0.3).timeout
	var turret: Node2D
	for c in map.get_children():
		if c is Node2D and c.scene_file_path.contains("turret_lvl_1") and not c.is_queued_for_deletion():
			turret = c
	assert(turret != null)
	turret.hit_chance = 1.0
	var foe: Node2D = load("res://scenes/enemy.tscn").instantiate()
	map.add_child(foe)
	foe.global_position = Vector2(560, 0)
	await create_timer(4.0).timeout
	assert(not is_instance_valid(foe), "turret kills an enemy in range")

	# wallet
	player.add_coins(5)
	var w = player.get_node("HUD/CoinPurse")
	await create_timer(1.0).timeout
	assert(w.shown == w.target)
	print("ALL OK")
	quit()
