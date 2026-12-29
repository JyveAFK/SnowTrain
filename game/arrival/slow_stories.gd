class_name SlowStories
extends RefCounted
## The slow stories: fifteen more for the Regulars, told over many stops, a small step at a time. Each chapter is
## only data: who stands where and what they do, one thing after another, which StoryPlayer acts out. No words, and
## never two bubbles at the same moment.
##
## A chapter (besides what Regulars reads: "season", "time", "soon", "later", "needs", "seats"):
## - "cast": {"a": [who, along, out, looks at, options]}. who: one of DIC_PEOPLE (here or in Regulars), "someone" or
##   "child" (anybody). Places are metres from the middle of the scene: along the platform (it's sometimes mirrored)
##   and away from the train. looks at: a key of the cast, "left", "right" or "track". options: "train" (still
##   aboard, for "alight"), "sit" (on the bench), "slow";
## - "at": "bench" puts the middle on one of the platform's benches;
## - "props": {"key": [ModelOverride id, along, out, radius people keep from it (0: they can walk into it), turn in degrees]};
## - "beats": what happens, in order: ["a", "say", ...]. An Array of beats happens at the same time;
## - "winter", "spring", "summer", "autumn": beats that come first in that season (a blanket, an umbrella);
## - "stowaway": the puppy is in the engine's cab from the chapter before until this one (StowawayTail).
##
## The beats ("a" does it):
## - "say", icon, move, seconds: a bubble, a picture of game/arrival/icons/, filmed close;
## - "act", move, seconds: one of PersonMoves; "pose", move: the same from now on ("" to stop); "hug", "b";
## - "go" / "run", along, out: walks there; "to", "b": goes and stands before b; "look", "b" (or along, out);
## - "hold", id, size; "push", id (in front, on the ground); "wear", id, extra height; "drop" (it's gone);
##   "give", "b" (what it holds);
## - "alight": out of the train; "alight", "engine": out of the engine's cab; "board": gets on;
## - "puff", "leaves" or "snow": a cloud of it; "film": the camera goes there; "leave": into the station house;
## - "", "prop", key, id, along, out, radius, turn: puts something there, or something else in its place;
##   "", "gone", key; "", "roll", key, along, out, seconds; "", "wait", seconds; "", "star" (a shooting star).
##
## To add a story: its people in DIC_PEOPLE and in tools/build_stories.gd (or your own models), and its chapters
## in DIC_STORIES. tools/regulars_check.gd plays it: -- --story=NAME.
##
## Drop it in: nothing to add. Only tables.

const DIC_PEOPLE: Dictionary = {
	"hazel": {"name": "Hazel", "model": "people/hazel", "size": 1.65},
	"rowan": {"name": "Rowan", "model": "people/rowan", "size": 1.8},
	"jasper": {"name": "Jasper", "model": "people/jasper", "size": 1.2},
	"pickle": {"name": "Pickle", "model": "people/pickle", "size": 0.5},
	"wilf": {"name": "Wilf", "model": "people/wilf", "size": 1.1},
	"grimble": {"name": "Mr Grimble", "model": "people/grimble", "size": 1.85},
	"dot": {"name": "Dot", "model": "people/dot", "size": 1.05},
	"viola": {"name": "Viola", "model": "people/viola", "size": 1.7},
	"albert": {"name": "Albert", "model": "people/albert", "size": 1.7},
	"stanley": {"name": "Stanley", "model": "people/stanley", "size": 1.65},
	"nell": {"name": "Nell", "model": "people/nell", "size": 1.65},
	"tom": {"name": "Tom", "model": "people/tom", "size": 1.8},
	"ivy": {"name": "Grandma Ivy", "model": "people/ivy", "size": 1.55},
	"bea": {"name": "Bea", "model": "people/bea", "size": 0.8},
	"alfie": {"name": "Alfie", "model": "people/alfie", "size": 1.6},
	"briggs": {"name": "Old Mr Briggs", "model": "people/briggs", "size": 1.75},
	"fern": {"name": "Fern", "model": "people/fern", "size": 1.65},
	"robin": {"name": "Robin", "model": "people/robin", "size": 1.15},
	"twig": {"name": "Mr Twig", "model": "people/twig", "size": 1.8},
	"purl": {"name": "Granny Purl", "model": "people/purl", "size": 1.55},
	"bettina": {"name": "Bettina", "model": "people/bettina", "size": 1.65},
	"morris": {"name": "Morris", "model": "people/morris", "size": 1.8},
	"wick": {"name": "Mr Wick", "model": "people/wick", "size": 1.85},
	"pip": {"name": "Pip", "model": "people/pip", "size": 1.05},
	"stella": {"name": "Stella", "model": "people/stella", "size": 1.7},
}

const WINTER := Seasons.Season.WINTER
const SPRING := Seasons.Season.SPRING
const SUMMER := Seasons.Season.SUMMER
const AUTUMN := Seasons.Season.AUTUMN

