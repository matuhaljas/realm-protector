extends RigidBody2D
## A dropped tool or weapon lying on the ground. Villagers pick it up (and get the job);
## enemies steal it. Works like a stand with one item, so villagers treat both the same.

const ICONS := {"tool": preload("res://assets/sprites/item_tool.png"), "weapon": preload("res://assets/sprites/item_weapon.png")}
const JOBS := {"tool": "res://scenes/builder.tscn", "weapon": "res://scenes/guard.tscn"}

@export_enum("tool", "weapon") var kind := "tool"

var job_scene: PackedScene
var claimed := false # a villager is already walking here


func _ready() -> void:
	add_to_group("item")
	$Sprite2D.texture = ICONS[kind]
	job_scene = load(JOBS[kind])


func free_items() -> int:
	return 0 if claimed or is_queued_for_deletion() else 1


func claim() -> void:
	claimed = true


func release() -> void:
	claimed = false


func take_item() -> void:
	queue_free()
