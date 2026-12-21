class_name VNEngineStoryWarp
extends RefCounted

const REQUEST_FILE := "user://vn_engine_warp.json"
const REQUEST_LIFETIME := 60.0
const STATE_COMMANDS: PackedStringArray = ["bg", "cg", "cg_hide", "show", "hide", "leave", "move", "wear", "unwear", "music", "bgm_stop", "ambient", "weather", "zoom", "textfx"]


static func write_request(file: String, line: int) -> void:
	var out: FileAccess = FileAccess.open(REQUEST_FILE, FileAccess.WRITE)
	out.store_string(JSON.stringify({"file": file, "line": line, "time": Time.get_unix_time_from_system()}))
	out.close()


static func take_request() -> Dictionary:
	if not OS.has_feature("editor") or not FileAccess.file_exists(REQUEST_FILE):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REQUEST_FILE))
	DirAccess.remove_absolute(REQUEST_FILE)
	if not data is Dictionary or Time.get_unix_time_from_system() - float(data.get("time", 0.0)) > REQUEST_LIFETIME:
		return {}
	return data


static func target_index(script: VNEngineStoryScript, line: int) -> int:
	var index: int = 0
	var best: int = -1
	for i in script.nodes.size():
		var node_line: int = script.nodes[i].line
		if node_line <= line and node_line > best:
			best = node_line
			index = i
	return index


static func build_state(script: VNEngineStoryScript, index: int, state: VNEngineStoryState, cast: VNEngineCast) -> void:
	var bus: VNEngineCommandBus = VNEngineCommandBus.new()
	VNEngineCommandRegistry.register_all(bus)
	var ctx: VNEngineCommandContext = VNEngineCommandContext.new()
	ctx.state = state
	ctx.script_res = script
	ctx.bus = bus
	ctx.cast = cast

	for i in index:
		var node: VNEngineStoryNode = script.nodes[i]
		for entry in node.commands:
			var cname: String = entry.get("name", "")
			if cname == "adv":
				state.text_mode = "adv"
			elif cname == "nvl" and VNEngineLocale.args(entry).strip_edges() == "":
				state.text_mode = "nvl"
			elif STATE_COMMANDS.has(cname):
				bus.apply(cname, VNEngineLocale.args(entry), ctx)
		var shown: Variant = state.characters.get(node.speaker_id)
		if node.expression != "" and shown is Dictionary:
			shown["expression"] = node.expression
		if node.speaker_id != "":
			state.last_speaker = node.speaker_id

	state.current_file = script.source_path
	state.current_node_id = script.nodes[index].id
