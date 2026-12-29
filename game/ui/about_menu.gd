class_name AboutMenu
extends PanelContainer
## The About card: who made the game and the licences of what is in it. First the credits from
## res://credits.txt (add a line there for every model, sound or font from someone else; the
## file says how), then Godot's own licence and those of the libraries and fonts built into it,
## which the engine supplies, so they are right for whichever Godot the game was made with.
##
## Exported games get credits.txt from addons/credits_export.
##
## Drop it in: the title menu makes one, hidden, and listens for `closed`. The text is put
## together the first time the card is shown.

signal closed

const STR_CREDITS_PATH := "res://credits.txt"
const INT_TEXT_SIZE := 17
const COL_HEADING := Color(1.0, 0.78, 0.55)

var _rtlText: RichTextLabel
var _bolFilled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", Ui.card_style(0.92))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vbxOuter := VBoxContainer.new()
	vbxOuter.add_theme_constant_override("separation", 12)
	add_child(vbxOuter)
	vbxOuter.add_child(Ui.title("About", 36))
	_rtlText = RichTextLabel.new()
	_rtlText.custom_minimum_size = Vector2(860.0, 560.0)
	_rtlText.add_theme_font_size_override("normal_font_size", INT_TEXT_SIZE)
	var sbxRoom := StyleBoxEmpty.new() # Keeps the text off the outline.
	sbxRoom.set_content_margin_all(10.0)
	_rtlText.add_theme_stylebox_override("normal", sbxRoom)
	_rtlText.selection_enabled = true # (To copy a web address.)
	_rtlText.focus_mode = Control.FOCUS_ALL # The arrow and page keys scroll it.
	vbxOuter.add_child(_rtlText)
	vbxOuter.add_child(Ui.button("Back", func() -> void: closed.emit(), 50.0))
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		return
	if not _bolFilled:
		_bolFilled = true
		_fill()
	_rtlText.scroll_to_line(0)
	_rtlText.grab_focus.call_deferred()


func _fill() -> void:
	_add_credits(FileAccess.get_file_as_string(STR_CREDITS_PATH))
	_add_godot()


## The credits file: [headings], notes (#) left out, the rest as it is.
func _add_credits(strCredits: String) -> void:
	if strCredits.is_empty():
		push_warning("AboutMenu: no credits in %s." % STR_CREDITS_PATH)
	var bolStarted := false # (Empty lines among the notes at the top are not shown.)
	for strLine: String in strCredits.split("\n"):
		strLine = strLine.strip_edges(false, true)
		if strLine.begins_with("#") or (strLine.is_empty() and not bolStarted):
			continue
		bolStarted = true
		if strLine.begins_with("[") and strLine.ends_with("]"):
			_add_heading(strLine.substr(1, strLine.length() - 2))
		else:
			_rtlText.add_text(strLine + "\n")


## What the engine says about itself and everything built into it.
func _add_godot() -> void:
	_add_heading("Godot Engine")
	_rtlText.add_text("This game uses Godot Engine, available under the following licence:\n\n")
	_rtlText.add_text(Engine.get_license_text().strip_edges() + "\n\n")
	_add_heading("Libraries and fonts in Godot Engine")
	_rtlText.add_text("Each with its copyright and the name of its licence. The licences are written out below; Expat is another name for the MIT licence.\n\n")
	for dicPart: Dictionary in Engine.get_copyright_info():
		_rtlText.add_text(str(dicPart.name) + "\n")
		# (One component can have several parts, often with the same copyright.)
		var arrLines: Array[String] = []
		for dicFiles: Dictionary in dicPart.parts:
			for strOwner: String in dicFiles.copyright:
				_add_once(arrLines, "    © " + strOwner)
			_add_once(arrLines, "    Licence: " + str(dicFiles.license))
		_rtlText.add_text("\n".join(arrLines) + "\n\n")
	var dicLicences := Engine.get_license_info()
	for strName: String in dicLicences:
		_add_heading("Licence: " + strName)
		_rtlText.add_text(str(dicLicences[strName]).strip_edges() + "\n\n")


func _add_once(arrLines: Array[String], strLine: String) -> void:
	if not arrLines.has(strLine):
		arrLines.append(strLine)


func _add_heading(strText: String) -> void:
	_rtlText.push_font_size(24)
	_rtlText.push_color(COL_HEADING)
	_rtlText.add_text(strText)
	_rtlText.pop()
	_rtlText.pop()
	_rtlText.add_text("\n")


## The whole text on the card, plain (for title_check).
func get_shown_text() -> String:
	return _rtlText.get_parsed_text()
