@tool
class_name VNEngineCommandDocs
extends RefCounted

const ENUMS := {
	"position": ["far_left", "left", "center", "right", "far_right"],
	"transition": ["fade", "dissolve", "instant"],
	"sprite_transition": ["fade", "instant"],
	"screen_transition": ["fade", "wipe_left", "wipe_right", "wipe_up", "wipe_down", "shutter", "flash", "instant"],
	"chapter_transition": [
		"fade", "wipe_left", "wipe_right", "wipe_up", "wipe_down", "shutter", "flash",
		"slide_left", "slide_right", "slide_up", "slide_down", "instant",
	],
	"weather": ["rain", "snow", "fog", "stop"],
	"weather_place": ["behind", "front", "top"],
	"shot": ["far", "mid", "close"],
	"textfx": ["glitch", "off"],
	"animation": ["bounce", "shake", "nod", "jump"],
	"bool": ["on", "off"],
	"window": ["show", "hide"],
	"nvl": ["clear"],
	"op": ["=", "+=", "-=", "*=", "/="],
	"stop": ["stop"],
	"reset": ["reset"],
	"all": ["all"],
}

const DOCS := {
	"bg": {
		"syntax": "@bg <background> [with <transition>] [seconds]",
		"summary": "Changes the background and closes any CG.",
		"example": "@bg classroom with dissolve 1.5",
		"args": [["background"], ["number"]],
		"words": {"with": "transition"},
		"ordered": true,
	},
	"cg": {
		"syntax": "@cg <cg> [keep] [with <transition>] [seconds]",
		"summary": "Shows a CG over the background and hides the characters, unless you write keep.",
		"example": "@cg cg_cottage_fire_01 with fade 1.0",
		"args": [["cg"], ["number"]],
		"words": {"keep": "", "with": "transition"},
		"ordered": true,
	},
	"cg_hide": {
		"syntax": "@cg_hide [with <transition>]",
		"summary": "Closes the CG and goes back to the last background.",
		"example": "@cg_hide with dissolve",
		"args": [],
		"words": {"with": "transition"},
	},
	"show": {
		"syntax": "@show <character> [expression] [at <position>] [with <transition>] [outfit=<outfit>] [pose=<pose>] [shot=<shot>] [flip=on|off]",
		"summary": "Puts a character on screen, or changes the look of one that is already there.",
		"example": "@show hana happy at left",
		"args": [["character"], ["expression"]],
		"words": {"at": "position", "with": "sprite_transition", "outfit=": "outfit", "pose=": "pose", "shot=": "shot", "flip=": "bool"},
		"args_first": true,
	},
	"hide": {
		"syntax": "@hide <character> [with <transition>]",
		"summary": "Takes a character off the screen.",
		"example": "@hide hana",
		"args": [["character"]],
		"words": {"with": "sprite_transition"},
	},
	"leave": {
		"syntax": "@leave <character> [with <transition>]",
		"summary": "Same as @hide.",
		"example": "@leave hana with instant",
		"args": [["character"]],
		"words": {"with": "sprite_transition"},
	},
	"wear": {
		"syntax": "@wear <character> <extra>[, <extra> ...]",
		"summary": "Puts extras like glasses on a character that is on screen.",
		"example": "@wear mei glasses",
		"args": [["character"], ["extra"]],
		"words": {},
		"rest": true,
		"commas": true,
	},
	"unwear": {
		"syntax": "@unwear <character> <extra>[, <extra> ...]|all",
		"summary": "Takes extras off a character that is on screen, or all of them with all.",
		"example": "@unwear mei glasses",
		"args": [["character"], ["extra", "all"]],
		"words": {},
		"rest": true,
		"commas": true,
	},
	"move": {
		"syntax": "@move <character> [to <position>] [over <seconds>] [flip=on|off]",
		"summary": "Slides a character to another position, or flips it.",
		"example": "@move hana to right over 0.8",
		"args": [["character"]],
		"words": {"to": "position", "over": "number", "flip=": "bool"},
	},
	"shake": {
		"syntax": "@shake [strength]",
		"summary": "Shakes the screen for a moment, 10 is the normal strength.",
		"example": "@shake 20",
		"args": [["number"]],
		"words": {},
	},
	"animate": {
		"syntax": "@animate <character> <animation> [key=value ...] [wait]",
		"summary": "Plays an animation on a character, and with wait the story stops until it ends.",
		"example": "@animate hana bounce wait",
		"args": [["character"], ["animation"]],
		"words": {"wait": ""},
	},
	"transition": {
		"syntax": "@transition <kind> [seconds]",
		"summary": "Plays a full screen transition and waits until it ends.",
		"example": "@transition wipe_left 0.8",
		"args": [["screen_transition"], ["number"]],
		"words": {},
	},
	"window": {
		"syntax": "@window show|hide",
		"summary": "Shows or hides the dialog box.",
		"example": "@window hide",
		"args": [["window"]],
		"words": {},
	},
	"music": {
		"syntax": "@music <music>|stop [fade=<seconds>]",
		"summary": "Plays a music track, or stops the music with stop.",
		"example": "@music calm_theme fade=2",
		"args": [["music", "stop"]],
		"words": {"fade=": "number"},
	},
	"bgm_stop": {
		"syntax": "@bgm_stop [fade=<seconds>]",
		"summary": "Stops the music.",
		"example": "@bgm_stop fade=1.5",
		"args": [],
		"words": {"fade=": "number"},
	},
	"ambient": {
		"syntax": "@ambient <ambient>|stop [fade=<seconds>]",
		"summary": "Plays a looping background sound like rain, or stops it with stop.",
		"example": "@ambient rain_loop fade=2",
		"args": [["ambient", "stop"]],
		"words": {"fade=": "number"},
	},
	"sfx": {
		"syntax": "@sfx <sfx>",
		"summary": "Plays a sound effect once.",
		"example": "@sfx door_knock",
		"args": [["sfx"]],
		"words": {},
	},
	"voice": {
		"syntax": "@voice <voice>",
		"summary": "Plays a voice file with the next line.",
		"example": "@voice hana_001",
		"args": [["voice"]],
		"words": {},
	},
	"movie": {
		"syntax": "@movie <movie>",
		"summary": "Plays a video and waits until it ends.",
		"example": "@movie op_sunflower",
		"args": [["movie"]],
		"words": {},
	},
	"set_var": {
		"syntax": "@set_var <name> =|+=|-=|*=|/= <value>",
		"summary": "Sets or changes a variable, the value can be a number, a text in quotes or math with other flags.",
		"example": "@set_var roll = rand(1, 6)",
		"args": [["flag"], ["op"], ["flag", "any"]],
		"words": {},
		"rest": true,
	},
	"flag": {
		"syntax": "@flag <flag> =|+=|-=|*=|/= <value>",
		"summary": "Sets or changes a flag from the flag list, and keeps its type and scope.",
		"example": "@flag hana_affection += 1",
		"args": [["flag"], ["op"], ["flag", "any"]],
		"words": {},
		"rest": true,
	},
	"jump": {
		"syntax": "@jump <node>",
		"summary": "Goes to another node in this file.",
		"example": "@jump kitchen",
		"args": [["node"]],
		"words": {},
	},
	"jump_if": {
		"syntax": "@jump_if <condition> -> <node>",
		"summary": "Goes to another node when the condition is true.",
		"example": "@jump_if hana_affection >= 3 -> kitchen",
		"args": [["condition"]],
		"words": {"->": "node"},
		"rest": true,
	},
	"call": {
		"syntax": "@call <node>",
		"summary": "Goes to another node and comes back at @return.",
		"example": "@call kitchen",
		"args": [["node"]],
		"words": {},
	},
	"return": {
		"syntax": "@return",
		"summary": "Goes back to the node after the last @call.",
		"example": "@return",
		"args": [],
		"words": {},
	},
	"scene": {
		"syntax": "@scene <file> [node]",
		"summary": "Switches to another scenario file, and can start at a node in it.",
		"example": "@scene res://my_game/scenario/chapter1/scenario2.txt",
		"args": [["any"], ["any"]],
		"words": {},
	},
	"wait": {
		"syntax": "@wait <seconds>",
		"summary": "Stops the story for some seconds.",
		"example": "@wait 1.5",
		"args": [["number"]],
		"words": {},
	},
	"end": {
		"syntax": "@end [ending] [transition=<kind>] [time=<seconds>]",
		"summary": "Ends the story, with an ending id if you give one.",
		"example": "@end ending_warm transition=fade time=1.5",
		"args": [["ending"]],
		"words": {"transition=": "chapter_transition", "time=": "number"},
	},
	"goto_chapter": {
		"syntax": "@goto_chapter <chapter> [transition=<kind>] [time=<seconds>]",
		"summary": "Starts another chapter.",
		"example": "@goto_chapter chapter2 transition=wipe_left time=1",
		"args": [["chapter"]],
		"words": {"transition=": "chapter_transition", "time=": "number"},
	},
	"credits": {
		"syntax": "@credits [variant]",
		"summary": "Opens the credits screen right away.",
		"example": "@credits",
		"args": [["any"]],
		"words": {},
	},
	"choice_timer": {
		"syntax": "@choice_timer <seconds> [default_index]",
		"summary": "Puts a countdown on the choices of this node, and picks the choice at default_index (0 is the first) when time runs out.",
		"example": "@choice_timer 5 1",
		"args": [["number"], ["number"]],
		"words": {},
	},
	"chapter_title": {
		"syntax": "@chapter_title [\"title\"] [\"subtitle\"] [seconds]",
		"summary": "Shows a title card and waits, with no text it uses the chapter's own title and intro style.",
		"example": "@chapter_title \"Chapter Two\" \"One Last Choice\" 2.0",
		"args": [["text"], ["text"], ["number"]],
		"words": {},
	},
	"eyecatch": {
		"syntax": "@eyecatch <cg|background> [seconds]",
		"summary": "Shows a full screen image for a moment and waits.",
		"example": "@eyecatch cg_cottage_fire_01 2.0",
		"args": [["cg", "background"], ["number"]],
		"words": {},
	},
	"datecard": {
		"syntax": "@datecard \"line 1\" [\"line 2\"] [\"line 3\"]",
		"summary": "Shows a card with up to three lines, like a date and a place, and waits.",
		"example": "@datecard \"April 7\" \"Monday\" \"After school\"",
		"args": [["text"], ["text"], ["text"]],
		"words": {},
	},
	"flow": {
		"syntax": "@flow \"Title\"",
		"summary": "Gives this node a box with this title in the flowchart, once per node and not inside @if.",
		"example": "@flow \"The Storm\"",
		"args": [["text"]],
		"words": {},
		"rest": true,
	},
	"nvl": {
		"syntax": "@nvl [clear]",
		"summary": "Turns on full page text mode, or empties the page with clear.",
		"example": "@nvl",
		"args": [["nvl"]],
		"words": {},
	},
	"adv": {
		"syntax": "@adv",
		"summary": "Goes back to the normal dialog box after @nvl.",
		"example": "@adv",
		"args": [],
		"words": {},
	},
	"zoom": {
		"syntax": "@zoom <scale>|reset [at <x> <y>] [time=<seconds>]",
		"summary": "Zooms the background in on a point, x and y go from 0 to 1 and scale is 1 or more.",
		"example": "@zoom 1.5 at 0.7 0.4 time=2",
		"args": [["number", "reset"]],
		"words": {"at": "number number", "time=": "number"},
	},
	"weather": {
		"syntax": "@weather rain|snow|fog|stop [at=behind|front|top] [strength=<0.05-1>] [fade=<seconds>]",
		"summary": "Starts rain, snow or fog over the scene, or stops it with stop.",
		"example": "@weather rain strength=0.8 fade=2",
		"args": [["weather"]],
		"words": {"at=": "weather_place", "strength=": "number", "fade=": "number"},
	},
	"textfx": {
		"syntax": "@textfx glitch|off [strength=<0.05-1>]",
		"summary": "Breaks every dialog line with a glitch until you write off.",
		"example": "@textfx glitch strength=0.5",
		"args": [["textfx"]],
		"words": {"strength=": "number"},
	},
	"tts": {
		"syntax": "@tts \"text\"",
		"summary": "Reads a text out loud for players who turned text to speech on. Text to Speech must also be on in Project Settings.",
		"example": "@tts \"Hana slams the door.\"",
		"args": [["text"]],
		"words": {},
		"rest": true,
	},
	"if": {
		"syntax": "@if <condition>",
		"summary": "Runs the lines up to @elif, @else or @endif only when the condition is true.",
		"example": "@if hana_affection >= 3",
		"args": [["condition"]],
		"words": {},
		"rest": true,
	},
	"elif": {
		"syntax": "@elif <condition>",
		"summary": "Runs its lines when the conditions before it were false and this one is true.",
		"example": "@elif hana_affection >= 1",
		"args": [["condition"]],
		"words": {},
		"rest": true,
	},
	"else": {
		"syntax": "@else",
		"summary": "Runs its lines when no condition before it was true.",
		"example": "@else",
		"args": [],
		"words": {},
	},
	"endif": {
		"syntax": "@endif",
		"summary": "Closes an @if.",
		"example": "@endif",
		"args": [],
		"words": {},
	},
}

