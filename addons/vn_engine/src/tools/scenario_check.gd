@tool
class_name VNEngineScenarioCheck
extends RefCounted

const CHARACTER_COMMANDS: PackedStringArray = ["show", "hide", "move", "leave", "wear", "unwear"]


static func check(text: String, path: String, index: VNEngineProjectIndex) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var flag_list: VNEngineFlagList = index.flag_list if index != null else null
	var script: VNEngineStoryScript = VNEngineScenarioParser.parse_text(text, path, flag_list)
	for diag in script.diagnostics:
		var level: String = "error" if diag.severity == VNEngineParseDiagnostic.Severity.ERROR else "warning"
		if diag.severity == VNEngineParseDiagnostic.Severity.INFO:
			continue
		issues.append(_issue(diag.line, level, diag.message + (" (%s)" % diag.hint if diag.hint != "" else "")))
	if index != null:
		_unknown_characters(script, index, text, issues)
		_missing_assets(script, index, issues)
	issues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["line"] < b["line"])
	return issues


static func check_file(path: String, index: VNEngineProjectIndex) -> Array[Dictionary]:
	if not FileAccess.file_exists(path):
		return []
	return check(FileAccess.get_file_as_string(path), path, index)


static func _issue(line: int, level: String, message: String) -> Dictionary:
	return {"line": line, "severity": level, "message": message}


static func _unknown_characters(script: VNEngineStoryScript, index: VNEngineProjectIndex, text: String, issues: Array[Dictionary]) -> void:
	if index.cast == null:
		return
	for node in script.nodes:
		if node.speaker_id != "" and node.speaker_id != "narrator" and not index.is_character(node.speaker_id):
			issues.append(_issue(VNEngineLiveEdit.text_line(node, text), "warning", "%s is not in the cast (config/characters/)" % node.speaker_id))
		for cmd in node.commands:
			if not CHARACTER_COMMANDS.has(cmd.get("name", "")):
				continue
			var tokens: PackedStringArray = String(cmd.get("args", "")).strip_edges().split(" ", false)
			if not tokens.is_empty() and not index.is_character(tokens[0]):
				issues.append(_issue(int(cmd.get("line", node.line)), "warning", "%s is not in the cast (config/characters/)" % tokens[0]))


static func _missing_assets(script: VNEngineStoryScript, index: VNEngineProjectIndex, issues: Array[Dictionary]) -> void:
	if index.resolver._entries.is_empty():
		return
	var ctx := VNEngineAssetLintContext.new()
	ctx.resolver = index.resolver
	ctx.cast = index.cast
	var scripts: Array[VNEngineStoryScript] = [script]
	var refs: Dictionary = ctx._collect_references(scripts, index.cast)
	for kind in ["background", "cg", "music", "ambient", "sfx", "movie"]:
		if not index.resolver._entries.has(kind):
			continue
		for ref in refs.get(kind, []):
			if not index.resolver.exists(kind, ref["name"]):
				issues.append(_issue(ref["line"], "error", "%s %s does not exist in the %s folder" % [kind, ref["name"], kind]))
	if index.sprite_entry == null:
		return
	for ref in refs.get("character", []):
		if not index.is_character(ref["char_id"]):
			continue
		var look: Dictionary = index.resolver.resolve_look(ref["char_id"], ref["outfit"], ref["pose"], ref["expression"], ref["shot"])
		var missing: bool = look["face"] == ""
		if look["layered"]:
			var paths: PackedStringArray = look["paths"]
			missing = missing or paths.is_empty() or not paths[0].get_file().begins_with("body")
		if missing:
			issues.append(_issue(ref["line"], "error", "No image for %s %s/%s/%s/%s" % [ref["char_id"], ref["outfit"], ref["pose"], ref["expression"], ref["shot"]]))
