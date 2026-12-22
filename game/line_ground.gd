class_name LineGround
extends RefCounted
## What the railway does to the ground, over every route of the line: the one the train is on and
## the other sides of its valley forks. The world settings (SnowMountainSettings.objGround) ask it
## for the levelled ground, the trodden band and where trees keep off. With no fork it is just the
## one RailRoute's answers.
##
## Drop it in: you don't; RailLine makes one and gives it the routes. Everything here is safe on
## any thread: the list of routes is replaced, never changed.

var _mtxLock := Mutex.new()
var _objMain: RailRoute
## [RailRoute, first node that is its own], for the other sides.
var _arrSides: Array[Array] = []


func _init(objRoute: RailRoute) -> void:
	_objMain = objRoute


## The route the train is on, and the other sides ([RailRoute, first node past its points]).
func set_routes(objMain: RailRoute, arrSides: Array[Array]) -> void:
	_mtxLock.lock()
	_objMain = objMain
	_arrSides = arrSides
	_mtxLock.unlock()


func _routes() -> Array:
	_mtxLock.lock()
	var arrNow := [_objMain, _arrSides]
	_mtxLock.unlock()
	return arrNow


## The nearest track of another side: [RailRoute, its track_query() result], or [] when none is
## within RailRoute.FLT_REACH.
func _side_near(arrSides: Array, fltX: float, fltZ: float) -> Array:
	var arrBest := []
	var fltBest := RailRoute.FLT_REACH
	for arrSide: Array in arrSides:
		var objSide: RailRoute = arrSide[0]
		var vc4Q := objSide.range_query(fltX, fltZ, arrSide[1], 0x7FFFFFFF)
		if vc4Q.x < fltBest:
			fltBest = vc4Q.x
			arrBest = [objSide, vc4Q]
	return arrBest


## Metres to the nearest track of any route (INF when none is within RailRoute.FLT_REACH).
func track_distance(fltX: float, fltZ: float) -> float:
	var arrNow := _routes()
	var fltD := (arrNow[0] as RailRoute).track_query(fltX, fltZ).x
	var arrSide := _side_near(arrNow[1], fltX, fltZ)
	return fltD if arrSide.is_empty() else minf(fltD, (arrSide[1] as Vector4).x)


## The ground once every track bed is levelled in (RailRoute.shape_ground()).
func shape_ground(fltX: float, fltZ: float, fltH: float) -> float:
	var arrNow := _routes()
	var objMain: RailRoute = arrNow[0]
	var arrSide := _side_near(arrNow[1], fltX, fltZ)
	if arrSide.is_empty():
		return objMain.shape_ground(fltX, fltZ, fltH)
	var objSide: RailRoute = arrSide[0]
	var vc4Side: Vector4 = arrSide[1]
	var vc4Main := objMain.track_query(fltX, fltZ)
	if vc4Main.x >= RailRoute.FLT_REACH:
		return objSide.shape_stretch(vc4Side, fltH)
	return RailRoute._shape_two(objMain, vc4Main, objSide, vc4Side, fltH)


func near_flat(fltX: float, fltZ: float, fltExtra: float) -> bool:
	var arrNow := _routes()
	if (arrNow[0] as RailRoute).near_flat(fltX, fltZ, fltExtra):
		return true
	var arrSide := _side_near(arrNow[1], fltX, fltZ)
	return not arrSide.is_empty() and (arrSide[0] as RailRoute).near_flat_at(arrSide[1], fltExtra)


func trodden(fltX: float, fltZ: float) -> float:
	var arrNow := _routes()
	var fltMain := (arrNow[0] as RailRoute).trodden(fltX, fltZ)
	var arrSide := _side_near(arrNow[1], fltX, fltZ)
	return fltMain if arrSide.is_empty() else maxf(fltMain, (arrSide[0] as RailRoute).trodden_at(arrSide[1]))


func keeps_trees_off(fltX: float, fltZ: float) -> bool:
	var arrNow := _routes()
	if (arrNow[0] as RailRoute).keeps_trees_off(fltX, fltZ):
		return true
	var arrSide := _side_near(arrNow[1], fltX, fltZ)
	return not arrSide.is_empty() and (arrSide[0] as RailRoute).trees_off_at(arrSide[1])
