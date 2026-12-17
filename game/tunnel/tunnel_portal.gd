class_name TunnelPortal
extends Node3D
## One end of a railway tunnel, modelled on TerrainTunnel's TunnelEntrance: put it in the
## middle of the mouth at bed height, -Z pointing into the hill (so +Z faces out along the
## approach cutting). It holds the portal model (ModelOverride id "tunnel/portal") and cuts
## the ground away over the mouth: the ground shader includes shaders/tunnel_cutout.gdshaderinc
## (copied from TerrainTunnel) and push_cutouts() fills its uniforms for the nearest mouths.
##
## Drop it in: you don't; Tunnel makes two. The Railway calls push_cutouts() each frame with
## the terrain's material.

const STR_PORTAL := "tunnel/portal"
## How high the middle of the cut is above the bed (m), its radius, how far into the hill it
## reaches and how far out in front (m). The cut covers the bore (RailTunnelMesh) and a
## little more; the portal model hides the edge.
const FLT_CUT_CENTRE := 3.0
const FLT_CUT_RADIUS := 3.4
const FLT_CUT_DEPTH := 14.0
const FLT_CUT_REACH := 0.6
## The shader takes this many mouths at once (tunnel_cutout.gdshaderinc).
const INT_MAX_CUTS := 8

static var _arrLive: Array[TunnelPortal] = []


func _enter_tree() -> void:
	_arrLive.append(self)


func _exit_tree() -> void:
	_arrLive.erase(self)


## Adds the portal model (your own, or the placeholder).
func add_model() -> void:
	var nodModel := ModelOverride.instantiate(STR_PORTAL)
	if nodModel != null:
		nodModel.name = "Model"
		add_child(nodModel)


## Fills the cutout uniforms of each material with the INT_MAX_CUTS mouths nearest vc3Near
## (scene space).
static func push_cutouts(arrMaterials: Array[ShaderMaterial], vc3Near: Vector3) -> void:
	var arrNear: Array[TunnelPortal] = []
	for nodPortal: TunnelPortal in _arrLive:
		if nodPortal.is_inside_tree():
			arrNear.append(nodPortal)
	arrNear.sort_custom(func(nodA: TunnelPortal, nodB: TunnelPortal) -> bool:
		return nodA.global_position.distance_squared_to(vc3Near) < nodB.global_position.distance_squared_to(vc3Near))
	var arrInverse: Array[Projection] = []
	var arrSize: Array[Vector4] = []
	for intI: int in INT_MAX_CUTS:
		if intI < arrNear.size():
			var xfmMouth := arrNear[intI].global_transform.orthonormalized()
			xfmMouth.origin += Vector3.UP * FLT_CUT_CENTRE
			arrInverse.append(Projection(xfmMouth.affine_inverse()))
			arrSize.append(Vector4(FLT_CUT_RADIUS, FLT_CUT_DEPTH, FLT_CUT_REACH, 0.0))
		else:
			arrInverse.append(Projection.IDENTITY)
			arrSize.append(Vector4.ZERO)
	var intCount := mini(arrNear.size(), INT_MAX_CUTS)
	for matHost: ShaderMaterial in arrMaterials:
		if matHost == null:
			continue
		matHost.set_shader_parameter("tunnel_cut_inverse", arrInverse)
		matHost.set_shader_parameter("tunnel_cut_size", arrSize)
		matHost.set_shader_parameter("tunnel_cut_count", intCount)
