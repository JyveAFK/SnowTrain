extends "res://tools/build_regulars.gd"
## Builds the placeholders of the slow stories (game/arrival/slow_stories.gd) in
## game/arrival/placeholders/stories/: the people (ids people/*) and what goes with them (ids story/*). Your own models
## replace them through ModelOverride (res://model_placeholders.cfg).
##
## The contract is build_regulars.gd's. People: metres, origin at the feet, -Z forward, animations by name; their
## heights are in SlowStories.DIC_PEOPLE. Things:
## - held (violin, violin_case, sandwich, carrot, sock, tea_for_two, loaf, bread_basket, kite, scarf_1 to _3, broom,
##   lighting_pole, watering_can, porter_cap_held): the origin is where the hands are, 0.75 m up;
## - worn (blanket, umbrella, porter_cap, kite_flying): the origin is at the feet of whoever has it (1.6 m tall,
##   robin 1.05 m for the kite);
## - pushed (pram, luggage_trolley, luggage_trolley_full): origin on the ground, they are behind it at +Z 0.8 m;
## - standing on the platform (the rest): origin on the ground, -Z to the train, about 1 m across at most;
##   scarf_family goes round the necks of three people 0.6 m apart along X.
## - puppy_tail: sticks out along -Z from the origin.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_stories.gd

const COL_SNOW := Color(0.95, 0.97, 1.0)
const COL_GREY := Color(0.6, 0.6, 0.63)
const COL_PURPLE := Color(0.54, 0.34, 0.66)
const COL_STRAW := Color(0.88, 0.74, 0.4)
const COL_GREEN := Color(0.25, 0.45, 0.22)
const COL_BLUE := Color(0.18, 0.36, 0.62)
const COL_LEAF := Color(0.85, 0.47, 0.12)
const COL_BREAD := Color(0.8, 0.55, 0.25)
## Everyone: coat, sleeve (the coat's if left out), skin, hair (colour), and what they have on ("wears", see _dress());
## "wide": the coat's radius; "small": a child, this much of the size.
const DIC_LOOKS: Dictionary = {
	"hazel": {"coat": Color(0.2, 0.32, 0.6), "skin": COL_SKIN, "hair": Color(0.42, 0.2, 0.08), "wears": ["skirt", "long hair", "beret", "light scarf"]},
	"rowan": {"coat": Color(0.24, 0.32, 0.28), "skin": COL_BROWN_SKIN, "hair": COL_BLACK, "wears": ["short hair", "glasses", "satchel"]},
	"jasper": {"coat": Color(0.95, 0.8, 0.2), "sleeve": COL_BLUE, "skin": COL_BROWN_SKIN, "hair": COL_BLACK, "wears": ["short hair", "peaked cap"], "small": 0.68},
	"wilf": {"coat": Color(0.2, 0.5, 0.75), "skin": COL_SKIN, "hair": Color(0.8, 0.6, 0.3), "wears": ["bobble hat", "light scarf"], "small": 0.62},
	"grimble": {"coat": Color(0.3, 0.3, 0.33), "skin": COL_SKIN, "hair": COL_GREY, "wears": ["bowler", "eyebrows", "moustache", "briefcase"], "wide": 0.26},
	"dot": {"coat": Color(0.96, 0.62, 0.7), "skin": COL_BROWN_SKIN, "hair": COL_BLACK, "wears": ["skirt", "bunches"], "small": 0.6},
	"viola": {"coat": Color(0.12, 0.1, 0.16), "skin": COL_SKIN, "hair": Color(0.75, 0.4, 0.15), "wears": ["skirt", "long hair"]},
	"albert": {"coat": Color(0.45, 0.24, 0.16), "skin": COL_SKIN, "hair": COL_WHITE, "wears": ["beard", "flat cap"], "wide": 0.27},
	"stanley": {"coat": Color(0.82, 0.78, 0.62), "skin": COL_BROWN_SKIN, "hair": COL_WHITE, "wears": ["bald", "glasses", "moustache", "bow tie"]},
	"nell": {"coat": Color(0.85, 0.55, 0.25), "skin": COL_BROWN_SKIN, "hair": Color(0.15, 0.08, 0.05), "wears": ["skirt", "bun"]},
	"tom": {"coat": Color(0.3, 0.42, 0.32), "skin": COL_SKIN, "hair": Color(0.7, 0.35, 0.12), "wears": ["short hair", "ginger beard"], "wide": 0.26},
	"ivy": {"coat": Color(0.7, 0.62, 0.82), "skin": COL_BROWN_SKIN, "hair": COL_WHITE, "wears": ["skirt", "bun", "glasses", "shawl"]},
	"bea": {"coat": Color(0.97, 0.9, 0.55), "skin": COL_BROWN_SKIN, "hair": Color(0.15, 0.08, 0.05), "wears": ["skirt", "top knot"], "small": 0.45},
	"alfie": {"coat": Color(0.24, 0.3, 0.48), "skin": COL_SKIN, "hair": Color(0.85, 0.65, 0.3), "wears": ["short hair", "buttons"]},
	"briggs": {"coat": Color(0.16, 0.2, 0.34), "skin": COL_SKIN, "hair": COL_WHITE, "wears": ["short hair", "beard", "buttons"], "wide": 0.29},
	"fern": {"coat": Color(0.36, 0.52, 0.26), "sleeve": COL_WHITE, "skin": COL_SKIN, "hair": Color(0.35, 0.2, 0.1), "wears": ["long hair", "straw hat", "apron"]},
	"robin": {"coat": COL_WHITE, "sleeve": COL_RED, "skin": COL_SKIN, "hair": Color(0.3, 0.17, 0.08), "wears": ["short hair", "stripes"], "small": 0.66},
	"twig": {"coat": Color(0.5, 0.42, 0.22), "skin": COL_SKIN, "hair": COL_GREY, "wears": ["short hair", "moustache", "flat cap", "light scarf"], "wide": 0.2},
	"purl": {"coat": Color(0.62, 0.3, 0.4), "skin": COL_SKIN, "hair": COL_WHITE, "wears": ["skirt", "bun", "glasses"], "wide": 0.27},
	"bettina": {"coat": Color(0.93, 0.9, 0.84), "skin": COL_BROWN_SKIN, "hair": COL_BLACK, "wears": ["baker hat", "apron"], "wide": 0.28},
	"morris": {"coat": Color(0.4, 0.45, 0.55), "skin": COL_SKIN, "hair": Color(0.25, 0.15, 0.08), "wears": ["short hair", "tie", "briefcase"]},
	"wick": {"coat": Color(0.22, 0.2, 0.18), "skin": COL_BROWN_SKIN, "hair": COL_GREY, "wears": ["short hair", "top hat", "light scarf"], "wide": 0.22},
	"pip": {"coat": Color(0.75, 0.5, 0.2), "skin": COL_SKIN, "hair": Color(0.7, 0.35, 0.12), "wears": ["long hair", "bobble hat"], "small": 0.6},
	"stella": {"coat": Color(0.13, 0.14, 0.34), "skin": COL_BROWN_SKIN, "hair": COL_BLACK, "wears": ["long hair", "stars"]},
}


