class_name TrainDials
extends Control
## Two round dials either side of the journey card at the bottom of the screen, drawn in
## code: a speedometer (km/h, with the train's top speed marked and the lever's power or
## brake shown as an arc inside), and a slope gauge (the grade under the train, uphill or
## downhill the way you are going: the ground in the dial tilts with it, ten times steeper
## than it really is so you can see it, and the needle reads the grade in percent).
## Adapted from SolarPunk Glider's instrument panel (FlightInstruments) for now.
## Above the slope gauge, a small altitude read-out: the track's height and how far above
## (or below) the snow line it is there (Train.get_height_above_snow_line(), thaws included).
## It hides with the dials.
##
## Drop it in: a Control under the HUD's CanvasLayer with this script; point `nodTrain` at
## the Train and `nodPanel` at the JourneyPanel (the dials sit either side of its card; with
## no card, at the bottom corners of the middle third).

@export var nodTrain: Train
@export var nodPanel: JourneyPanel

@export_group("Dials")
## Diameter of each dial (pixels at 1600 x 900; scaled with the screen height).
@export var fltDiameter: float = 150.0
## Gap between a dial and the card (pixels).
@export var fltGap: float = 16.0
## Top of the speed dial (km/h).
@export var fltSpeedTop: float = 100.0
## Grade at the ends of the slope gauge's scale (percent).
@export var fltGradeRange: float = 5.0
## How much steeper the ground in the slope gauge is drawn than it really is.
@export var fltTiltBoost: float = 10.0

const COL_FACE := Color(0.07, 0.11, 0.18, 0.9)
const COL_RIM := Color(0.82, 0.28, 0.2)
const COL_INK := Color(0.93, 0.94, 0.97)
const COL_NEEDLE := Color(1.0, 0.82, 0.3)
const COL_SKY := Color(0.36, 0.55, 0.8)
const COL_SNOW := Color(0.88, 0.91, 0.96)
const COL_GREEN := Color(0.35, 0.8, 0.45)
const COL_RED := Color(0.9, 0.28, 0.22)
## Needle sweep for the speed dial: from 7:30 round to 4:30, through 12.
const FLT_SWEEP_START := deg_to_rad(135.0)
const FLT_SWEEP := deg_to_rad(270.0)
## Half the slope gauge's scale round the top (radians each side of 12 o'clock).
const FLT_SLOPE_HALF := deg_to_rad(60.0)

var _fntDial: Font
var _fltGradeShown := 0.0 # Eased, so the needle doesn't jump at each track node.


func _ready() -> void:
	_fntDial = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(fltDelta: float) -> void:
	visible = nodTrain != null and nodTrain.visible and nodTrain.nodRailway != null and nodTrain.nodRailway.bolReady
	if not visible:
		return
	var fltGrade := nodTrain.get_grade_at(nodTrain.get_train_length() * 0.5) * float(nodTrain.get_direction()) * 100.0
	_fltGradeShown = lerpf(_fltGradeShown, fltGrade, 1.0 - exp(-3.0 * fltDelta))
	queue_redraw()


func _draw() -> void:
	if nodTrain == null:
		return
	var fltScale := size.y / 900.0
	var fltR := fltDiameter * 0.5 * fltScale
	var rctCard := nodPanel.get_card_rect() if nodPanel != null else Rect2()
	var fltY := size.y - 18.0 * fltScale - fltR - 16.0 * fltScale
	var fltLeft := size.x / 3.0
	var fltRight := size.x * 2.0 / 3.0
	if rctCard.size.x > 0.0:
		fltLeft = rctCard.position.x - fltGap * fltScale - fltR
		fltRight = rctCard.end.x + fltGap * fltScale + fltR
		fltY = rctCard.end.y - fltR - 16.0 * fltScale
	_speed_dial(Vector2(fltLeft, fltY), fltR)
	_slope_dial(Vector2(fltRight, fltY), fltR)
	_altitude(Vector2(fltRight, fltY - fltR - 10.0 * fltScale), fltR)


## The altitude read-out over the slope gauge: height up, then height against the snow line.
func _altitude(vc2Bottom: Vector2, fltR: float) -> void:
	if nodTrain.objPath == null:
		return
	var fltHeight := nodTrain.get_world_point(nodTrain.get_train_length() * 0.5).y
	var fltAbove := nodTrain.get_height_above_snow_line()
	var intBig := int(fltR * 0.17)
	var intSmall := int(fltR * 0.13)
	var strSnow := "at the snow line" if absf(fltAbove) < 5.0 else "%.0f m %s snow line" % [absf(fltAbove), "above" if fltAbove > 0.0 else "below"]
	_outlined(vc2Bottom - Vector2(0.0, intSmall * 1.1 + intBig * 1.05), "%.0f m up" % fltHeight, intBig)
	_outlined(vc2Bottom - Vector2(0.0, intSmall * 0.6), strSnow, intSmall)