const LINES := {
	"node": {
		"syntax": "# <id> [| <alias>]",
		"summary": "Starts a node, ids have no spaces and no '~'.",
		"example": "# meet | greet",
	},
	"dialog": {
		"syntax": "<Speaker> (expression) [animation key=value ...]: <text>",
		"summary": "A line of dialog, the (expression) and the [animation] parts are optional.",
		"example": "Hana(happy)[bounce]: Hey! Over here.",
	},
	"choice": {
		"syntax": "- <text> -> <node> [if <condition>] [disabled_if <condition>] [once] [hint \"<text>\"]",
		"summary": "A choice that goes to a node, the extra words must be in this order.",
		"example": "- Open the door -> kitchen disabled_if has_key == false hint \"Needs the key.\"",
	},
	"comment": {
		"syntax": "// <text>",
		"summary": "A note for you, the game skips it.",
		"example": "// fix this scene later",
	},
}

const CHOICE_WORDS := {
	"if": "Hides the choice when the condition is false: if has_key",
	"disabled_if": "Shows the choice greyed out when the condition is true: disabled_if money < 10",
	"once": "Hides the choice after it was picked one time.",
	"hint": "A small text under the choice while disabled_if locks it, in quotes at the end of the line: hint \"Needs the key.\"",
}

const TEXT_TAGS := {
	"$": "Shows the value of a flag: {$hana_affection}",
	"w": "Waits some seconds, or for a click with no number: {w=0.5} or {w}",
	"p": "Waits for a click, then goes on in a new line: {p}",
	"speed": "Types the text inside faster or slower, must be closed: {speed=0.5}slowly{/speed}",
	"nw": "Goes to the next line without a click, only at the end of the line: {nw}",
	"lb": "A real [ in the text: [lb]",
	"rb": "A real ] in the text: [rb]",
	"b": "Bold: [b]text[/b]",
	"i": "Italic: [i]text[/i]",
	"u": "Underline: [u]text[/u]",
	"s": "Strikethrough: [s]text[/s]",
	"color": "Colors the text: [color=red]text[/color]",
	"font_size": "Changes the text size: [font_size=40]text[/font_size]",
	"pop": "Letters fade in and slide up as they type: [pop]text[/pop]",
	"bounce": "Letters hop once when they appear: [bounce]text[/bounce]",
	"drop": "Letters fall in from above: [drop]text[/drop]",
	"grow": "Letters scale up from nothing: [grow]text[/grow]",
	"spin": "Letters turn in from a tilt: [spin]text[/spin]",
	"decode": "Letters flicker through random characters first: [decode]text[/decode]",
	"jitter": "Letters twitch at random: [jitter amp=3]text[/jitter]",
	"glitch": "Letters jump and flash in short bursts: [glitch]text[/glitch]",
	"ghost": "Letters fade almost out and back: [ghost]text[/ghost]",
	"heartbeat": "Letters grow and shrink in a double thump: [heartbeat]text[/heartbeat]",
	"sway": "Letters tilt left and right: [sway]text[/sway]",
	"wave": "Letters move up and down in a wave: [wave]text[/wave]",
	"shake": "Letters shake: [shake]text[/shake]",
	"tornado": "Letters spin in small circles: [tornado]text[/tornado]",
	"rainbow": "Letters cycle through colors: [rainbow]text[/rainbow]",
	"pulse": "Letters fade in and out of a color: [pulse]text[/pulse]",
	"fade": "Letters fade out over a range: [fade start=4 length=8]text[/fade]",
}