func _build_all() -> int:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER + "stories/")
	var intErrors := 0
	for strWho: String in DIC_LOOKS:
		intErrors += _save(_dress(strWho.capitalize(), DIC_LOOKS[strWho]), "stories/%s.tscn" % strWho)
	var nodPuppy := _root("Pickle")
	var nodDog := _dog("Figure", Color(0.2, 0.17, 0.16), Color(0.1, 0.08, 0.08), COL_GOLD)
	nodDog.scale = Vector3.ONE * 0.68
	nodPuppy.add_child(nodDog)
	intErrors += _save(nodPuppy, "stories/pickle.tscn")
	for strThing: String in ["blanket", "bread_basket", "broom", "carrot", "chess_table", "kite", "kite_flying", "kite_post", "kite_post_empty", "lantern_post", "lantern_post_lit",
			"leaf_pile", "leaf_pile_big", "lighting_pole", "loaf", "luggage_trolley", "luggage_trolley_full", "porter_cap", "porter_cap_held", "pram", "puppy_tail", "sandwich", "scarf_1", "scarf_2",
			"scarf_3", "scarf_family", "snowman_1", "snowman_2", "snowman_3", "snowman_4", "snowman_done", "snowman_puddle", "sock", "tea_for_two", "telescope", "tub_soil", "tub_sprout",
			"umbrella", "violin", "violin_case", "watering_can"]:
		var nodThing := _root(strThing.to_pascal_case())
		_build_thing(nodThing, strThing)
		intErrors += _save(nodThing, "stories/%s.tscn" % strThing)
	return intErrors


# ---------------------------------------------------------------- people