# ---------------------------------------------------------------- the dials

func _speed_dial(vc2C: Vector2, fltR: float) -> void:
	var objDrive := nodTrain.objDrive
	var fltKmh := objDrive.fltSpeed * 3.6
	_face(vc2C, fltR)
	var intFont := int(fltR * 0.2)
	# The lever: power (green) up from the bottom on the right, brake (red) on the left.
	if objDrive.fltPowerNow > 0.01:
		draw_arc(vc2C, fltR * 0.36, PI * 0.5, PI * 0.5 - PI * 0.75 * objDrive.fltPowerNow, 24, COL_GREEN, fltR * 0.07)
	if objDrive.fltBrakeNow > 0.01:
		draw_arc(vc2C, fltR * 0.36, PI * 0.5, PI * 0.5 + PI * 0.75 * objDrive.fltBrakeNow, 24, COL_RED, fltR * 0.07)
	# Top speed.
	var fltLimit := _scale_angle(nodTrain.fltSpeedLimit * 3.6, 0.0, fltSpeedTop)
	draw_line(_at(vc2C, fltLimit, fltR * 0.7), _at(vc2C, fltLimit, fltR * 0.92), COL_RED, 3.0)
	var fltV := 0.0
	while fltV <= fltSpeedTop + 0.01:
		var fltA := _scale_angle(fltV, 0.0, fltSpeedTop)
		var bolMajor := roundi(fltV) % 20 == 0
		draw_line(_at(vc2C, fltA, fltR * (0.74 if bolMajor else 0.8)), _at(vc2C, fltA, fltR * 0.9), COL_INK, 2.0 if bolMajor else 1.0)
		if bolMajor:
			_text(_at(vc2C, fltA, fltR * 0.58), str(roundi(fltV)), int(intFont * 0.8))
		fltV += 10.0
	_text(vc2C + Vector2(0.0, -fltR * 0.28), "SPEED", int(intFont * 0.6), COL_RIM)
	_text(vc2C + Vector2(0.0, fltR * 0.62), "%d km/h" % roundi(fltKmh), int(intFont * 0.9))
	_needle(vc2C, _scale_angle(fltKmh, 0.0, fltSpeedTop), fltR * 0.82, fltR * 0.06)


