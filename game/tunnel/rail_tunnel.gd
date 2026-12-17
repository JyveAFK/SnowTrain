class_name RailTunnel
extends RefCounted
## One tunnel on the line: the main-line distances of its two portals. The route planner
## (RailRoute) makes these where the line would otherwise run in a deep cutting: wherever
## the natural ground stays at least RailRoute.FLT_TUNNEL_COVER metres over the bed (on the
## centre line and either side) for RailRoute.FLT_TUNNEL_MIN metres or more. Inside, the
## ground is left as it was (the mountain stays whole over the line); at each portal it
## rises from the approach cutting's floor in a steep face.
##
## Drop it in: you don't; RailRoute makes them (get_tunnel()), the Railway draws them (Tunnel).

## 0 for the first tunnel, counting up along the line.
var intIndex := 0
## Main-line distances of the near and far portals (m).
var fltFrom := 0.0
var fltTo := 0.0


func get_length() -> float:
	return fltTo - fltFrom


## Metres inside the tunnel from the nearer portal at main-line distance fltS (negative outside).
func inside(fltS: float) -> float:
	return minf(fltS - fltFrom, fltTo - fltS)