func _dress(strName: String, dicLook: Dictionary) -> Node3D:
	var nodRoot := _root(strName)
	var colCoat: Color = dicLook.coat
	var colHair: Color = dicLook.hair
	var fltWide: float = dicLook.get("wide", 0.24)
	var nodBody := _person(nodRoot, colCoat, dicLook.get("sleeve", colCoat), dicLook.skin, fltWide)
	for strWears: String in dicLook.wears:
		match strWears:
			"skirt":
				_cylinder(nodBody, "Skirt", 0.2, 0.35, 0.5, Vector3(0, 0.6, 0), colCoat)
			"short hair":
				_sphere(nodBody, "Hair", 0.185, Vector3(0, 1.5, 0.045), colHair)
			"long hair":
				_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.48, 0.05), colHair)
				_box(nodBody, "Hair", Vector3(0.32, 0.36, 0.12), Vector3(0, 1.3, 0.14), colHair)
			"bald":
				for fltX: float in [-0.15, 0.15]:
					_sphere(nodBody, "Hair", 0.07, Vector3(fltX, 1.46, 0.05), colHair)
			"bun", "top knot":
				_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.48, 0.04), colHair)
				_sphere(nodBody, "Bun", 0.09, Vector3(0, 1.69, 0.0 if strWears == "top knot" else 0.08), colHair)
			"bunches":
				_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.49, 0.04), colHair)
				for fltX: float in [-0.22, 0.22]:
					_sphere(nodBody, "Bunch", 0.1, Vector3(fltX, 1.52, 0.02), colHair)
					_sphere(nodBody, "Ribbon", 0.04, Vector3(fltX * 0.8, 1.55, 0.0), COL_WHITE)
			"beret":
				_cylinder(nodBody, "Beret", 0.21, 0.17, 0.07, Vector3(0.04, 1.63, 0.02), COL_STRAW)
			"flat cap":
				_cylinder(nodBody, "Cap", 0.2, 0.2, 0.08, Vector3(0, 1.6, -0.02), Color(0.35, 0.33, 0.3))
				_box(nodBody, "Peak", Vector3(0.26, 0.03, 0.12), Vector3(0, 1.57, -0.21), Color(0.28, 0.26, 0.24))
			"peaked cap":
				_sphere(nodBody, "Cap", 0.19, Vector3(0, 1.53, 0.01), COL_BLUE)
				_box(nodBody, "Peak", Vector3(0.22, 0.03, 0.16), Vector3(0, 1.56, -0.22), COL_BLUE)
			"bobble hat":
				_sphere(nodBody, "Hat", 0.195, Vector3(0, 1.54, 0.03), COL_WHITE)
				_cylinder(nodBody, "Band", 0.195, 0.195, 0.07, Vector3(0, 1.54, 0.01), COL_BLUE)
				_sphere(nodBody, "Bobble", 0.07, Vector3(0, 1.76, 0.03), COL_BLUE)
			"bowler":
				_cylinder(nodBody, "Brim", 0.25, 0.25, 0.025, Vector3(0, 1.57, 0), COL_BLACK)
				_sphere(nodBody, "Bowler", 0.175, Vector3(0, 1.6, 0), COL_BLACK)
			"top hat":
				_cylinder(nodBody, "Brim", 0.25, 0.25, 0.025, Vector3(0, 1.59, 0), COL_BLACK)
				_cylinder(nodBody, "Hat", 0.16, 0.16, 0.26, Vector3(0, 1.72, 0), COL_BLACK)
				_cylinder(nodBody, "Band", 0.165, 0.165, 0.05, Vector3(0, 1.63, 0), COL_GOLD)
			"straw hat":
				_cylinder(nodBody, "Brim", 0.33, 0.33, 0.025, Vector3(0, 1.58, 0), COL_STRAW)
				_cylinder(nodBody, "Crown", 0.15, 0.18, 0.13, Vector3(0, 1.65, 0), COL_STRAW)
			"baker hat":
				_cylinder(nodBody, "Band", 0.16, 0.16, 0.12, Vector3(0, 1.63, 0), COL_WHITE)
				_sphere(nodBody, "Puff", 0.2, Vector3(0, 1.75, 0), COL_WHITE)
			"light scarf":
				_cylinder(nodBody, "Scarf", 0.17, 0.19, 0.1, Vector3(0, 1.27, 0), COL_STRAW)
				_box(nodBody, "Scarf end", Vector3(0.1, 0.32, 0.04), Vector3(0.08, 1.08, -fltWide), COL_STRAW)
			"shawl":
				_cylinder(nodBody, "Shawl", 0.18, 0.33, 0.28, Vector3(0, 1.13, 0), COL_WHITE)
			"glasses":
				for fltX: float in [-0.07, 0.07]:
					var mshRim := TorusMesh.new()
					mshRim.inner_radius = 0.043
					mshRim.outer_radius = 0.055
					mshRim.rings = 16
					mshRim.ring_segments = 6
					_add(nodBody, "Glasses", mshRim, Vector3(fltX, 1.48, -0.178), COL_BLACK).rotation.x = PI * 0.5
				_box(nodBody, "Bridge", Vector3(0.04, 0.012, 0.012), Vector3(0, 1.48, -0.18), COL_BLACK)
			"eyebrows":
				for fltX: float in [-1.0, 1.0]:
					var nodBrow := _box(nodBody, "Eyebrow", Vector3(0.09, 0.03, 0.03), Vector3(0.07 * fltX, 1.52, -0.165), COL_GREY)
					nodBrow.rotation.z = 0.45 * fltX
			"moustache":
				_box(nodBody, "Moustache", Vector3(0.17, 0.045, 0.04), Vector3(0, 1.4, -0.165), colHair)
			"beard", "ginger beard":
				_sphere(nodBody, "Beard", 0.14, Vector3(0, 1.36, -0.08), colHair)
			"bow tie":
				_box(nodBody, "Bow tie", Vector3(0.16, 0.07, 0.04), Vector3(0, 1.21, -0.2), COL_BLUE)
			"tie":
				_box(nodBody, "Shirt", Vector3(0.14, 0.3, 0.04), Vector3(0, 1.12, -0.215), COL_WHITE)
				_box(nodBody, "Tie", Vector3(0.05, 0.3, 0.04), Vector3(0, 1.1, -0.23), COL_RED)
			"apron":
				_box(nodBody, "Apron", Vector3(0.36, 0.66, 0.05), Vector3(0, 0.76, -fltWide), COL_WHITE if strName != "Fern" else COL_WOOD)
			"buttons":
				for fltY: float in [0.8, 0.95, 1.1]:
					for fltX: float in [-0.07, 0.07]:
						_sphere(nodBody, "Button", 0.025, Vector3(fltX, fltY, -fltWide + 0.005), COL_GOLD)
			"stripes":
				for fltY: float in [0.7, 0.88, 1.06]:
					_cylinder(nodBody, "Stripe", fltWide + 0.006, fltWide + 0.006, 0.07, Vector3(0, fltY, 0), COL_RED)
			"stars":
				for vc3Star: Vector3 in [Vector3(-0.1, 1.05, -0.215), Vector3(0.09, 0.93, -0.23), Vector3(-0.05, 0.78, -0.24), Vector3(0.12, 0.65, -0.215)]:
					var nodStar := _box(nodBody, "Star", Vector3(0.05, 0.05, 0.02), vc3Star, COL_GOLD)
					nodStar.rotation.z = PI * 0.25
			"satchel":
				_box(nodBody, "Satchel", Vector3(0.1, 0.24, 0.3), Vector3(fltWide + 0.04, 0.72, 0.04), COL_WOOD)
			"briefcase":
				var nodArm := nodBody.get_node("ArmL") as Node3D
				_box(nodArm, "Briefcase", Vector3(0.09, 0.26, 0.36), Vector3(0, -0.66, 0), COL_WOOD)
	if dicLook.has("small"):
		return _shrink(nodRoot, dicLook.small)
	return nodRoot