func _slope_dial(vc2C: Vector2, fltR: float) -> void:
	var fltInner := fltR - 3.0
	draw_circle(vc2C, fltInner, COL_SKY)
	# The ground, tilted with the grade (uphill: rising to the right, the way you're going).
	var fltTilt := -atan(_fltGradeShown / 100.0 * fltTiltBoost)
	var xfmTilt := Transform2D(fltTilt, vc2C + Vector2(0.0, fltR * 0.12))
	var arrHalf := PackedVector2Array([Vector2(-3.0 * fltR, 0.0), Vector2(3.0 * fltR, 0.0),
			Vector2(3.0 * fltR, 4.0 * fltR), Vector2(-3.0 * fltR, 4.0 * fltR)])
	for arrPoly: PackedVector2Array in Geometry2D.intersect_polygons(_circle_points(vc2C, fltInner), xfmTilt * arrHalf):
		draw_colored_polygon(arrPoly, COL_SNOW)
	# A little train on the slope, facing right (the way you're going).
	draw_set_transform_matrix(xfmTilt)
	var fltU := fltR * 0.1
	draw_rect(Rect2(-fltU * 3.2, -fltU * 1.6, fltU * 2.6, fltU * 1.3), Color(0.55, 0.15, 0.12))
	draw_rect(Rect2(-fltU * 0.4, -fltU * 1.4, fltU * 2.6, fltU * 1.1), Color(0.15, 0.17, 0.2))
	draw_rect(Rect2(fltU * 1.2, -fltU * 2.2, fltU * 0.4, fltU * 0.9), Color(0.15, 0.17, 0.2))
	for fltX: float in [-2.5, -1.2, 0.3, 1.6]:
		draw_circle(Vector2(fltX * fltU, -fltU * 0.25), fltU * 0.28, Color(0.1, 0.1, 0.12))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# Scale round the top: 0 at 12 o'clock, uphill to the right.
	var intFont := int(fltR * 0.2)
	var fltPer := FLT_SLOPE_HALF / fltGradeRange
	for intI: int in range(-roundi(fltGradeRange), roundi(fltGradeRange) + 1):
		var fltA := -PI * 0.5 + fltPer * float(intI)
		var bolMajor := intI % 5 == 0
		draw_line(_at(vc2C, fltA, fltR * (0.74 if bolMajor else 0.8)), _at(vc2C, fltA, fltR * 0.92), COL_INK, 2.0 if bolMajor else 1.0)
	draw_arc(vc2C, fltR * 0.87, -PI * 0.5, -PI * 0.5 + FLT_SLOPE_HALF, 16, Color(COL_RED, 0.6), fltR * 0.04)
	draw_arc(vc2C, fltR * 0.87, -PI * 0.5 - FLT_SLOPE_HALF, -PI * 0.5, 16, Color(COL_GREEN, 0.6), fltR * 0.04)
	draw_arc(vc2C, fltR - 1.5, 0.0, TAU, 64, COL_RIM, 3.0, true)
	_text(vc2C + Vector2(0.0, -fltR * 0.3), "SLOPE", int(intFont * 0.6), COL_RIM)
	var fltAbs := absf(_fltGradeShown)
	var strWord := "level" if fltAbs < 0.05 else ("uphill" if _fltGradeShown > 0.0 else "downhill")
	var strText := strWord if fltAbs < 0.05 else "%s %.1f%%" % [strWord, fltAbs]
	_outlined(vc2C + Vector2(0.0, fltR * 0.62), strText, int(intFont * 0.8))
	var fltNeedle := -PI * 0.5 + fltPer * clampf(_fltGradeShown, -fltGradeRange, fltGradeRange)
	var vc2Tip := _at(vc2C, fltNeedle, fltR * 0.9)
	var vc2Base := _at(vc2C, fltNeedle, fltR * 0.66)
	var vc2Side := Vector2(cos(fltNeedle + PI * 0.5), sin(fltNeedle + PI * 0.5)) * fltR * 0.07
	draw_colored_polygon(PackedVector2Array([vc2Tip, vc2Base + vc2Side, vc2Base - vc2Side]), COL_NEEDLE)


# ---------------------------------------------------------------- pieces

func _face(vc2C: Vector2, fltR: float) -> void:
	draw_circle(vc2C, fltR, COL_FACE)
	draw_arc(vc2C, fltR - 1.5, 0.0, TAU, 64, COL_RIM, 3.0, true)


## Point on a dial at angle fltA (radians, screen: 0 is 3 o'clock, clockwise).
func _at(vc2C: Vector2, fltA: float, fltD: float) -> Vector2:
	return vc2C + Vector2(cos(fltA), sin(fltA)) * fltD


func _text(vc2Pos: Vector2, strText: String, intSize: int, colText: Color = COL_INK) -> void:
	var fltW := _fntDial.get_string_size(strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x
	draw_string(_fntDial, vc2Pos + Vector2(-fltW * 0.5, intSize * 0.35), strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, colText)


## Text with a dark outline, so it reads over the snow in the slope gauge.
func _outlined(vc2Pos: Vector2, strText: String, intSize: int) -> void:
	var fltW := _fntDial.get_string_size(strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x
	var vc2At := vc2Pos + Vector2(-fltW * 0.5, intSize * 0.35)
	draw_string_outline(_fntDial, vc2At, strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, 5, Color(0.0, 0.0, 0.0, 0.75))
	draw_string(_fntDial, vc2At, strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, COL_INK)


func _needle(vc2C: Vector2, fltA: float, fltLength: float, fltWidth: float) -> void:
	var vc2Tip := _at(vc2C, fltA, fltLength)
	var vc2Tail := _at(vc2C, fltA + PI, fltLength * 0.18)
	var vc2Side := Vector2(cos(fltA + PI * 0.5), sin(fltA + PI * 0.5)) * fltWidth
	draw_colored_polygon(PackedVector2Array([vc2Tail + vc2Side, vc2Tip, vc2Tail - vc2Side]), COL_NEEDLE)
	draw_circle(vc2C, fltWidth * 1.1, COL_NEEDLE.darkened(0.3))


func _scale_angle(fltV: float, fltLo: float, fltHi: float) -> float:
	return FLT_SWEEP_START + FLT_SWEEP * clampf((fltV - fltLo) / (fltHi - fltLo), 0.0, 1.0)


func _circle_points(vc2C: Vector2, fltR: float) -> PackedVector2Array:
	var arrPoints := PackedVector2Array()
	for intI: int in 48:
		arrPoints.append(_at(vc2C, TAU * float(intI) / 48.0, fltR))
	return arrPoints
