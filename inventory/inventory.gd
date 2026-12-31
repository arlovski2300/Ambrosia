extends CanvasLayer
## What Bishop is carrying, and the windows for it. This is an autoload, so it stays the
## same in every level. It also remembers which doors are open and what was taken.
## Nothing is saved when the game is closed yet.
##
## Press I or Tab to open the inventory.

const GOLD := Color(0.86, 0.66, 0.36)

var items: Array[Resource] = []
var memory := {}  # What happened in the levels, so it's still so when we come back.
var container: Node = null  # The container that is open, if any.

var screen := ColorRect.new()  # Darkens the game and catches clicks while a window is open.
var title := Label.new()
var list := VBoxContainer.new()
var details := Label.new()
var take_all := Button.new()
var message := Label.new()
var message_fade: Tween


func _ready() -> void:
	layer = 5
	build_window()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var is_toggle: bool = event.keycode in [KEY_I, KEY_TAB]
	if screen.visible:
		if is_toggle or event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif not event.is_action("ui_accept") and not event.is_action("ui_up") and not event.is_action("ui_down"):
			get_viewport().set_input_as_handled()  # No taking cover with the bag open.
	elif is_toggle:
		var player := get_tree().get_first_node_in_group("player")
		if player and not player.talking_to:
			open_inventory()
			get_viewport().set_input_as_handled()


# ---- Items ----

func add(item: Resource) -> void:
	items.append(item)
	say("Took: %s   (I = inventory)" % item.name)


func has(item: Resource) -> bool:
	return item in items


# ---- Remembering ----

func remember(thing: Node, what: Variant) -> void:
	memory[name_of(thing)] = what


## What we remembered about this, or null.
func recall(thing: Node) -> Variant:
	return memory.get(name_of(thing))


func name_of(thing: Node) -> String:
	return "%s in %s" % [thing.owner.get_path_to(thing), thing.owner.scene_file_path]


# ---- Windows ----

func open_inventory() -> void:
	container = null
	show_window()


func open_container(what: Node) -> void:
	container = what
	show_window()


func close() -> void:
	screen.hide()
	container = null


func show_window() -> void:
	var player := get_tree().get_first_node_in_group("player")
	player.holding = false
	player.path.clear()
	screen.show()
	refresh()


func refresh() -> void:
	var shown: Array = container.items if container else items
	title.text = container.title if container else "Inventory"
	take_all.visible = container != null and shown.size() > 1
	details.text = ""
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()
	for item: Resource in shown:
		var button := Button.new()
		button.text = "Take   %s" % item.name if container else item.name
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(func() -> void: details.text = item.description)
		if container:
			button.pressed.connect(take.bind(item))
		list.add_child(button)
	if shown.is_empty():
		details.text = "Empty."
	else:
		list.get_child(0).grab_focus()


func take(item: Resource) -> void:
	container.take(item)
	refresh()


func take_everything() -> void:
	for item: Resource in container.items.duplicate():
		container.take(item)
	refresh()


## A short message at the top of the screen.
func say(words: String) -> void:
	message.text = words
	message.modulate.a = 1.0
	if message_fade:
		message_fade.kill()
	message_fade = create_tween()
	message_fade.tween_interval(2.5)
	message_fade.tween_property(message, "modulate:a", 0.0, 0.6)


func build_window() -> void:
	screen.color = Color(0, 0, 0, 0.45)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.theme = load("res://dialogue/dialogue_box.tscn").instantiate().get_node("Panel").theme
	screen.hide()
	add_child(screen)

	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(middle)

	var panel := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.035, 0.035, 0.04, 0.95)
	look.border_color = Color(0.55, 0.42, 0.24)
	look.border_width_top = 2
	look.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", look)
	panel.custom_minimum_size = Vector2(460, 300)
	middle.add_child(panel)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	title.add_theme_color_override("font_color", GOLD)
	rows.add_child(title)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(list)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size = Vector2(416, 70)
	details.add_theme_font_size_override("font_size", 17)
	rows.add_child(details)

	var buttons := HBoxContainer.new()
	rows.add_child(buttons)
	take_all.text = "Take all"
	take_all.pressed.connect(take_everything)
	buttons.add_child(take_all)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	buttons.add_child(close_button)

	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 28)
	message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	message.add_theme_color_override("font_color", GOLD)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 6)
	message.add_theme_font_size_override("font_size", 20)
	message.modulate.a = 0.0
	add_child(message)