# ---------------------------------------------------------------- things

func _build_thing(nodRoot: Node3D, strThing: String) -> void:
	match strThing:
		"blanket":
			_cylinder(nodRoot, "Blanket", 0.2, 0.36, 0.62, Vector3(0, 0.98, 0.03), Color(0.28, 0.42, 0.62))
			for fltY: float in [0.75, 0.95, 1.15]:
				_cylinder(nodRoot, "Check", 0.365 - (fltY - 0.67) * 0.26, 0.375 - (fltY - 0.67) * 0.26, 0.04, Vector3(0, fltY, 0.03), COL_STRAW)
		"bread_basket":
			_basket(nodRoot)
			for intI: int in 4:
				var nodLoaf := _cylinder(nodRoot, "Loaf", 0.045, 0.045, 0.42, Vector3(-0.13 + 0.09 * float(intI), 0.2, 0.03 * float(intI % 2)), COL_BREAD)
				nodLoaf.rotation.x = 1.1
		"loaf":
			var nodLoaf := _sphere(nodRoot, "Loaf", 0.13, Vector3(0, 0.1, 0), COL_BREAD)
			nodLoaf.scale = Vector3(1.5, 0.8, 0.9)
		"broom":
			_pole(nodRoot, 1.7)
			_cylinder(nodRoot, "Twigs", 0.05, 0.17, 0.4, Vector3(0, -0.52, 0), COL_STRAW)
		"lighting_pole":
			_pole(nodRoot, 1.9)
			_sphere(nodRoot, "Wick", 0.05, Vector3(0, 1.17, 0), Color(1.0, 0.75, 0.25)).material_override = _glow(Color(1.0, 0.75, 0.25))
		"carrot":
			var nodCarrot := _cylinder(nodRoot, "Carrot", 0.05, 0.005, 0.3, Vector3(0, 0.12, 0), Color(0.95, 0.52, 0.12))
			nodCarrot.rotation.z = 1.2
			_box(nodRoot, "Leaves", Vector3(0.12, 0.05, 0.05), Vector3(-0.2, 0.18, 0), COL_GREEN)
		"chess_table":
			_cylinder(nodRoot, "Foot", 0.2, 0.24, 0.05, Vector3(0, 0.025, 0), COL_WOOD)
			_cylinder(nodRoot, "Leg", 0.05, 0.05, 0.72, Vector3(0, 0.38, 0), COL_WOOD)
			_box(nodRoot, "Board", Vector3(0.62, 0.05, 0.62), Vector3(0, 0.76, 0), COL_WOOD)
			for intI: int in 64:
				if (floori(intI / 8.0) + intI) % 2 == 0:
					_box(nodRoot, "Square", Vector3(0.065, 0.01, 0.065), Vector3(-0.2275 + 0.065 * float(intI % 8), 0.787, -0.2275 + 0.065 * floorf(intI / 8.0)), COL_WHITE)
			for arrPiece: Array in [[-0.2, -0.16, 0], [-0.2, 0.03, 0], [-0.13, 0.1, 0], [-0.03, -0.1, 0], [0.2, -0.1, 1], [0.2, 0.16, 1], [0.1, 0.03, 1], [0.03, 0.2, 1]]:
				var colPiece := COL_WHITE if arrPiece[2] == 0 else COL_BLACK
				_cylinder(nodRoot, "Piece", 0.015, 0.03, 0.11, Vector3(arrPiece[0], 0.84, arrPiece[1]), colPiece)
				_sphere(nodRoot, "Piece top", 0.025, Vector3(arrPiece[0], 0.905, arrPiece[1]), colPiece)
		"kite":
			_kite(nodRoot, Vector3(0, 0.25, -0.05), 1.0)
		"kite_flying":
			_kite(nodRoot, Vector3(0.45, 2.15, -0.5), 1.0)
			_line(nodRoot, "String", Vector3(0.18, 0.7, -0.25), Vector3(0.45, 1.95, -0.5), 0.008, COL_WHITE)
		"kite_post", "kite_post_empty":
			_cylinder(nodRoot, "Post", 0.05, 0.06, 2.1, Vector3(0, 1.05, 0), COL_WOOD)
			for fltY: float in [1.62, 1.86]:
				_box(nodRoot, "Arm", Vector3(0.62, 0.15, 0.04), Vector3(0.16 if fltY > 1.7 else -0.16, fltY, -0.06), COL_WHITE)
			if strThing == "kite_post":
				_kite(nodRoot, Vector3(0.05, 2.12, -0.12), 0.9)
		"lantern_post", "lantern_post_lit":
			var bolLit := strThing == "lantern_post_lit"
			_cylinder(nodRoot, "Foot", 0.1, 0.16, 0.1, Vector3(0, 0.05, 0), COL_BLACK)
			_cylinder(nodRoot, "Post", 0.03, 0.04, 1.5, Vector3(0, 0.8, 0), COL_BLACK)
			var nodGlass := _box(nodRoot, "Lantern", Vector3(0.2, 0.26, 0.2), Vector3(0, 1.68, 0), Color(0.35, 0.38, 0.42))
			if bolLit:
				nodGlass.material_override = _glow(Color(1.0, 0.8, 0.4))
			_cylinder(nodRoot, "Lid", 0.03, 0.19, 0.12, Vector3(0, 1.87, 0), COL_BLACK)
			if bolLit:
				var lgtLantern := OmniLight3D.new()
				lgtLantern.name = "Light"
				lgtLantern.light_color = Color(1.0, 0.8, 0.5)
				lgtLantern.light_energy = 1.6
				lgtLantern.omni_range = 6.0
				lgtLantern.position = Vector3(0, 1.7, -0.25)
				nodRoot.add_child(lgtLantern)
		"leaf_pile", "leaf_pile_big":
			_leaves(nodRoot, 60 if strThing == "leaf_pile" else 150, 0.38 if strThing == "leaf_pile" else 0.62)
		"luggage_trolley", "luggage_trolley_full":
			_box(nodRoot, "Bed", Vector3(0.6, 0.06, 0.95), Vector3(0, 0.26, 0), COL_WOOD)
			for fltX: float in [-0.27, 0.27]:
				_line(nodRoot, "Handle", Vector3(fltX, 0.28, 0.45), Vector3(fltX, 0.95, 0.6), 0.025, COL_RED)
				for fltZ: float in [-0.32, 0.32]:
					var nodWheel := _cylinder(nodRoot, "Wheel", 0.12, 0.12, 0.05, Vector3(fltX * 1.15, 0.12, fltZ), COL_BLACK)
					nodWheel.rotation.z = PI * 0.5
			_line(nodRoot, "Bar", Vector3(-0.27, 0.95, 0.6), Vector3(0.27, 0.95, 0.6), 0.025, COL_RED)
			if strThing == "luggage_trolley_full":
				for arrBox: Array in [[Vector3(0.5, 0.3, 0.42), Vector3(0, 0.44, 0.2), COL_BREAD], [Vector3(0.44, 0.34, 0.36), Vector3(0.02, 0.46, -0.23), COL_BLUE], [Vector3(0.36, 0.24, 0.34), Vector3(-0.02, 0.71, 0.15), COL_WHITE], [Vector3(0.24, 0.18, 0.24), Vector3(0.03, 0.72, -0.2), COL_RED]]:
					_box(nodRoot, "Parcel", arrBox[0], arrBox[1], arrBox[2])
					_box(nodRoot, "String", Vector3(arrBox[0].x + 0.01, arrBox[0].y + 0.01, 0.03), arrBox[1], COL_WOOD)
		"porter_cap":
			_cap(nodRoot, Vector3(0, 1.62, 0.01))
		"porter_cap_held":
			_cap(nodRoot, Vector3(0, 0.1, 0))
		"pram":
			for fltX: float in [-0.24, 0.24]:
				for fltZ: float in [-0.26, 0.26]:
					var nodWheel := _cylinder(nodRoot, "Wheel", 0.15, 0.15, 0.03, Vector3(fltX, 0.15, fltZ), COL_BLACK)
					nodWheel.rotation.z = PI * 0.5
				_line(nodRoot, "Handle", Vector3(fltX * 0.9, 0.62, 0.4), Vector3(fltX * 0.9, 0.95, 0.6), 0.02, COL_GOLD)
			_line(nodRoot, "Bar", Vector3(-0.22, 0.95, 0.6), Vector3(0.22, 0.95, 0.6), 0.025, COL_WOOD)
			_box(nodRoot, "Basket", Vector3(0.44, 0.3, 0.8), Vector3(0, 0.5, 0), COL_BLUE)
			_box(nodRoot, "Cover", Vector3(0.4, 0.06, 0.42), Vector3(0, 0.66, 0.16), COL_WHITE)
			var nodHood := _cylinder(nodRoot, "Hood", 0.27, 0.27, 0.45, Vector3(0, 0.66, -0.22), COL_BLUE)
			nodHood.rotation.z = PI * 0.5
			_sphere(nodRoot, "Baby", 0.1, Vector3(0, 0.76, 0.03), COL_BROWN_SKIN)
		"puppy_tail":
			var nodTail := _cylinder(nodRoot, "Tail", 0.045, 0.065, 0.62, Vector3(0, 0.12, -0.36), Color(0.2, 0.17, 0.16))
			nodTail.rotation.x = -1.15
			_sphere(nodRoot, "Tip", 0.07, Vector3(0, 0.26, -0.66), COL_WHITE)
		"sandwich":
			_box(nodRoot, "Bread", Vector3(0.24, 0.035, 0.18), Vector3(0, 0.1, 0), COL_STRAW)
			_box(nodRoot, "Lettuce", Vector3(0.27, 0.02, 0.2), Vector3(0, 0.13, 0), Color(0.45, 0.7, 0.25))
			_box(nodRoot, "Cheese", Vector3(0.23, 0.025, 0.17), Vector3(0, 0.15, 0), Color(0.98, 0.8, 0.25))
			_box(nodRoot, "Bread", Vector3(0.24, 0.035, 0.18), Vector3(0, 0.18, 0), COL_STRAW)
		"scarf_1", "scarf_2", "scarf_3":
			_knitting(nodRoot, {"scarf_1": 3, "scarf_2": 7, "scarf_3": 16}[strThing])
		"scarf_family":
			for fltX: float in [-0.6, 0.0, 0.6]:
				_cylinder(nodRoot, "Round", 0.19, 0.21, 0.13, Vector3(fltX, 1.27, 0), COL_PURPLE)
				_cylinder(nodRoot, "Stripe", 0.205, 0.21, 0.04, Vector3(fltX, 1.26, 0), COL_STRAW)
			for fltX: float in [-0.3, 0.3]:
				_box(nodRoot, "Between", Vector3(0.36, 0.13, 0.05), Vector3(fltX, 1.22, -0.12), COL_PURPLE)
			for fltX: float in [-0.68, 0.68]:
				_box(nodRoot, "End", Vector3(0.14, 0.55, 0.05), Vector3(fltX, 0.98, -0.27), COL_PURPLE)
				_box(nodRoot, "Stripe", Vector3(0.145, 0.08, 0.055), Vector3(fltX, 0.8, -0.27), COL_STRAW)
		"snowman_1", "snowman_2", "snowman_3", "snowman_4", "snowman_done", "snowman_puddle":
			_snowman(nodRoot, ["snowman_1", "snowman_2", "snowman_3", "snowman_4", "snowman_done", "snowman_puddle"].find(strThing))
		"sock":
			_box(nodRoot, "Leg", Vector3(0.09, 0.16, 0.06), Vector3(0, 0.18, 0), Color(0.5, 0.71, 0.86))
			_box(nodRoot, "Foot", Vector3(0.16, 0.08, 0.06), Vector3(0.035, 0.08, 0), Color(0.5, 0.71, 0.86))
			_box(nodRoot, "Cuff", Vector3(0.1, 0.04, 0.07), Vector3(0, 0.27, 0), COL_WHITE)
		"tea_for_two":
			_box(nodRoot, "Tray", Vector3(0.44, 0.03, 0.26), Vector3(0, 0.04, 0), COL_WOOD)
			for fltX: float in [-0.11, 0.11]:
				_cylinder(nodRoot, "Mug", 0.055, 0.045, 0.12, Vector3(fltX, 0.115, 0), COL_WHITE)
				_cylinder(nodRoot, "Tea", 0.046, 0.046, 0.005, Vector3(fltX, 0.177, 0), COL_WOOD)
		"telescope":
			for intI: int in 3:
				var vc3Foot := Vector3(0.3, 0, 0).rotated(Vector3.UP, TAU * float(intI) / 3.0 + 0.5)
				_line(nodRoot, "Leg", Vector3(0, 1.02, 0), vc3Foot, 0.025, COL_WOOD)
			_line(nodRoot, "Tube", Vector3(0, 0.96, 0.3), Vector3(0, 1.5, -0.5), 0.08, COL_GOLD)
			_line(nodRoot, "Front", Vector3(0, 1.43, -0.4), Vector3(0, 1.54, -0.56), 0.105, COL_BLACK)
		"tub_soil", "tub_sprout":
			_cylinder(nodRoot, "Tub", 0.36, 0.28, 0.4, Vector3(0, 0.2, 0), COL_WOOD)
			_cylinder(nodRoot, "Hoop", 0.355, 0.34, 0.05, Vector3(0, 0.3, 0), COL_BLACK)
			_cylinder(nodRoot, "Soil", 0.33, 0.33, 0.02, Vector3(0, 0.405, 0), Color(0.22, 0.14, 0.09))
			if strThing == "tub_sprout":
				for intI: int in 5:
					var vc3At := Vector3(0.18 if intI > 0 else 0.0, 0.41, 0).rotated(Vector3.UP, TAU * float(intI) / 4.0)
					_line(nodRoot, "Stem", vc3At, vc3At + Vector3(0, 0.16, 0), 0.012, COL_GREEN)
					for fltSide: float in [-1.0, 1.0]:
						var nodLeaf := _box(nodRoot, "Leaf", Vector3(0.11, 0.015, 0.05), vc3At + Vector3(0.05 * fltSide, 0.18, 0), Color(0.5, 0.75, 0.3))
						nodLeaf.rotation.z = 0.5 * fltSide
		"umbrella":
			_line(nodRoot, "Stick", Vector3(0.22, 0.85, -0.3), Vector3(0.22, 2.0, -0.3), 0.015, COL_WOOD)
			for intI: int in 4:
				_cylinder(nodRoot, "Canopy", 0.62 - 0.17 * float(intI + 1), 0.62 - 0.17 * float(intI), 0.075, Vector3(0.22, 1.86 + 0.06 * float(intI), -0.3), COL_BLUE if intI % 2 == 0 else COL_WHITE) \
					.scale = Vector3(1.1, 1, 1.1)
		"violin":
			for arrPart: Array in [[0.1, -0.1], [0.08, 0.06]]:
				var nodPart := _cylinder(nodRoot, "Violin", arrPart[0], arrPart[0], 0.05, Vector3(arrPart[1] - 0.02, 0.4, 0.02), Color(0.62, 0.27, 0.1))
				nodPart.rotation.x = 0.5
			_line(nodRoot, "Neck", Vector3(0.05, 0.4, 0.0), Vector3(0.32, 0.42, 0.0), 0.018, COL_BLACK)
			_line(nodRoot, "Bow", Vector3(-0.1, 0.24, -0.14), Vector3(0.12, 0.62, -0.02), 0.01, COL_STRAW)
		"violin_case":
			_box(nodRoot, "Case", Vector3(0.62, 0.22, 0.14), Vector3(0, 0.11, 0), Color(0.3, 0.16, 0.12))
			for fltX: float in [-0.2, 0.2]:
				_box(nodRoot, "Clasp", Vector3(0.05, 0.05, 0.15), Vector3(fltX, 0.2, 0), COL_GOLD)
			_box(nodRoot, "Grip", Vector3(0.14, 0.03, 0.04), Vector3(0, 0.245, 0), COL_BLACK)
		"watering_can":
			_cylinder(nodRoot, "Can", 0.11, 0.12, 0.22, Vector3(0, 0.11, 0), Color(0.55, 0.68, 0.72))
			_line(nodRoot, "Spout", Vector3(0, 0.08, -0.1), Vector3(0, 0.24, -0.32), 0.02, Color(0.55, 0.68, 0.72))
			_line(nodRoot, "Handle", Vector3(0, 0.26, -0.08), Vector3(0, 0.26, 0.12), 0.015, COL_BLACK)


