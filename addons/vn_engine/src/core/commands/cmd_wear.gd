class_name VNEngineCmdWear
extends VNEngineCommand

func command_name() -> String:
	return "wear"

func apply(args: String, ctx: VNEngineCommandContext) -> void:
	change(args, ctx, true)


static func change(args: String, ctx: VNEngineCommandContext, wear: bool) -> void:
	var command: String = "@wear" if wear else "@unwear"
	var tokens: PackedStringArray = args.strip_edges().split(" ", false, 1)
	if tokens.size() < 2:
		VNEngineLog.warn("CmdWear", "'%s' expects a character id and extra names, like '%s hana glasses'" % [command, command])
		return
	var id: String = tokens[0].to_lower()
	var shown: Variant = ctx.state.characters.get(id)
	if not shown is Dictionary:
		VNEngineLog.warn("CmdWear", "'%s %s': the character is not on screen, use @show first" % [command, id])
		return
	var extras: Array = shown.get("extras", []).duplicate()
	for part in tokens[1].split(",", false):
		var extra: String = part.strip_edges().to_lower()
		if wear and not extras.has(extra):
			extras.append(extra)
		elif not wear and extra == "all":
			extras.clear()
		elif not wear:
			extras.erase(extra)
	shown["extras"] = extras
	if ctx.characters:
		ctx.characters.refresh(id)
