extends "res://inventory/thing.gd"
## An item lying around. Click it to take it.

@export var item: Resource


func _ready() -> void:
	if Inventory.recall(self):
		disappear()


func use() -> void:
	Inventory.add(item)
	Inventory.remember(self, true)
	disappear()


func disappear() -> void:
	remove_from_group("clickable")
	hide()