func _kite(nodRoot: Node3D, vc3At: Vector3, fltSize: float) -> void:
	var nodKite := _box(nodRoot, "Kite", Vector3(0.42, 0.42, 0.015) * fltSize, vc3At, COL_BLUE)
	nodKite.rotation.z = PI * 0.25
	for fltTurn: float in [0.0, PI * 0.5]:
		var nodSpar := _box(nodRoot, "Spar", Vector3(0.59 * fltSize, 0.02, 0.025), vc3At, COL_WHITE)
		nodSpar.rotation.z = fltTurn
	for intI: int in 3:
		_box(nodRoot, "Tail", Vector3(0.12, 0.05, 0.02), vc3At + Vector3(0.05 * float(intI % 2 * 2 - 1), -0.36 - 0.1 * float(intI), 0) * fltSize, Color(0.95, 0.6, 0.15))


func _pole(nodRoot: Node3D, fltLong: float) -> void:
	_cylinder(nodRoot, "Pole", 0.02, 0.02, fltLong, Vector3(0, fltLong * 0.5 - 0.6 + (0.2 if fltLong > 1.8 else 0.1), 0), COL_WOOD)


func _basket(nodRoot: Node3D) -> void:
	_cylinder(nodRoot, "Basket", 0.24, 0.18, 0.2, Vector3(0, 0.08, 0), Color(0.62, 0.42, 0.2))
	_cylinder(nodRoot, "Rim", 0.25, 0.25, 0.03, Vector3(0, 0.185, 0), Color(0.45, 0.28, 0.12))


