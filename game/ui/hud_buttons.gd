class_name HudButtons
extends Control
## The round buttons in the top corners of the ride, each with its key under it
## until it has been used once (KeyHints), so
## everything can be done with a mouse or a finger (web and mobile) as well as the keys:
## - top left: pause (Esc), the pause menu;
## - top right: show / hide the HUD (Tab: both parts, the lower part only, the top part only,
##   none, then both again), the cameras (C: chase, front, rear, fly) and the route map (M).
## They stay put whatever the HUD shows (so the HUD can always be brought back), and hide
## only while the arrival scene hides the whole HUD.
##
## Drop it in: a full-screen Control under the HUD CanvasLayer with this script; connect its
## signals (game/main.gd does). Point `ctlBelow` at the read-out so it sits under the
## pause button.

signal pause_pressed
signal hud_pressed
signal camera_pressed
signal map_pressed

enum Icon { PAUSE, HUD, CAMERA, MAP }

## Button size and gap from the screen edge (pixels on a 900-pixel-high screen).
@export var fltSize: float = 46.0
@export var fltEdge: float = 12.0
## Optional: kept just under the pause button (the read-out).
@export var ctlBelow: Control

var _btnPause: IconButton
var _arrRight: Array[IconButton] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btnPause = _add(Icon.PAUSE, "Esc", "Pause: options, the scoreboard, back to the last station", pause_pressed)
	# Right to left from the corner.
	_arrRight.append(_add(Icon.HUD, "Tab", "Show or hide the HUD (both, lower only, top only, none)", hud_pressed))
	_arrRight.append(_add(Icon.CAMERA, "C", "Next camera (chase, front, rear, fly)", camera_pressed))
	_arrRight.append(_add(Icon.MAP, "M", "Show or hide the route map", map_pressed))


func _add(enmIcon: Icon, strKey: String, strTip: String, sigPressed: Signal) -> IconButton:
	var btnNew := IconButton.new()
	btnNew.enmIcon = enmIcon
	btnNew.strKey = strKey
	btnNew.tooltip_text = strTip
	btnNew.pressed.connect(func() -> void:
		KeyHints.used(strKey)
		sigPressed.emit())
	add_child(btnNew)
	return btnNew


func _process(_fltDelta: float) -> void:
	var fltScale := maxf(size.y / 900.0, 0.5)
	var vc2Button := Vector2(fltSize, fltSize + 16.0) * fltScale
	var fltGap := 8.0 * fltScale
	_btnPause.size = vc2Button
	_btnPause.position = Vector2(fltEdge, fltEdge) * fltScale
	var fltX := size.x - fltEdge * fltScale
	for btnRight: IconButton in _arrRight:
		fltX -= vc2Button.x
		btnRight.size = vc2Button
		btnRight.position = Vector2(fltX, fltEdge * fltScale)
		fltX -= fltGap
	if ctlBelow != null:
		ctlBelow.position = _btnPause.position + Vector2(0.0, vc2Button.y + fltGap)


## The keys themselves are handled where they always were; here their hints go once used.
func _unhandled_input(evtInput: InputEvent) -> void:
	if not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed:
		return
	match (evtInput as InputEventKey).keycode:
		KEY_ESCAPE:
			KeyHints.used("Esc")
		KEY_C:
			KeyHints.used("C")
		KEY_M:
			KeyHints.used("M")
		KEY_TAB:
			if not (get_viewport().get_camera_3d() is FlyCamera): # (There it frees the mouse.)
				KeyHints.used("Tab")


## One round icon button with its key written small under it until that has been used. Never takes keyboard focus,
## so Space and Enter stay with the train.
class IconButton:
	extends Button

	var enmIcon: int = 0
	var strKey := ""
	var _bolKeyDrawn := true

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(_fltDelta: float) -> void:
		if KeyHints.is_wanted(strKey) != _bolKeyDrawn:
			queue_redraw()

	func _draw() -> void:
		var fltW := size.x
		var fltR := fltW * 0.5
		var vc2C := Vector2(fltR, fltR)
		var colInk := Color(1.0, 0.82, 0.3) if is_hovered() else Color(0.93, 0.94, 0.97)
		draw_circle(vc2C, fltR, Color(0.07, 0.11, 0.18, 0.62 if not is_pressed() else 0.85))
		draw_arc(vc2C, fltR - 1.5, 0.0, TAU, 40, Color(0.82, 0.28, 0.2, 0.9), 2.5, true)
		var fltU := fltR * 0.42
		var fltLine := maxf(2.0, fltR * 0.09)
		match enmIcon:
			Icon.PAUSE:
				draw_rect(Rect2(vc2C + Vector2(-fltU * 0.7, -fltU * 0.8), Vector2(fltU * 0.45, fltU * 1.6)), colInk)
				draw_rect(Rect2(vc2C + Vector2(fltU * 0.25, -fltU * 0.8), Vector2(fltU * 0.45, fltU * 1.6)), colInk)
			Icon.HUD:
				# A screen with a strip along its top and one along its bottom.
				var rctScreen := Rect2(vc2C - Vector2(fltU, fltU * 0.75), Vector2(fltU * 2.0, fltU * 1.5))
				draw_rect(rctScreen, colInk, false, fltLine)
				draw_rect(Rect2(rctScreen.position + Vector2(fltU * 0.3, fltU * 0.25), Vector2(fltU * 1.4, fltU * 0.22)), colInk)
				draw_rect(Rect2(rctScreen.position + Vector2(fltU * 0.3, fltU * 1.03), Vector2(fltU * 1.4, fltU * 0.22)), colInk)
			Icon.CAMERA:
				draw_rect(Rect2(vc2C + Vector2(-fltU, -fltU * 0.55), Vector2(fltU * 2.0, fltU * 1.3)), colInk, false, fltLine)
				draw_rect(Rect2(vc2C + Vector2(-fltU * 0.4, -fltU * 0.85), Vector2(fltU * 0.8, fltU * 0.3)), colInk)
				draw_arc(vc2C + Vector2(0.0, fltU * 0.1), fltU * 0.42, 0.0, TAU, 20, colInk, fltLine, true)
			Icon.MAP:
				# The line with two stations on it.
				draw_line(vc2C + Vector2(-fltU, fltU * 0.3), vc2C + Vector2(fltU, fltU * 0.3), colInk, fltLine, true)
				draw_line(vc2C + Vector2(-fltU * 0.2, fltU * 0.3), vc2C + Vector2(fltU * 0.4, -fltU * 0.35), colInk, fltLine, true)
				draw_line(vc2C + Vector2(fltU * 0.4, -fltU * 0.35), vc2C + Vector2(fltU, -fltU * 0.35), colInk, fltLine, true)
				draw_circle(vc2C + Vector2(-fltU * 0.6, fltU * 0.3), fltU * 0.22, colInk)
				draw_circle(vc2C + Vector2(fltU * 0.75, -fltU * 0.35), fltU * 0.22, colInk)
		_bolKeyDrawn = KeyHints.is_wanted(strKey)
		if not _bolKeyDrawn:
			return
		var fntKey := ThemeDB.fallback_font
		var intSize := maxi(roundi(fltW * 0.27), 9)
		var fltTextW := fntKey.get_string_size(strKey, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x
		var vc2At := Vector2((fltW - fltTextW) * 0.5, size.y - 2.0)
		draw_string_outline(fntKey, vc2At, strKey, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, 4, Color(0.0, 0.0, 0.0, 0.8))
		draw_string(fntKey, vc2At, strKey, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, colInk)
