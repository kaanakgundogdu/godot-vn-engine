class_name VNEngineCmdMove
extends VNEngineCommand

func command_name() -> String:
	return "move"

func apply(args: String, ctx: VNEngineCommandContext) -> void:
	var tokens := args.strip_edges().split(" ", false)
	if tokens.is_empty():
		VNEngineLog.warn("CmdMove", "Missing argument: '@move' expects a character id")
		return

	var id := tokens[0].to_lower()
	var position := ""
	var flip := ""
	var duration := 0.4

	var i := 1
	while i < tokens.size():
		if tokens[i] == "to" and i + 1 < tokens.size():
			position = tokens[i + 1]
			i += 2
		elif tokens[i] == "over" and i + 1 < tokens.size():
			duration = tokens[i + 1].to_float()
			i += 2
		elif tokens[i].begins_with("flip="):
			flip = VNEngineCmdShow.parse_flip(tokens[i], "CmdMove")
			i += 1
		else:
			i += 1

	if position == "" and flip == "":
		VNEngineLog.warn("CmdMove", "'@move %s' expects a 'to <position>' or 'flip=on|off'" % id)
		return

	if ctx.state.characters.has(id):
		var value: Variant = ctx.state.characters[id]
		if typeof(value) == TYPE_STRING:
			value = {"expression": value, "position": "center"}
			ctx.state.characters[id] = value
		if typeof(value) == TYPE_DICTIONARY:
			if position != "":
				value["position"] = position
			if flip != "":
				value["flip"] = flip == "on"

	if ctx.characters and position != "":
		ctx.characters.move_character(id, position, duration)
	if ctx.characters and flip != "":
		ctx.characters.flip_character(id, flip == "on")
