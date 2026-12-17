class_name Crossing
extends Node3D
## Where the line crosses itself, drawn: a bridge (deck lengths along the upper track, an
## abutment at each end and piers down to the ground, kept clear of the lower track) or a
## level crossing (boards over the diamond, along each track).
##
## Drop it in: you don't; the Railway node makes one for each crossing near the train.
## build() lays it out from a RailCrossing. Every piece comes from a ModelOverride id (see
## model_placeholders.cfg and tools/build_crossing.gd, whose header gives the size, origin
## and facing your own models should keep), so your models in user_models/ are used where
## you have them.
##
## Like the track chunks, its children are placed relative to `vc2At` (world x, z where the
## centre lines meet) and the node itself is put there in scene space, so it follows the
## terrain's floating origin.

const STR_DECK := "bridge/deck"
const STR_PIER := "bridge/pier"
const STR_ABUTMENT := "bridge/abutment"
const STR_DIAMOND := "crossing/diamond"

const FLT_DECK_LENGTH := 10.0 # m per deck piece.
const FLT_PIER_SPACING := 16.0 # m between piers, at most.
const FLT_PIER_TOP := -1.5 # m below the bed.
const FLT_PIER_CLEAR := 2.0 # m kept between a pier and the lower track's levelled ground.

var objCrossing: RailCrossing
## World x, z where the centre lines meet; the node is placed here (in scene space).
var vc2At := Vector2.ZERO

var _objRoute: RailRoute


## Lays the crossing out for objNewCrossing on objRoute. cbGround gives the ground height at
## a world x, z (with the railway levelled in), for the piers.
func build(objRoute: RailRoute, objNewCrossing: RailCrossing, cbGround: Callable) -> void:
	_objRoute = objRoute
	objCrossing = objNewCrossing
	vc2At = objCrossing.vc2At
	name = "Crossing%d" % objCrossing.intIndex
	if objCrossing.enmKind == RailCrossing.Kind.LEVEL:
		_place(STR_DIAMOND, objCrossing.fltNewAt, Vector3.ZERO, 1.0)
		_place(STR_DIAMOND, objCrossing.fltOldAt, Vector3.ZERO, 1.0)
		return
	var fltFrom := objCrossing.fltSpanFrom
	var fltTo := objCrossing.fltSpanTo
	var intCount := maxi(ceili((fltTo - fltFrom) / FLT_DECK_LENGTH), 1)
	var fltPiece := (fltTo - fltFrom) / float(intCount)
	for intI: int in intCount:
		var nodDeck := _place(STR_DECK, fltFrom + (float(intI) + 0.5) * fltPiece, Vector3.ZERO, 1.0)
		if nodDeck != null:
			nodDeck.scale.z *= fltPiece / FLT_DECK_LENGTH
	_place(STR_ABUTMENT, fltFrom, Vector3.ZERO, 1.0)
	_place(STR_ABUTMENT, fltTo, Vector3.ZERO, -1.0)
	# Piers evenly between the ends, skipping any over the lower track.
	var intGaps := maxi(ceili((fltTo - fltFrom) / FLT_PIER_SPACING), 1)
	for intI: int in range(1, intGaps):
		var fltS := lerpf(fltFrom, fltTo, float(intI) / float(intGaps))
		var vc3P := objRoute.sample_point(fltS)
		var vc4Low := objRoute.other_stretch_query(vc3P.x, vc3P.z, fltS)
		if vc4Low.x < objRoute.flat_half_width(vc4Low) + FLT_PIER_CLEAR + 4.0:
			continue
		var fltDrop := vc3P.y + FLT_PIER_TOP - float(cbGround.call(vc3P.x, vc3P.z))
		if fltDrop < 1.0:
			continue
		var nodPier := _place(STR_PIER, fltS, Vector3.UP * FLT_PIER_TOP, 1.0, false)
		if nodPier != null:
			nodPier.scale.y *= fltDrop + 1.0


## A piece from ModelOverride at fltS along the line, vc3Off from the bed there (x across,
## y up), -Z along the line (fltFacing 1) or back along it (-1); tilted with the grade
## unless bolTilt is false (piers stand upright).
func _place(strId: String, fltS: float, vc3Off: Vector3, fltFacing: float, bolTilt: bool = true) -> Node3D:
	var nodPiece := ModelOverride.instantiate(strId)
	if nodPiece == null:
		return null
	var vc3Fwd := _objRoute.sample_forward(fltS)
	if not bolTilt:
		vc3Fwd = Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
	var basFace := Basis.looking_at(vc3Fwd * fltFacing, Vector3.UP)
	var vc3At := _objRoute.sample_point(fltS) + basFace * Vector3(vc3Off.x, 0.0, 0.0) + Vector3.UP * vc3Off.y
	# Keep any offset, turn or scale your model map gave the piece, in its own frame.
	nodPiece.transform = Transform3D(basFace, vc3At - Vector3(vc2At.x, 0.0, vc2At.y)) * nodPiece.transform
	add_child(nodPiece)
	return nodPiece