func _cap(nodRoot: Node3D, vc3At: Vector3) -> void:
	_cylinder(nodRoot, "Cap", 0.21, 0.185, 0.12, vc3At, Color(0.16, 0.2, 0.34))
	_cylinder(nodRoot, "Band", 0.19, 0.19, 0.045, vc3At + Vector3(0, -0.05, 0), COL_GOLD)
	_box(nodRoot, "Peak", Vector3(0.26, 0.025, 0.13), vc3At + Vector3(0, -0.06, -0.21), COL_BLACK)


func _leaves(nodRoot: Node3D, intMany: int, fltWide: float) -> void:
	var rngLeaf := RandomNumberGenerator.new()
	rngLeaf.seed = 4
	var nodHeap := _sphere(nodRoot, "Heap", fltWide * 0.92, Vector3.ZERO, Color(0.6, 0.33, 0.1))
	nodHeap.scale.y = 0.5
	for intI: int in intMany:
		var vc3Way := Vector3(rngLeaf.randf_range(-1, 1), rngLeaf.randf_range(0.05, 1), rngLeaf.randf_range(-1, 1)).normalized() * fltWide * 0.96
		var nodLeaf := _box(nodRoot, "Leaf", Vector3(0.13, 0.012, 0.09), Vector3(vc3Way.x, vc3Way.y * 0.5, vc3Way.z), [COL_LEAF, Color(0.93, 0.72, 0.2), Color(0.5, 0.24, 0.1)][intI % 3])
		nodLeaf.rotation = Vector3(rngLeaf.randf_range(-0.6, 0.6), rngLeaf.randf() * TAU, rngLeaf.randf_range(-0.6, 0.6))