const DIC_STORIES: Dictionary = {
	# Two people who are always waiting on platforms, and nearly meet.
	"romance": {
		"after": {"scene": "out together", "cast": {"a": ["hazel", -0.33, 0.0, "b"], "b": ["rowan", 0.33, 0.0, "a"]},
			"spring": [["b", "wear", "story/umbrella", 0.6]],
			"beats": [[["a", "pose", "hold_hands"], ["b", "pose", "hold_hands"]], ["", "wait", 1.0], ["b", "say", "heart", "hold_hands"]]},
		"chapters": [
			{"scene": "strangers", "cast": {"a": ["hazel", -5.0, 0.0, "track"], "b": ["rowan", 5.0, 0.2, "track"]},
				"beats": [["a", "film"], ["", "wait", 3.0], ["b", "film"], ["b", "look", 9.0, -1.0], ["", "wait", 3.0]]},
			{"scene": "a little closer", "cast": {"a": ["hazel", -3.2, 0.0, "track"], "b": ["rowan", 3.2, 0.2, "track"]},
				"beats": [["a", "film"], ["", "wait", 2.0], ["b", "say", "train"], ["", "wait", 1.0]]},
			{"scene": "someone over there", "cast": {"a": ["hazel", -2.2, 0.0, "track"], "b": ["rowan", 2.2, 0.0, "track"]},
				"beats": [["", "wait", 1.0], ["a", "look", "b"], ["a", "say", "exclaim", "idle"], ["a", "look", -2.2, -4.0], ["", "wait", 1.0]]},
			{"scene": "noticed", "cast": {"a": ["hazel", -1.7, 0.0, "track"], "b": ["rowan", 1.7, 0.0, "track"]},
				"beats": [["a", "look", "b"], ["a", "say", "exclaim", "idle"], ["b", "look", "a"], ["a", "look", -1.7, -4.0], ["b", "say", "question", "idle"]]},
			{"scene": "a shy wave", "cast": {"a": ["hazel", -1.4, 0.0, "track"], "b": ["rowan", 1.4, 0.0, "track"]},
				"beats": [["a", "look", "b"], ["a", "act", "wave", 1.8], ["a", "look", -1.4, -4.0], ["", "wait", 0.6], ["b", "look", "a"], ["b", "act", "wave", 2.0], ["b", "say", "dots", "sad"]]},
			{"scene": "lovely weather", "cast": {"a": ["hazel", -1.6, 0.0, "b"], "b": ["rowan", 0.4, 0.0, "a"]},
				"spring": [["b", "wear", "story/umbrella", 0.6]],
				"beats": [["a", "go", -0.5, 0.0], ["a", "look", "b"], ["b", "act", "talk", 2.0], ["a", "say", "sun"], ["b", "act", "talk", 1.6]]},
			{"scene": "tea for two", "cast": {"a": ["hazel", 0.5, 0.0, "b"], "b": ["rowan", -3.0, 0.0, "a"]},
				"beats": [["b", "hold", "story/tea_for_two", 1.0], ["b", "to", "a"], ["b", "say", "cup", "carry"], ["b", "give", "a"], ["b", "act", "cheer", 1.2]]},
			{"scene": "a bench for two", "at": "bench", "cast": {"a": ["hazel", -0.36, 0.0, "track", ["sit"]], "b": ["rowan", 0.36, 0.0, "track", ["sit"]]},
				"beats": [["a", "film"], ["", "wait", 2.5], ["a", "say", "small_heart", "sit"], ["", "wait", 1.0]]},
			{"scene": "holding hands", "cast": {"a": ["hazel", -1.6, 0.0, "b"], "b": ["rowan", 1.6, 0.0, "a"]},
				"spring": [["b", "wear", "story/umbrella", 0.6]],
				"beats": [["a", "film"], [["a", "go", -0.33, 0.0], ["b", "go", 0.33, 0.0]], [["a", "look", "b"], ["b", "look", "a"]], [["a", "pose", "hold_hands"], ["b", "pose", "hold_hands"]],
					["", "wait", 1.0], ["a", "say", "heart", "hold_hands"], ["b", "say", "heart", "hold_hands"]]},
			{"scene": "away together", "seats": true, "cast": {"a": ["hazel", -0.33, 0.0, "b"], "b": ["rowan", 0.33, 0.0, "a"]},
				"beats": [[["a", "pose", "hold_hands"], ["b", "pose", "hold_hands"]], ["a", "say", "hearts", "hold_hands"], ["b", "say", "hearts", "hold_hands"],
					[["a", "pose", ""], ["b", "pose", ""]], [["a", "board"], ["b", "board"]]]},
		]},
	# A stray, a boy, and in the end four friends.
	"puppy": {
		"after": {"scene": "four friends", "cast": {"a": ["jasper", -0.4, 0.2, "b"], "b": ["poppy", 0.4, 0.2, "a"], "p": ["pickle", -1.6, -0.2, "q"], "q": ["biscuit", 1.6, -0.2, "p"]},
			"beats": [["a", "film"], [["p", "run", 0.4, -0.75], ["q", "run", 1.3, -0.6]], [["p", "act", "cheer", 1.4], ["q", "act", "cheer", 1.4]], ["a", "say", "ball", "cheer"], [["p", "run", -1.6, -0.4], ["q", "run", -0.7, -0.75]], ["p", "act", "cheer", 1.4]]},
		"chapters": [
			{"scene": "a stray", "cast": {"a": ["jasper", -1.6, 0.0, "right"], "p": ["pickle", 1.6, 0.0, "track"]},
				"beats": [["p", "pose", "sad"], ["", "wait", 1.0], ["a", "look", "p"], ["a", "say", "exclaim", "idle"], ["a", "go", -0.4, 0.0], ["p", "pose", ""], ["p", "run", 4.6, 0.0], ["p", "look", "a"]]},
			{"scene": "the puppy boards", "cast": {"a": ["jasper", -3.0, 0.2, "p"], "p": ["pickle", 0.0, 0.0, "track"]},
				"beats": [["p", "film"], ["p", "board"], ["a", "go", -1.4, 0.0], ["a", "say", "question", "idle"]]},
			{"scene": "the puppy gets off", "soon": true, "cast": {"p": ["pickle", 0.0, 0.0, "track", ["train"]], "c": ["someone", 1.9, 0.2, "left"]},
				"beats": [["p", "alight"], ["p", "go", 0.4, 0.0], ["p", "look", -3.0, 0.0], ["p", "say", "exclaim", "cheer"], ["c", "act", "wave", 1.4]]},
			{"scene": "half a sandwich", "cast": {"a": ["jasper", -1.5, 0.0, "p"], "p": ["pickle", 3.2, 0.0, "a"]},
				"beats": [["p", "pose", "sad"], ["a", "hold", "story/sandwich", 1.0], ["a", "say", "sandwich", "give"], ["p", "go", 1.6, 0.0], ["p", "look", "a"], ["", "wait", 1.5]]},
			{"scene": "a little nearer", "cast": {"a": ["jasper", -1.0, 0.0, "p"], "p": ["pickle", 2.0, 0.0, "a"]},
				"beats": [["p", "film"], ["a", "hold", "story/sandwich", 1.0], ["a", "act", "give", 1.0], ["p", "to", "a"], ["a", "drop"], ["p", "say", "heart", "cheer"]]},
			{"scene": "follow my leader", "cast": {"a": ["jasper", -2.4, 0.0, "right"], "p": ["pickle", -3.3, 0.0, "a"]},
				"beats": [["a", "film"], [["a", "go", 2.4, 0.0], ["p", "go", 1.5, 0.0]], ["a", "look", "p"], ["p", "act", "cheer", 1.0], ["a", "say", "heart", "cheer"]]},
			{"scene": "another dog", "needs": "dog", "cast": {"a": ["jasper", -3.0, 0.1, "b"], "p": ["pickle", -2.3, 0.0, "q"], "b": ["poppy", 3.0, 0.1, "a"], "q": ["biscuit", 2.3, 0.0, "p"]},
				"beats": [["p", "say", "question", "sad"], ["p", "go", -3.6, 0.2], ["p", "look", "q"], ["q", "film"], ["", "wait", 1.5]]},
			{"scene": "nose to nose", "needs": "dog", "cast": {"a": ["jasper", -2.2, 0.1, "b"], "p": ["pickle", -1.5, 0.0, "q"], "b": ["poppy", 2.2, 0.1, "a"], "q": ["biscuit", 1.5, 0.0, "p"]},
				"beats": [["p", "film"], ["q", "go", 0.7, 0.0], ["p", "go", -0.2, 0.0], ["", "wait", 0.8], ["q", "say", "exclaim", "cheer"], ["p", "act", "cheer", 1.2]]},
			{"scene": "playing together", "needs": "dog", "cast": {"a": ["jasper", -2.4, 0.3, "b"], "p": ["pickle", -1.3, -0.3, "q"], "b": ["poppy", 2.4, 0.3, "a"], "q": ["biscuit", 1.3, -0.3, "p"]},
				"beats": [["p", "film"], [["p", "run", 1.2, 0.3], ["q", "run", -0.6, -0.4]], [["p", "run", -1.0, 0.3], ["q", "run", 1.0, -0.4]], ["p", "act", "cheer", 1.2], ["q", "say", "heart", "cheer"], ["a", "act", "wave", 1.4], ["b", "act", "wave", 1.4]]},
			{"scene": "where is he?", "cast": {"a": ["jasper", 0.0, 0.0, "track"]},
				"beats": [["a", "film"], ["a", "look", -5.0, 0.0], ["", "wait", 1.4], ["a", "look", 5.0, 0.0], ["", "wait", 1.4], ["a", "go", 1.6, 0.0], ["a", "say", "question", "idle"]]},
			{"scene": "missing him", "stowaway": true, "cast": {"a": ["jasper", 0.0, 0.0, "track"]},
				"beats": [["a", "pose", "sad"], ["a", "say", "cloud", "sad"], ["", "tail"]]},
			{"scene": "a kind friend", "stowaway": true, "cast": {"a": ["jasper", 0.0, 0.0, "track"], "b": ["poppy", 3.0, 0.0, "a"]},
				"beats": [["a", "pose", "sad"], ["b", "to", "a"], ["a", "look", "b"], ["b", "say", "paw"], ["b", "hug", "a"], ["", "tail"]]},
			{"scene": "out of the engine", "stowaway": true, "cast": {"a": ["jasper", 0.0, 0.0, "track"], "p": ["pickle", 0.0, 0.0, "track", ["train"]]},
				"beats": [["a", "pose", "sad"], ["a", "film"], ["", "wait", 1.5], ["p", "alight", "engine"], ["a", "pose", ""], ["a", "look", "p"], ["a", "say", "exclaim", "cheer", 1.6], ["p", "run", 1.4, 0.0], ["p", "to", "a"], ["p", "act", "cheer", 1.2], ["a", "say", "hearts", "hug"]]},
			{"scene": "everyone meets", "needs": "dog", "cast": {"a": ["jasper", -1.6, 0.2, "b"], "p": ["pickle", -1.0, -0.4, "q"], "b": ["poppy", 2.4, 0.2, "a"], "q": ["biscuit", 1.8, -0.4, "p"]},
				"beats": [["p", "film"], [["q", "run", -0.2, -0.4], ["b", "run", -0.7, 0.2]], ["p", "act", "cheer", 1.4], ["b", "say", "star", "cheer"]]},
			{"scene": "halves", "at": "bench", "cast": {"a": ["jasper", -0.34, 0.0, "track", ["sit"]], "b": ["poppy", 0.34, 0.0, "track", ["sit"]], "p": ["pickle", -0.5, -1.1, "a"], "q": ["biscuit", 0.6, -1.1, "b"]},
				"beats": [["a", "film"], ["a", "hold", "story/sandwich", 1.0], ["", "wait", 1.0], ["a", "say", "sandwich", "sit"], [["p", "act", "cheer", 1.4], ["q", "act", "cheer", 1.4]]]},
			{"scene": "best friends", "later": 4, "cast": {"a": ["jasper", -0.33, 0.1, "b"], "b": ["poppy", 0.33, 0.1, "a"], "p": ["pickle", -1.3, -0.2, "a"], "q": ["biscuit", 1.3, -0.2, "b"]},
				"beats": [["a", "film"], ["b", "act", "shake_hands", 1.2], ["a", "say", "handshake", "shake_hands"], [["p", "act", "cheer", 1.2], ["q", "act", "cheer", 1.2]]]},
			{"scene": "hand in hand", "later": 12, "cast": {"a": ["jasper", -1.4, 0.1, "b"], "b": ["poppy", 1.4, 0.1, "a"], "p": ["pickle", -2.2, -0.2, "a"], "q": ["biscuit", 2.2, -0.2, "b"]},
				"beats": [["a", "film"], [["a", "go", -0.33, 0.1], ["b", "go", 0.33, 0.1]], [["a", "look", "b"], ["b", "look", "a"]], [["a", "pose", "hold_hands"], ["b", "pose", "hold_hands"]], ["", "wait", 1.0], ["b", "say", "heart", "hold_hands"], [["p", "act", "cheer", 1.4], ["q", "act", "cheer", 1.4]]]},
		]},
	# He scowls at everyone. She waves anyway.
	"commuter": {
		"after": {"scene": "good morning", "cast": {"a": ["grimble", -0.9, 0.0, "b"], "b": ["dot", 0.9, 0.0, "a"]},
			"beats": [["a", "film"], [["a", "act", "wave", 1.8], ["b", "act", "wave", 1.8]], ["a", "say", "sun", "wave"]]},
		"chapters": [
			{"scene": "a scowl", "cast": {"a": ["grimble", -0.9, 0.0, "track"], "b": ["dot", 1.1, 0.0, "a"]},
				"beats": [["b", "film"], ["b", "act", "wave", 2.0], ["a", "look", "b"], ["a", "say", "storm_cloud", "idle"], ["a", "look", -0.9, -4.0]]},
			{"scene": "he looks away", "cast": {"a": ["grimble", -0.9, 0.0, "b"], "b": ["dot", 1.1, 0.0, "a"]},
				"beats": [["b", "film"], ["b", "act", "wave", 2.0], ["a", "look", -5.0, 0.5], ["a", "say", "dots", "idle"]]},
			{"scene": "a nod", "cast": {"a": ["grimble", -0.9, 0.0, "track"], "b": ["dot", 1.1, 0.0, "a"]},
				"beats": [["b", "film"], ["b", "act", "wave", 2.0], ["a", "look", "b"], ["a", "act", "sad", 0.7], ["a", "say", "small_sun", "idle"]]},
			{"scene": "a tiny wave", "cast": {"a": ["grimble", -0.9, 0.0, "track"], "b": ["dot", 1.1, 0.0, "a"]},
				"beats": [["b", "film"], ["b", "act", "wave", 2.0], ["a", "look", "b"], ["a", "act", "wave", 0.9], ["b", "say", "star", "cheer"]]},
			{"scene": "nobody waves", "later": 3, "cast": {"a": ["grimble", 0.0, 0.0, "track"]},
				"beats": [["a", "film"], ["a", "look", 5.0, 0.0], ["", "wait", 1.4], ["a", "look", -5.0, 0.0], ["", "wait", 1.4], ["a", "say", "question", "sad"]]},
			{"scene": "there she is", "cast": {"a": ["grimble", -0.9, 0.0, "track"], "b": ["dot", 4.6, 0.0, "a"]},
				"beats": [["a", "pose", "sad"], ["a", "film"], ["", "wait", 1.0], ["b", "run", 0.6, 0.0], ["a", "pose", ""], ["a", "look", "b"], ["a", "act", "wave", 1.6], ["a", "say", "sun", "cheer"]]},
		]},
	# A violin case that stays shut, at first.
	"musician": {
		"after": {"scene": "another tune", "cast": {"a": ["viola", 0.0, 0.3, "track"], "b": ["someone", -1.5, -0.2, "a"], "c": ["child", 1.5, -0.2, "a"]},
			"beats": [["a", "hold", "story/violin", 1.0], ["a", "pose", "play"], [["b", "pose", "dance"], ["c", "pose", "dance"]], ["a", "say", "notes", "play"], ["", "wait", 2.0]]},
		"chapters": [
			{"scene": "the closed case", "cast": {"a": ["viola", 0.0, 0.0, "track"], "b": ["someone", 2.2, 0.0, "a"]},
				"beats": [["a", "hold", "story/violin_case", 1.0], ["a", "film"], ["b", "act", "wave", 1.5], ["a", "look", "b"], ["a", "say", "sweat", "carry"]]},
			{"scene": "one wrong note", "cast": {"a": ["viola", 0.0, 0.0, "track"]}, "props": {"case": ["story/violin_case", 0.9, 0.2, 0.25]},
				"beats": [["a", "hold", "story/violin", 1.0], ["a", "film"], ["", "wait", 1.0], ["a", "say", "wobbly_note", "play", 1.8], ["a", "act", "sad", 2.0]]},
			{"scene": "a tune for nobody", "cast": {"a": ["viola", 0.0, 0.0, "track"]}, "props": {"case": ["story/violin_case", 0.9, 0.2, 0.25]},
				"beats": [["a", "hold", "story/violin", 1.0], ["a", "act", "play", 2.0], ["a", "say", "note", "play", 3.0], ["a", "look", 3.0, 0.0], ["", "wait", 1.0]]},
			{"scene": "a listener", "cast": {"a": ["viola", 0.0, 0.0, "track"], "b": ["someone", 3.4, 0.0, "a"]}, "props": {"case": ["story/violin_case", -0.9, 0.2, 0.25]},
				"beats": [["a", "hold", "story/violin", 1.0], ["a", "pose", "play"], ["a", "film"], ["b", "go", 1.4, 0.0], ["b", "look", "a"], ["", "wait", 1.5], ["b", "say", "clap", "cheer"]]},
			{"scene": "everybody dances", "cast": {"a": ["viola", 0.0, 0.3, "track"], "b": ["someone", -1.4, -0.3, "a"], "c": ["someone", 1.4, -0.3, "a"], "d": ["child", -2.6, 0.2, "a"], "e": ["someone", 2.6, 0.2, "a"]},
				"beats": [["a", "hold", "story/violin", 1.0], ["a", "pose", "play"], ["a", "film"], ["", "wait", 1.5], ["b", "pose", "dance"], ["", "wait", 0.8], [["c", "pose", "dance"], ["d", "pose", "dance"]], ["", "wait", 0.8], ["e", "pose", "dance"], ["a", "say", "notes", "play", 3.0], ["", "wait", 1.5]]},
		]},
	# One move each time you call.
	"chess": {
		"after": {"scene": "another game", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
			"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
			"beats": [["a", "film"], ["a", "act", "give", 1.0], ["b", "say", "chess"], ["b", "act", "give", 1.0]]},
		"chapters": [
			{"scene": "the first move", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["a", "film"], ["", "wait", 1.0], ["a", "act", "give", 1.0], ["a", "say", "chess"]]},
			{"scene": "a hard one", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["b", "film"], ["b", "act", "sad", 2.0], ["b", "say", "question", "talk"]]},
			{"scene": "still thinking", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["b", "pose", "sad"], ["b", "film"], ["a", "look", -4.0, 0.0], ["", "wait", 1.5], ["b", "say", "dots", "sad"], ["a", "look", "b"]]},
			{"scene": "an idea", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["b", "act", "sad", 1.6], ["b", "say", "bulb", "cheer"], ["b", "act", "give", 1.0]]},
			{"scene": "checkmate", "cast": {"a": ["albert", -0.8, 0.0, "b"], "b": ["stanley", 0.8, 0.0, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.0, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["b", "film"], ["b", "act", "give", 1.0], ["", "wait", 0.6], ["a", "say", "exclaim", "idle"], ["b", "act", "cheer", 1.6]]},
			{"scene": "well played", "cast": {"a": ["albert", -0.8, -0.1, "b"], "b": ["stanley", 0.8, -0.1, "a"]}, "props": {"table": ["story/chess_table", 0.0, 0.5, 0.3]},
				"winter": [["a", "wear", "story/blanket"], ["b", "wear", "story/blanket"]],
				"beats": [["a", "film"], [["a", "go", -0.34, -0.3], ["b", "go", 0.34, -0.3]], [["a", "look", "b"], ["b", "look", "a"]], ["b", "act", "shake_hands", 0.8], [["a", "say", "handshake", "shake_hands"], ["b", "act", "shake_hands", 2.4]],
					[["a", "look", 0.0, 0.5], ["b", "look", 0.0, 0.5]], ["a", "act", "give", 1.0]]},
		]},
	# A tiny sock, a pram, and somebody wobbling along to Grandma.
	"baby": {
		"after": {"scene": "the whole family", "cast": {"a": ["nell", -1.3, 0.2, "d"], "b": ["tom", 1.3, 0.2, "d"], "c": ["ivy", 0.0, 0.4, "d"], "d": ["bea", 0.0, -0.4, "c"]},
			"beats": [["d", "film"], ["d", "pose", "dance"], ["", "wait", 2.0], ["c", "say", "heart", "cheer"]]},
		"chapters": [
			{"scene": "a tiny sock", "cast": {"a": ["nell", -0.4, 0.0, "b"], "b": ["tom", 0.4, 0.0, "a"]},
				"beats": [["a", "hold", "story/sock", 1.0], ["a", "say", "sock", "carry"], ["b", "act", "cheer", 1.4]]},
			{"scene": "any day now", "later": 4, "cast": {"a": ["nell", -0.4, 0.0, "b"], "b": ["tom", 0.4, 0.0, "a"]},
				"beats": [["b", "say", "stork"], ["a", "hug", "b"]]},
			{"scene": "fast asleep", "later": 4, "cast": {"a": ["nell", 1.2, 0.3, "b"], "b": ["tom", -2.4, 0.0, "right"]},
				"beats": [["b", "push", "story/pram"], ["b", "film"], ["b", "go", -0.2, 0.0], ["b", "look", 3.0, 0.0], ["b", "say", "sleep", "carry"], ["a", "look", 0.5, 0.0], ["", "wait", 1.0]]},
			{"scene": "meeting Grandma", "cast": {"a": ["nell", -2.0, 0.5, "c"], "b": ["tom", -1.4, 0.0, "right"], "c": ["ivy", 2.6, 0.0, "b"]},
				"beats": [["b", "push", "story/pram"], ["b", "film"], ["c", "go", 0.7, 0.0], ["c", "look", "b"], ["c", "act", "sad", 1.4], ["c", "say", "heart", "cheer"]]},
			{"scene": "first steps", "later": 8, "cast": {"a": ["nell", -2.0, 0.1, "d"], "b": ["tom", -2.6, 0.5, "d"], "c": ["ivy", 1.6, 0.0, "d"], "d": ["bea", -1.3, 0.0, "c", ["slow"]]},
				"beats": [["d", "film"], ["c", "act", "wave", 1.4], ["d", "go", -0.4, 0.15], ["d", "act", "sad", 0.8], ["d", "go", 0.4, -0.1], ["d", "to", "c"], ["c", "hug", "d"], ["c", "say", "hearts", "cheer"]]},
		]},
	# Everything he carries ends up on the ground.
	"apprentice": {
		"after": {"scene": "the new porter", "cast": {"a": ["alfie", -2.2, 0.0, "right"], "b": ["briggs", 1.6, 0.4, "a"]},
			"beats": [["a", "wear", "story/porter_cap"], ["a", "push", "story/luggage_trolley"], ["a", "film"], ["a", "go", 0.2, -0.1], ["a", "look", "b"], ["b", "say", "thumbs_up", "wave"]]},
		"chapters": [
			{"scene": "oops", "cast": {"a": ["alfie", -2.2, 0.0, "right"], "b": ["briggs", 2.4, 0.3, "a"]},
				"beats": [["a", "hold", "station/parcel", 0.6], ["a", "film"], ["a", "go", 0.0, 0.0], ["a", "drop"], ["", "prop", "p", "station/parcel", 0.75, 0.0, 0.25, 30], ["a", "say", "exclaim", "idle"], ["b", "act", "sad", 1.2]]},
			{"scene": "too high", "cast": {"a": ["alfie", -2.2, 0.0, "right"], "b": ["briggs", 2.4, 0.3, "a"]},
				"beats": [["a", "hold", "station/parcel", 0.6], ["a", "hold", "station/parcel", 0.6], ["a", "hold", "station/parcel", 0.6], ["a", "film"], ["a", "go", -0.2, 0.0], ["a", "drop"],
					["", "prop", "p", "station/parcel", 0.6, 0.1, 0.25, 20], ["", "prop", "q", "station/parcel", 1.2, -0.3, 0.25, 70], ["", "prop", "r", "station/parcel", -0.2, -0.8, 0.25, 45], ["a", "say", "sweat", "sad"]]},
			{"scene": "the runaway trolley", "cast": {"a": ["alfie", -3.4, 0.0, "right"], "b": ["briggs", 3.6, 0.5, "a"]}, "props": {"trolley": ["story/luggage_trolley", -2.0, 0.0, 0.0, 90]},
				"beats": [["a", "film"], ["", "wait", 1.0], ["", "roll", "trolley", 2.2, 0.0, 3.0], ["a", "say", "exclaim", "cheer", 1.4], ["a", "run", 1.2, 0.0], ["b", "act", "sad", 1.4]]},
			{"scene": "a helping hand", "cast": {"a": ["alfie", -0.6, 0.0, "right"], "b": ["briggs", 2.6, 0.0, "a"]}, "props": {"trolley": ["story/luggage_trolley", 0.0, 0.7, 0.45, 90]},
				"beats": [["a", "hold", "station/parcel", 0.6], ["a", "pose", "sad"], ["b", "go", 0.6, -0.1], ["b", "look", "a"], ["b", "say", "parcel"], ["a", "pose", ""], ["a", "give", "b"], ["b", "look", 0.0, 0.7], ["b", "act", "give", 1.0], ["b", "drop"], ["", "prop", "p", "story/luggage_trolley_full", 0.0, 0.7, 0.45, 90, "trolley"]]},
			{"scene": "neatly done", "cast": {"a": ["alfie", -2.4, 0.0, "right"], "b": ["briggs", 1.6, 0.3, "a"]},
				"beats": [["a", "push", "story/luggage_trolley_full"], ["a", "film"], ["a", "go", -0.1, 0.0], ["a", "look", "b"], ["b", "say", "thumbs_up", "wave"], ["a", "act", "cheer", 1.4]]},
			{"scene": "his own cap", "later": 3, "cast": {"a": ["alfie", -0.6, 0.0, "b"], "b": ["briggs", 1.6, 0.0, "a"]},
				"beats": [["b", "hold", "story/porter_cap_held", 1.0], ["b", "film"], ["b", "to", "a"], ["b", "say", "cap", "carry"], ["b", "act", "give", 0.8], ["b", "drop"], ["a", "wear", "story/porter_cap"], ["a", "act", "cheer", 1.6], ["b", "act", "shake_hands", 1.4]]},
		]},
	# A bit bigger each time; a puddle by spring.
	"snowman": {
		"after": {"scene": "the snowman again", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"]}, "props": {"snow": ["story/snowman_done", 0.0, 0.2, 0.4]},
			"beats": [["a", "film"], ["a", "act", "cheer", 1.4], ["a", "say", "snowflake", "cheer"]]},
		"chapters": [
			{"scene": "a snowball", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"]}, "props": {"snow": ["story/snowman_1", 0.0, 0.1, 0.4]},
				"beats": [["a", "film"], ["a", "act", "pick_up", 1.0], ["a", "say", "snowflake", "cheer"]]},
			{"scene": "a bigger one", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"]}, "props": {"snow": ["story/snowman_1", 0.0, 0.1, 0.4]},
				"beats": [["a", "film"], ["a", "act", "pick_up", 1.0], ["a", "act", "give", 1.0], ["", "prop", "snow", "story/snowman_2", 0.0, 0.1, 0.4], ["a", "say", "snowflake", "cheer"]]},
			{"scene": "a carrot", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"], "b": ["someone", 3.0, 0.0, "a"]}, "props": {"snow": ["story/snowman_2", 0.0, 0.1, 0.4]},
				"beats": [["b", "hold", "story/carrot", 1.0], ["b", "film"], ["b", "go", 0.95, 0.0], ["b", "look", 0.0, 0.1], ["b", "say", "carrot", "carry"], ["b", "act", "give", 0.8], ["b", "drop"], ["", "prop", "snow", "story/snowman_3", 0.0, 0.1, 0.4], ["a", "act", "cheer", 1.4]]},
			{"scene": "a hat", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"], "b": ["someone", 3.0, 0.0, "a"]}, "props": {"snow": ["story/snowman_3", 0.0, 0.1, 0.4]},
				"beats": [["b", "film"], ["b", "go", 0.95, 0.0], ["b", "look", 0.0, 0.1], ["b", "say", "hat"], ["b", "act", "give", 0.8], ["", "prop", "snow", "story/snowman_4", 0.0, 0.1, 0.4], ["a", "act", "cheer", 1.4]]},
			{"scene": "a scarf", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"], "b": ["someone", 3.0, 0.0, "a"]}, "props": {"snow": ["story/snowman_4", 0.0, 0.1, 0.4]},
				"beats": [["b", "film"], ["b", "go", 0.95, 0.0], ["b", "look", 0.0, 0.1], ["b", "act", "give", 0.8], ["", "prop", "snow", "story/snowman_done", 0.0, 0.1, 0.4], ["a", "say", "heart", "cheer"]]},
			{"scene": "a puddle and a hat", "season": SPRING, "cast": {"a": ["wilf", -1.0, 0.0, "right"]}, "props": {"snow": ["story/snowman_puddle", 0.0, 0.1, 0.4]},
				"beats": [["a", "film"], ["a", "act", "sad", 2.4], ["a", "look", -1.0, -4.0], ["a", "say", "sun", "idle"]]},
			{"scene": "and again", "season": WINTER, "cast": {"a": ["wilf", -1.0, 0.0, "right"]}, "props": {"snow": ["story/snowman_1", 0.0, 0.1, 0.4]},
				"beats": [["a", "film"], ["a", "act", "pick_up", 1.0], ["a", "say", "heart", "cheer"]]},
		]},
	# Spring: seeds in a tub, and by summer flowers for everyone.
	"tub": {
		"after": {"scene": "flowers for you", "season": [SPRING, SUMMER], "cast": {"a": ["fern", -0.9, 0.0, "b"], "b": ["someone", 2.4, 0.0, "a"]}, "props": {"tub": ["decor/flower_tub", -1.6, 0.5, 0.5]},
			"beats": [["a", "hold", "cargo/daffodils", 0.45], ["b", "to", "a"], ["a", "give", "b"], ["b", "say", "flower", "carry"]]},
		"chapters": [
			{"scene": "sowing", "season": SPRING, "cast": {"a": ["fern", -0.95, 0.0, "right"]}, "props": {"tub": ["story/tub_soil", 0.0, 0.2, 0.5]},
				"beats": [["a", "film"], ["a", "act", "pick_up", 1.0], ["a", "say", "seed", "give"]]},
			{"scene": "a sprout", "season": SPRING, "cast": {"a": ["fern", -0.95, 0.0, "right"]}, "props": {"tub": ["story/tub_sprout", 0.0, 0.2, 0.5]},
				"beats": [["a", "hold", "story/watering_can", 1.0], ["a", "film"], ["a", "act", "give", 1.6], ["a", "say", "leaf", "cheer"]]},
			{"scene": "in flower", "season": SPRING, "cast": {"a": ["fern", -0.95, 0.0, "right"], "b": ["someone", 2.6, 0.0, "a"]}, "props": {"tub": ["decor/flower_tub", 0.0, 0.2, 0.5]},
				"beats": [["a", "film"], ["a", "say", "flower", "cheer"], ["b", "go", 1.0, 0.0], ["b", "look", 0.0, 0.2], ["b", "act", "sad", 1.2]]},
			{"scene": "a bouquet for everyone", "season": [SPRING, SUMMER], "later": 4, "cast": {"a": ["fern", -0.4, 0.0, "right"], "b": ["someone", 2.2, 0.0, "a"], "c": ["child", 3.2, 0.2, "a"]}, "props": {"tub": ["decor/flower_tub", -1.4, 0.4, 0.5]},
				"beats": [["a", "hold", "cargo/daffodils", 0.45], ["a", "film"], ["b", "to", "a"], ["a", "give", "b"], ["b", "act", "carry", 1.0], ["b", "go", 0.9, 0.5], ["a", "hold", "cargo/daffodils", 0.45], ["c", "to", "a"], ["a", "give", "c"], ["c", "say", "heart", "cheer"]]},
		]},
	# Summer: a kite out of reach, on a post so everyone can see it.
	"kite": {
		"after": {"scene": "a good wind", "season": SUMMER, "cast": {"a": ["robin", -0.6, 0.0, "right"]},
			"beats": [["a", "wear", "story/kite_flying"], ["a", "film"], ["a", "run", 1.4, 0.0], ["a", "say", "kite", "cheer"]]},
		"chapters": [
			{"scene": "stuck", "season": SUMMER, "cast": {"a": ["robin", -1.1, 0.0, "right"]}, "props": {"post": ["story/kite_post", 0.0, 0.2, 0.2]},
				"beats": [["a", "film"], ["a", "act", "look_up", 2.0], ["a", "say", "kite", "sad"]]},
			{"scene": "jump for it", "season": SUMMER, "cast": {"a": ["robin", -1.3, 0.0, "right"], "b": ["someone", 0.8, 0.0, "left"]}, "props": {"post": ["story/kite_post", 0.0, 0.2, 0.2]},
				"beats": [["b", "film"], ["b", "act", "cheer", 3.0], ["b", "say", "sweat", "sad"]]},
			{"scene": "the long broom", "season": SUMMER, "cast": {"a": ["robin", -1.3, 0.0, "right"], "b": ["twig", 0.8, 0.0, "left"]}, "props": {"post": ["story/kite_post", 0.0, 0.2, 0.2]},
				"beats": [["b", "hold", "story/broom", 1.0], ["b", "film"], ["b", "act", "throw", 1.0], ["b", "act", "throw", 1.0], ["b", "say", "question", "look_up"]]},
			{"scene": "a clever plan", "season": SUMMER, "cast": {"a": ["robin", -1.3, 0.0, "right"], "b": ["someone", 0.8, 0.0, "left"], "c": ["someone", 1.6, 0.3, "left"]}, "props": {"post": ["story/kite_post", 0.0, 0.2, 0.2]},
				"beats": [["b", "film"], ["c", "say", "bulb"], [["b", "act", "cheer", 1.6], ["c", "act", "cheer", 1.6]], ["a", "act", "look_up", 1.6]]},
			{"scene": "down it comes", "season": SUMMER, "cast": {"a": ["robin", -1.1, 0.0, "right"], "b": ["someone", 1.2, 0.0, "left"]}, "props": {"post": ["story/kite_post", 0.0, 0.2, 0.2]},
				"beats": [["a", "film"], ["a", "act", "look_up", 1.6], ["", "puff_at", "post"], ["", "prop", "post", "story/kite_post_empty", 0.0, 0.2, 0.2], ["a", "hold", "story/kite", 1.0], ["a", "say", "heart", "cheer"], ["b", "act", "cheer", 1.4]]},
		]},
	# Autumn: as soon as the leaves are in a pile, somebody jumps in.
	"leaves": {
		"after": {"scene": "leaves again", "season": AUTUMN, "cast": {"a": ["twig", -1.4, 0.2, "right"], "b": ["child", 1.6, 0.0, "left"]}, "props": {"pile": ["story/leaf_pile_big", 0.0, 0.0, 0.0]},
			"beats": [["a", "hold", "story/broom", 1.0], ["b", "run", 0.0, 0.0], ["b", "puff", "leaves"], ["b", "say", "leaf", "cheer"]]},
		"chapters": [
			{"scene": "sweeping up", "season": AUTUMN, "cast": {"a": ["twig", -1.0, 0.0, "right"]}, "props": {"pile": ["story/leaf_pile", 0.0, 0.0, 0.0]},
				"beats": [["a", "hold", "story/broom", 1.0], ["a", "film"], ["a", "act", "play", 2.4], ["a", "say", "leaf", "play"]]},
			{"scene": "right through it", "season": AUTUMN, "cast": {"a": ["twig", -1.2, 0.3, "right"], "b": ["child", 3.0, 0.0, "left"]}, "props": {"pile": ["story/leaf_pile_big", 0.0, 0.0, 0.0]},
				"beats": [["a", "hold", "story/broom", 1.0], ["a", "film"], ["a", "act", "play", 1.2], ["b", "run", 0.0, -0.1], ["b", "puff", "leaves"], ["", "prop", "pile", "story/leaf_pile", 0.0, 0.0, 0.0], ["b", "act", "cheer", 1.0], ["a", "say", "exclaim", "idle"]]},
			{"scene": "the dog too", "season": AUTUMN, "cast": {"a": ["twig", -1.2, 0.3, "right"], "q": ["biscuit", 3.0, 0.0, "left"]}, "props": {"pile": ["story/leaf_pile_big", 0.0, 0.0, 0.0]},
				"beats": [["a", "hold", "story/broom", 1.0], ["q", "film"], ["q", "run", 0.0, -0.1], ["q", "puff", "leaves"], ["", "prop", "pile", "story/leaf_pile", 0.0, 0.0, 0.0], ["q", "act", "cheer", 1.2], ["a", "say", "sweat", "sad"]]},
			{"scene": "nobody's looking", "season": AUTUMN, "cast": {"a": ["twig", -1.8, 0.0, "right"]}, "props": {"pile": ["story/leaf_pile_big", 0.0, 0.0, 0.0]},
				"beats": [["a", "film"], ["a", "look", -5.0, 0.0], ["", "wait", 1.0], ["a", "look", 5.0, 0.0], ["", "wait", 1.0], ["a", "run", 0.0, 0.0], ["a", "puff", "leaves"], ["a", "say", "star", "cheer"]]},
		]},
	# Winter: longer at every stop.
	"scarf": {
		"after": {"scene": "warm as toast", "season": WINTER, "cast": {"a": ["purl", 0.0, 0.3, "track"], "b": ["someone", -0.6, 0.3, "track"], "c": ["someone", 0.6, 0.3, "track"]}, "props": {"scarf": ["story/scarf_family", 0.0, 0.3, 0.0]},
			"beats": [["a", "film"], ["", "wait", 1.0], ["a", "say", "snowflake", "idle"]]},
		"chapters": [
			{"scene": "casting on", "season": WINTER, "cast": {"a": ["purl", 0.0, 0.0, "track"]},
				"beats": [["a", "hold", "story/scarf_1", 1.0], ["a", "act", "play", 2.0], ["a", "say", "yarn", "play"]]},
			{"scene": "a longer scarf", "season": WINTER, "cast": {"a": ["purl", 0.0, 0.0, "track"]},
				"beats": [["a", "hold", "story/scarf_2", 1.0], ["a", "act", "play", 2.0], ["a", "say", "yarn", "play"]]},
			{"scene": "longer still", "season": WINTER, "cast": {"a": ["purl", 0.0, 0.0, "track"], "b": ["child", 2.0, 0.0, "a"]},
				"beats": [["a", "hold", "story/scarf_3", 1.0], ["a", "pose", "play"], ["a", "film"], ["b", "go", 1.2, 0.0], ["b", "look", "a"], ["b", "say", "question", "idle"]]},
			{"scene": "room for everyone", "season": WINTER, "cast": {"a": ["purl", 0.0, 0.3, "track"], "b": ["someone", -2.2, 0.3, "a"], "c": ["someone", 2.2, 0.3, "a"]},
				"beats": [["a", "film"], [["b", "go", -0.6, 0.3], ["c", "go", 0.6, 0.3]], [["a", "look", 0.0, -4.0], ["b", "look", -0.6, -4.0], ["c", "look", 0.6, -4.0]], ["", "prop", "scarf", "story/scarf_family", 0.0, 0.3, 0.0], ["", "wait", 0.8], ["a", "say", "heart", "cheer"]]},
		]},
	# Dawn: warm bread for the first train.
	"baker": {
		"after": {"scene": "fresh bread", "time": "dawn", "cast": {"a": ["bettina", -1.6, 0.0, "b"], "b": ["morris", 0.6, 0.0, "a"]},
			"beats": [["a", "hold", "story/bread_basket", 1.0], ["a", "to", "b"], ["a", "say", "bread", "carry"], ["b", "act", "cheer", 1.4]]},
		"chapters": [
			{"scene": "asleep on his feet", "time": "dawn", "cast": {"a": ["bettina", -2.6, 0.0, "b"], "b": ["morris", 0.6, 0.0, "track"]},
				"beats": [["b", "pose", "sad"], ["a", "hold", "story/bread_basket", 1.0], ["b", "say", "sleep", "sad"], ["a", "go", -0.6, 0.2], ["a", "look", "b"], ["", "wait", 1.0]]},
			{"scene": "what's that smell?", "time": "dawn", "cast": {"a": ["bettina", -1.6, 0.0, "b"], "b": ["morris", 0.6, 0.0, "track"]},
				"beats": [["b", "pose", "sad"], ["a", "hold", "story/bread_basket", 1.0], ["a", "to", "b"], ["b", "pose", ""], ["b", "look", "a"], ["b", "say", "question", "idle"]]},
			{"scene": "warm bread", "time": "dawn", "cast": {"a": ["bettina", -1.6, 0.0, "b"], "b": ["morris", 0.6, 0.0, "a"]},
				"beats": [["a", "hold", "story/bread_basket", 1.0], ["a", "to", "b"], ["a", "act", "give", 1.0], ["b", "hold", "story/loaf", 1.0], ["b", "say", "bread", "cheer"]]},
			{"scene": "wide awake", "time": "dawn", "cast": {"a": ["bettina", 0.6, 0.0, "b"], "b": ["morris", -2.2, 0.0, "a"]},
				"beats": [["b", "hold", "story/tea_for_two", 1.0], ["b", "film"], ["b", "to", "a"], ["b", "give", "a"], ["b", "say", "sun", "cheer"]]},
		]},
	# Dusk: one lantern after the other.
	"lamplighter": {
		"after": {"scene": "lights on", "time": "dusk", "cast": {"a": ["wick", -1.6, 0.1, "b"], "b": ["pip", -0.5, -0.2, "right"]}, "props": {"one": ["story/lantern_post", 0.4, 0.2, 0.2]},
			"beats": [["b", "hold", "story/lighting_pole", 0.7], ["b", "film"], ["b", "act", "give", 1.0], ["", "prop", "one", "story/lantern_post_lit", 0.4, 0.2, 0.2], ["b", "say", "flame", "cheer"]]},
		"chapters": [
			{"scene": "one by one", "time": "dusk", "cast": {"a": ["wick", -2.6, -0.1, "right"], "b": ["pip", 3.4, 0.0, "a"]}, "props": {"one": ["story/lantern_post", -1.4, 0.4, 0.2], "two": ["story/lantern_post", 1.4, 0.4, 0.2]},
				"beats": [["a", "hold", "story/lighting_pole", 1.0], ["a", "film"], ["a", "go", -1.9, -0.1], ["a", "look", -1.4, 0.4], ["a", "act", "give", 1.0], ["", "prop", "one", "story/lantern_post_lit", -1.4, 0.4, 0.2], ["a", "say", "flame", "carry"],
					["a", "go", 0.8, -0.1], ["a", "look", 1.4, 0.4], ["a", "act", "give", 1.0], ["", "prop", "two", "story/lantern_post_lit", 1.4, 0.4, 0.2]]},
			{"scene": "somebody's watching", "time": "dusk", "cast": {"a": ["wick", -0.7, -0.1, "right"], "b": ["pip", 2.6, 0.0, "a"]}, "props": {"one": ["story/lantern_post", 0.0, 0.4, 0.2]},
				"beats": [["a", "hold", "story/lighting_pole", 1.0], ["b", "film"], ["b", "go", 0.9, 0.0], ["b", "look", "a"], ["b", "say", "question", "look_up"], ["a", "act", "give", 1.0], ["", "prop", "one", "story/lantern_post_lit", 0.0, 0.4, 0.2]]},
			{"scene": "holding the pole", "time": "dusk", "cast": {"a": ["wick", -0.7, -0.1, "b"], "b": ["pip", 0.9, -0.1, "a"]}, "props": {"one": ["story/lantern_post_lit", 0.0, 0.7, 0.2]},
				"beats": [["a", "hold", "story/lighting_pole", 0.8], ["a", "film"], ["b", "to", "a"], ["a", "give", "b"], ["b", "say", "exclaim", "carry"]]},
			{"scene": "Pip lights one", "time": "dusk", "cast": {"a": ["wick", -1.6, 0.1, "b"], "b": ["pip", -0.5, -0.2, "right"]}, "props": {"one": ["story/lantern_post", 0.4, 0.2, 0.2]},
				"beats": [["b", "hold", "story/lighting_pole", 0.7], ["b", "film"], ["b", "look", 0.4, 0.2], ["b", "act", "give", 1.4], ["", "prop", "one", "story/lantern_post_lit", 0.4, 0.2, 0.2], ["b", "say", "star", "cheer"], ["a", "act", "cheer", 1.4]]},
		]},
	# Night: one more person at the telescope each time.
	"stargazer": {
		"after": {"scene": "a clear night", "time": "night", "cast": {"a": ["stella", -0.8, 0.0, "right"], "b": ["someone", 1.2, 0.0, "left"]}, "props": {"scope": ["story/telescope", 0.0, 0.2, 0.3]},
			"beats": [["a", "film"], ["b", "pose", "look_up"], ["a", "say", "star"], ["", "star"], ["b", "act", "cheer", 1.4]]},
		"chapters": [
			{"scene": "alone with the stars", "time": "night", "cast": {"a": ["stella", -0.8, 0.0, "right"]}, "props": {"scope": ["story/telescope", 0.0, 0.2, 0.3]},
				"beats": [["a", "film"], ["a", "act", "sad", 2.0], ["a", "act", "look_up", 1.6], ["a", "say", "star", "look_up"]]},
			{"scene": "can I look?", "time": "night", "cast": {"a": ["stella", -0.8, 0.0, "right"], "b": ["child", 3.0, 0.0, "left"]}, "props": {"scope": ["story/telescope", 0.0, 0.2, 0.3]},
				"beats": [["a", "pose", "look_up"], ["b", "film"], ["b", "go", 0.9, 0.0], ["b", "look", 0.0, 0.2], ["b", "say", "question", "idle"], ["a", "act", "wave", 1.2]]},
			{"scene": "three of them", "time": "night", "cast": {"a": ["stella", -0.8, 0.0, "right"], "b": ["child", 0.9, 0.0, "left"], "c": ["someone", 3.4, 0.2, "left"]}, "props": {"scope": ["story/telescope", 0.0, 0.2, 0.3]},
				"beats": [["b", "pose", "look_up"], ["c", "film"], ["c", "go", 1.7, 0.2], ["c", "look", 0.0, 0.2], ["c", "pose", "look_up"], ["b", "say", "star", "look_up"]]},
			{"scene": "a shooting star", "time": "night", "cast": {"a": ["stella", -0.8, 0.0, "right"], "b": ["child", 0.9, 0.0, "left"], "c": ["someone", 1.7, 0.2, "left"], "d": ["someone", -1.7, 0.2, "right"]}, "props": {"scope": ["story/telescope", 0.0, 0.2, 0.3]},
				"beats": [["a", "film"], [["a", "pose", "look_up"], ["b", "pose", "look_up"], ["c", "pose", "look_up"], ["d", "pose", "look_up"]], ["", "wait", 2.0], ["", "star"], ["a", "say", "shooting_star", "cheer"], [["b", "act", "cheer", 1.6], ["c", "act", "cheer", 1.6], ["d", "act", "cheer", 1.6]]]},
		]},
}