const BRACE_TAGS: PackedStringArray = ["$", "w", "p", "speed", "nw"]


static func names() -> PackedStringArray:
	var result := PackedStringArray()
	for key: String in DOCS:
		result.append(key)
	result.sort()
	return result


static func get_doc(name: String) -> Dictionary:
	return DOCS.get(name, {})


static func next_kinds(name: String, tokens: PackedStringArray) -> PackedStringArray:
	var doc: Dictionary = get_doc(name)
	if doc.is_empty():
		return PackedStringArray()
	var scan: Dictionary = _scan(doc, tokens)
	if scan["pending"] != "":
		return PackedStringArray([scan["pending"]])
	var args: Array = doc["args"]
	var index: int = scan["positional"]
	if doc.get("args_first", false) and not scan["used"].is_empty():
		return PackedStringArray()
	if doc.get("commas", false) and index >= args.size() and not tokens[tokens.size() - 1].ends_with(","):
		return PackedStringArray()
	if index >= args.size():
		if not doc.get("rest", false) or args.is_empty():
			return PackedStringArray()
		index = args.size() - 1
	return PackedStringArray(args[index])


static func keywords(name: String, tokens: PackedStringArray) -> PackedStringArray:
	var result := PackedStringArray()
	var doc: Dictionary = get_doc(name)
	if doc.is_empty():
		return result
	var scan: Dictionary = _scan(doc, tokens)
	if scan["pending"] != "":
		return result
	var args: Array = doc["args"]
	if not args.is_empty() and scan["positional"] == 0:
		return result
	var used: Array = scan["used"]
	var words: Array = doc["words"].keys()
	if doc.get("ordered", false):
		if scan["positional"] > 1:
			return result
		if not used.is_empty():
			words = words.slice(words.find(used.back()) + 1)
	for word: String in words:
		if not used.has(word):
			result.append(word)
	return result


static func _scan(doc: Dictionary, tokens: PackedStringArray) -> Dictionary:
	var words: Dictionary = doc["words"]
	var used: Array[String] = []
	var positional: int = 0
	var pending: Array[String] = []
	for token: String in tokens:
		if not pending.is_empty():
			pending.remove_at(0)
			continue
		if words.has(token):
			used.append(token)
			if not token.ends_with("="):
				pending.assign(String(words[token]).split(" ", false))
			else:
				pending.assign([String(words[token])])
			continue
		var equals: int = token.find("=")
		if equals > 0 and words.has(token.substr(0, equals + 1)):
			used.append(token.substr(0, equals + 1))
			continue
		if equals > 0 and not _is_operator(token) and not doc.get("rest", false):
			continue
		positional += 1
	return {"positional": positional, "used": used, "pending": pending[0] if not pending.is_empty() else ""}


static func _is_operator(token: String) -> bool:
	return ENUMS["op"].has(token) or token in ["==", "!=", ">=", "<="]