## On two needles, hanging down and then lying on the ground in front.
func _knitting(nodRoot: Node3D, intLong: int) -> void:
	for fltSide: float in [-1.0, 1.0]:
		_line(nodRoot, "Needle", Vector3(-0.16 * fltSide, 0.3, -0.02), Vector3(0.17 * fltSide, 0.42, -0.04), 0.012, COL_WOOD)
	for intI: int in intLong:
		var colRow := COL_PURPLE if intI % 3 != 2 else COL_STRAW
		var fltDown := 0.28 - 0.12 * float(intI)
		if fltDown > -0.7:
			_box(nodRoot, "Row", Vector3(0.2, 0.12, 0.035), Vector3(0, fltDown, -0.04), colRow)
		else:
			_box(nodRoot, "Row", Vector3(0.2, 0.035, 0.12), Vector3(0, -0.72, -0.04 - 0.12 * float(intI - 8)), colRow)


func _snowman(nodRoot: Node3D, intStage: int) -> void:
	var bolPuddle := intStage == 5
	if bolPuddle:
		_cylinder(nodRoot, "Puddle", 0.48, 0.5, 0.012, Vector3(0, 0.006, 0), Color(0.5, 0.68, 0.82))
		_cylinder(nodRoot, "Puddle", 0.28, 0.3, 0.012, Vector3(0.36, 0.005, 0.16), Color(0.5, 0.68, 0.82))
		var nodNose := _cylinder(nodRoot, "Carrot", 0.04, 0.0, 0.22, Vector3(-0.25, 0.05, -0.2), Color(0.95, 0.52, 0.12))
		nodNose.rotation.z = PI * 0.5
	else:
		_sphere(nodRoot, "Ball", 0.42 if intStage > 0 else 0.3, Vector3(0, 0.36 if intStage > 0 else 0.26, 0), COL_SNOW)
	if intStage in [1, 2, 3, 4]:
		_sphere(nodRoot, "Ball", 0.31, Vector3(0, 0.93, 0), COL_SNOW)
	if intStage in [2, 3, 4]:
		_sphere(nodRoot, "Ball", 0.21, Vector3(0, 1.36, 0), COL_SNOW)
		var nodNose := _cylinder(nodRoot, "Carrot", 0.0, 0.04, 0.22, Vector3(0, 1.36, -0.29), Color(0.95, 0.52, 0.12))
		nodNose.rotation.x = -PI * 0.5
		for fltX: float in [-0.08, 0.08]:
			_sphere(nodRoot, "Eye", 0.028, Vector3(fltX, 1.43, -0.185), COL_BLACK)
		for fltY: float in [0.82, 0.96, 1.08]:
			_sphere(nodRoot, "Button", 0.03, Vector3(0, fltY, -0.3), COL_BLACK)
	if intStage >= 3:
		var fltHat := 0.03 if bolPuddle else 1.54
		_cylinder(nodRoot, "Brim", 0.24, 0.24, 0.03, Vector3(0, fltHat, 0), COL_BLACK)
		_cylinder(nodRoot, "Hat", 0.15, 0.15, 0.24, Vector3(0, fltHat + 0.12, 0), COL_BLACK)
		_cylinder(nodRoot, "Band", 0.155, 0.155, 0.05, Vector3(0, fltHat + 0.045, 0), COL_RED)
	if intStage == 4:
		_cylinder(nodRoot, "Scarf", 0.21, 0.24, 0.1, Vector3(0, 1.17, 0), COL_BLUE)
		_box(nodRoot, "Scarf end", Vector3(0.11, 0.38, 0.05), Vector3(0.12, 0.98, -0.3), COL_BLUE)


# ---------------------------------------------------------------- helpers

## A round stick from one point to another.
func _line(nodRoot: Node3D, strName: String, vc3A: Vector3, vc3B: Vector3, fltRadius: float, colAlbedo: Color) -> void:
	var nodStick := _cylinder(nodRoot, strName, fltRadius, fltRadius, vc3A.distance_to(vc3B), vc3A.lerp(vc3B, 0.5), colAlbedo)
	nodStick.basis = Basis(Quaternion(Vector3.UP, (vc3B - vc3A).normalized()))


func _glow(colGlow: Color) -> StandardMaterial3D:
	var matGlow := StandardMaterial3D.new()
	matGlow.albedo_color = colGlow
	matGlow.emission_enabled = true
	matGlow.emission = colGlow
	matGlow.emission_energy_multiplier = 1.8
	return matGlow
