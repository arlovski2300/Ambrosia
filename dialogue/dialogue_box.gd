extends CanvasLayer
## Shows conversations written in the .txt files in the dialogue folder.
## The file is read fresh every time, so you can edit it while the game runs.
##
## When you export the finished game, add *.txt to the export's
## "non-resource files" filter so the conversations are included.

signal finished

@export var letters_per_second := 45.0  ## How fast the words appear.

@onready var panel: Control = $Panel
@onready var speaker_label: Label = $Panel/Margin/Rows/Speaker
@onready var text_label: Label = $Panel/Margin/Rows/Text
@onready var choice_list: VBoxContainer = $Panel/Margin/Rows/Choices
@onready var hint: Label = $Panel/Margin/Rows/Hint

var file_name := ""
var sections := {}
var section := {}  # The part of the conversation we're in now.
var line_number := 0
var letters := 0.0
var typing := false


func _ready() -> void:
	panel.hide()


func start(path: String) -> void:
	file_name = path.get_file()
	sections = read_file(path)
	panel.show()
	if sections.is_empty():
		show_problem("I can't find any conversation in %s." % file_name)
	else:
		go_to(sections.keys()[0])


## Show a few words without a text file, like when looking at something.
func say(words: String) -> void:
	file_name = "these words"
	sections = {"start": {"lines": [{"speaker": "", "text": words}], "choices": [], "next": "end"}}
	panel.show()
	go_to("start")


func close() -> void:
	panel.hide()
	typing = false
	finished.emit()


func go_to(section_name: String) -> void:
	if section_name == "end":
		close()
		return
	if not sections.has(section_name):
		show_problem("There is no \"# %s\" in %s. Check the spelling." % [section_name, file_name])
		return
	section = sections[section_name]
	line_number = 0
	if section.lines.is_empty():
		show_problem("\"# %s\" in %s has nothing to say." % [section_name, file_name])
	else:
		show_line()


func show_line() -> void:
	for button in choice_list.get_children():
		choice_list.remove_child(button)
		button.queue_free()
	hint.show()
	speaker_label.text = section.lines[line_number].speaker
	speaker_label.visible = speaker_label.text != ""
	text_label.text = section.lines[line_number].text
	text_label.visible_characters = 0
	letters = 0.0
	typing = true


## Mistakes in the text file are shown on screen, so they're easy to fix.
func show_problem(message: String) -> void:
	push_warning(message)
	section = {"lines": [{"speaker": "Oops", "text": message}], "choices": [], "next": "end"}
	line_number = 0
	show_line()


func _process(delta: float) -> void:
	if typing:
		letters += letters_per_second * delta
		text_label.visible_characters = int(letters)
		if letters >= text_label.text.length():
			finish_line()


func finish_line() -> void:
	typing = false
	text_label.visible_characters = -1
	if line_number == section.lines.size() - 1 and not section.choices.is_empty():
		show_choices()


func show_choices() -> void:
	hint.hide()
	for choice in section.choices:
		var button := Button.new()
		button.text = "%d.  %s" % [choice_list.get_child_count() + 1, choice.text]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(go_to.bind(choice.goto))
		choice_list.add_child(button)
	choice_list.get_child(0).grab_focus()


func _input(event: InputEvent) -> void:
	if not panel.visible:
		return

	# Picking a reply: number keys here, arrows + Enter and the mouse by the buttons.
	if choice_list.get_child_count() > 0:
		if event is InputEventKey and event.pressed and not event.echo:
			var picked: int = event.keycode - KEY_1
			if picked >= 0 and picked < choice_list.get_child_count():
				get_viewport().set_input_as_handled()
				go_to(section.choices[picked].goto)
		return

	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if typing:
			finish_line()  # First press: show the whole line.
		elif line_number < section.lines.size() - 1:
			line_number += 1
			show_line()
		else:
			go_to(section.next)


## Turns the text file into sections of lines and choices.
func read_file(path: String) -> Dictionary:
	var result := {}
	var current := {}
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("//"):
			continue
		if line.begins_with("#"):
			current = {"lines": [], "choices": [], "next": "end"}
			result[clean_name(line.trim_prefix("#"))] = current
		elif current.is_empty():
			continue  # Ignore anything written above the first section.
		elif line.begins_with("->"):
			current.next = clean_name(line.trim_prefix("->"))
		elif line.begins_with("-"):
			var parts := line.trim_prefix("-").rsplit("->", true, 1)
			current.choices.append({
				"text": parts[0].strip_edges(),
				"goto": clean_name(parts[1]) if parts.size() > 1 else "end",
			})
		else:
			var colon := line.find(": ")
			current.lines.append({
				"speaker": line.left(colon) if colon > 0 else "",
				"text": line.substr(colon + 2) if colon > 0 else line,
			})
	return result


func clean_name(words: String) -> String:
	return words.strip_edges().to_lower()
