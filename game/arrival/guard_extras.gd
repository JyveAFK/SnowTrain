class_name GuardExtras
extends Node3D
## What goes on round a special guard (SpecialGuards, "extra"): "fireworks" over the station, more of them while
## the whistle goes, or "hearts" drifting up from the people on the platform.
##
## All are pictures that turn to the camera, drawn like the icons over people's heads: no particles, whose shaders
## take a browser seconds (see HANDOFF.md). The fireworks tell apart by shape, not only by colour.
##
## Drop it in: you don't; ArrivalScene puts one under the station and it goes once the train is well away.

const STR_PICTURE := "res://game/arrival/icons/%s.svg"
const ARR_FIREWORKS: Array[String] = ["firework_burst", "firework_ring", "firework_willow"]
const ARR_COLOURS: Array[Color] = [Color(1.0, 0.85, 0.35), Color(0.45, 0.7, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 0.55, 0.85)]
const FLT_AWAY := 75.0 # m in front of the camera, on average.
const FLT_UP_LEAST := 8.0 # Degrees over the horizon they burst at least,
const FLT_BELOW_TOP := 7.0 # and degrees below the top of the picture, up to FLT_BELOW_MORE more.
const FLT_BELOW_MORE := 6.0
const FLT_ASIDE := 24.0 # Degrees to either side of where it looks.
const FLT_BURST := 14.0 # m across.
const FLT_BURST_TIME := 1.9 # s
const FLT_HEART := 0.2 # m across.
const FLT_HEART_TIME := 3.2 # s
const FLT_HEART_RISE := 1.3 # m
const FLT_HEARTS_FROM := 0.75 # m from the middle of whoever they rise beside.

var _strWhat := ""
var _objCrowd: PlatformCrowd
var _fltNext := 1.0
var _fltLively := 0.0 # s left of the whistle.
var _rngWhere := RandomNumberGenerator.new() # (Its own: the scene's must not change with the date.)


func setup(strWhat: String, objCrowd: PlatformCrowd) -> void:
	name = "GuardExtras"
	_strWhat = strWhat
	_objCrowd = objCrowd


## More of it for fltSeconds.
func be_lively(fltSeconds: float) -> void:
	_fltLively = fltSeconds
	_fltNext = 0.0


func _process(fltDelta: float) -> void:
	_fltLively -= fltDelta
	_fltNext -= fltDelta
	if _fltNext > 0.0:
		return
	var bolLively := _fltLively > 0.0
	match _strWhat:
		"fireworks":
			_fltNext = _rngWhere.randf_range(0.3, 0.6) if bolLively else _rngWhere.randf_range(1.2, 2.6)
			_burst()
		"hearts":
			_fltNext = _rngWhere.randf_range(0.15, 0.3) if bolLively else _rngWhere.randf_range(0.4, 0.8)
			_heart()


## One firework in the sky the camera has before it.
func _burst() -> void:
	var camNow := get_viewport().get_camera_3d()
	if camNow == null:
		return
	var vc3Ahead := -camNow.global_basis.z
	vc3Ahead.y = 0.0
	if vc3Ahead.length_squared() < 0.0001:
		return
	var fltAway := FLT_AWAY * _rngWhere.randf_range(0.85, 1.2)
	var vc3At := vc3Ahead.normalized().rotated(Vector3.UP, deg_to_rad(_rngWhere.randf_range(-FLT_ASIDE, FLT_ASIDE))) * fltAway
	var fltTop := rad_to_deg(asin(clampf(-camNow.global_basis.z.y, -1.0, 1.0))) + camNow.fov * 0.5
	vc3At.y = fltAway * tan(deg_to_rad(clampf(fltTop - FLT_BELOW_TOP - _rngWhere.randf_range(0.0, FLT_BELOW_MORE), FLT_UP_LEAST, 45.0)))
	var strShape := ARR_FIREWORKS[_rngWhere.randi() % ARR_FIREWORKS.size()]
	var sprBurst := _picture(strShape, FLT_BURST * _rngWhere.randf_range(0.7, 1.15), ARR_COLOURS[_rngWhere.randi() % ARR_COLOURS.size()])
	if sprBurst == null:
		return
	sprBurst.position = to_local(camNow.global_position + vc3At)
	sprBurst.scale = Vector3.ONE * 0.05
	var twnBurst := sprBurst.create_tween()
	twnBurst.tween_property(sprBurst, "scale", Vector3.ONE, FLT_BURST_TIME * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	twnBurst.tween_property(sprBurst, "modulate:a", 0.0, FLT_BURST_TIME * 0.5)
	twnBurst.parallel().tween_property(sprBurst, "position:y", sprBurst.position.y - 1.5, FLT_BURST_TIME * 0.5)
	twnBurst.tween_callback(sprBurst.queue_free)


## A heart rising beside someone on the platform.
func _heart() -> void:
	var arrThere: Array[Walker] = []
	for varWho: Variant in _objCrowd.get_walkers():
		if is_instance_valid(varWho) and (varWho as Walker).is_visible_in_tree():
			arrThere.append(varWho as Walker)
	if arrThere.is_empty():
		return
	var objWho := arrThere[_rngWhere.randi() % arrThere.size()]
	var sprHeart := _picture("floating_heart", FLT_HEART * _rngWhere.randf_range(0.7, 1.3), Color.WHITE)
	if sprHeart == null:
		return
	var vc3From := Vector3(FLT_HEARTS_FROM, 0.0, 0.0).rotated(Vector3.UP, _rngWhere.randf_range(0.0, TAU))
	sprHeart.position = to_local(objWho.global_position + vc3From + Vector3.UP * _rngWhere.randf_range(0.6, 1.2))
	sprHeart.scale = Vector3.ONE * 0.05
	var twnHeart := sprHeart.create_tween()
	twnHeart.tween_property(sprHeart, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	twnHeart.parallel().tween_property(sprHeart, "position:y", sprHeart.position.y + FLT_HEART_RISE, FLT_HEART_TIME)
	twnHeart.parallel().tween_property(sprHeart, "modulate:a", 0.0, FLT_HEART_TIME * 0.35).set_delay(FLT_HEART_TIME * 0.65)
	twnHeart.tween_callback(sprHeart.queue_free)


func _picture(strPicture: String, fltAcross: float, colTint: Color) -> Sprite3D:
	var texPicture := load(STR_PICTURE % strPicture) as Texture2D
	if texPicture == null:
		return null
	var sprNew := Sprite3D.new()
	sprNew.texture = texPicture
	sprNew.pixel_size = fltAcross / float(texPicture.get_width())
	sprNew.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprNew.render_priority = 1 # After the glow of lit carriage windows, like the icons.
	sprNew.modulate = colTint
	add_child(sprNew)
	return sprNew
