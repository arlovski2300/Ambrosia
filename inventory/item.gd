extends Resource
## Something Bishop can carry. To make a new one: copy a file in inventory/items,
## then change its name and description in the Inspector.

@export var name := "Item"
@export_multiline var description := ""
@export_enum("Key", "Note", "Medicine", "Weapon", "Other") var kind := "Other"
