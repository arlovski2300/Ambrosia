extends "res://inventory/thing.gd"
## Something with items inside. Put items in the Items list in the Inspector.

@export var title := "Container"
@export var items: Array[Resource] = []


func _ready() -> void:
	items = items.duplicate()
	if Inventory.recall(self) != null:  # We've been here before, so it holds what was left.
		items.assign(Inventory.recall(self))


func use() -> void:
	Inventory.open_container(self)


func take(item: Resource) -> void:
	items.erase(item)
	Inventory.add(item)
	Inventory.remember(self, items.duplicate())
