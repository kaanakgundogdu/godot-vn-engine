extends RefCounted
class_name VNEngineScenarioLinter


const _SET_VAR_OPS := ["=", "+=", "-=", "*=", "/="]
const _FLOW_STOP_COMMANDS := ["jump", "call", "return", "end", "goto_chapter"]


static func _is_lone_identifier(expr: String) -> bool:
	var ids: PackedStringArray = VNEngineExpressionEvaluator.collect_identifiers(expr)
	return ids.size() == 1 and expr.strip_edges().to_lower() == ids[0]


static func _is_zero_literal(value_str: String) -> bool:
	var trimmed: String = value_str.strip_edges()
	if not trimmed.is_valid_float():
		return false
	return trimmed.to_float() == 0.0


static func _lint_after_flow_stop(node: VNEngineStoryNode, script: VNEngineStoryScript) -> void:
	var stop_name: String = ""
	for cmd in node.commands:
		var cname: String = cmd.get("name", "")
		if stop_name != "" and VNEngineStoryRunner.DEFERRED_COMMANDS.has(cname):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, cmd["line"], "'@%s' never runs, it comes after '@%s' in the same node" % [cname, stop_name]))
		elif stop_name == "" and _FLOW_STOP_COMMANDS.has(cname):
			stop_name = cname


static func lint(script: VNEngineStoryScript) -> void:
	var reachable: Dictionary = {}

	for node in script.nodes:
		for choice in node.choices:
			choice.target_index = script.index_of(choice.target)
			if choice.target_index == -1:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, choice.line, "Choice target not found: '%s'" % choice.target))
			else:
				reachable[choice.target_index] = true

		if node.choices.size() > 0:
			for cmd in node.commands:
				if cmd.get("name", "") == "jump":
					script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, cmd["line"], "'@jump' is ignored when choices are present"))

		if node.animation != "":
			_lint_animation_name(node.animation, node.line, script)

		_lint_after_flow_stop(node, script)
		_lint_text(node.text, node.line, false, script)
		for choice in node.choices:
			_lint_text(choice.text, choice.line, true, script)

		for cmd in node.commands:
			_lint_command(cmd, script, reachable)

	_lint_show_before_speak(script)
	_lint_flow_choices(script)

	for i in range(1, script.nodes.size()):
		if not reachable.has(i) and script.nodes[i - 1].is_terminal:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, script.nodes[i].line, "This node is not targeted from anywhere and the previous node is terminal (unreachable)"))


static func _lint_flow_choices(script: VNEngineStoryScript) -> void:
	for node in script.nodes:
		var marked: Array[VNEngineChoiceOption] = []
		var unmarked: Array[VNEngineChoiceOption] = []
		for choice in node.choices:
			if choice.target_index == -1:
				continue
			if _has_flow(script.nodes[choice.target_index]):
				marked.append(choice)
			elif not _loops_back(script, choice.target_index, node.base_id):
				unmarked.append(choice)
		if marked.is_empty():
			continue
		for choice in unmarked:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, choice.line, "'%s' has no '@flow' but other choices here do, so it gets no box in the flowchart" % choice.target, "add '@flow \"Title\"' to '%s'" % choice.target))


static func _has_flow(node: VNEngineStoryNode) -> bool:
	for cmd in node.commands:
		if cmd.get("name", "") == "flow":
			return true
	return false


static func _loops_back(script: VNEngineStoryScript, start: int, choice_base_id: String) -> bool:
	var index: int = start
	var visited: Dictionary = {}
	while index >= 0 and index < script.nodes.size() and not visited.has(index):
		var node: VNEngineStoryNode = script.nodes[index]
		if node.base_id == choice_base_id:
			return true
		visited[index] = true
		if _has_flow(node) or not node.choices.is_empty():
			return false
		var jump_target: int = -1
		for cmd in node.commands:
			var cname: String = cmd.get("name", "")
			if cname == "jump":
				jump_target = script.index_of(cmd.get("args", ""))
				break
			if _FLOW_STOP_COMMANDS.has(cname) or cname == "jump_if" or cname == "scene":
				return false
		index = jump_target if jump_target != -1 else node.next_index
	return false


static func lint_expressions(script: VNEngineStoryScript) -> void:
	for node in script.nodes:
		for cmd in node.commands:
			if cmd.get("name", "") == "jump_if":
				var condition: String = _jump_if_condition(cmd)
				if condition != "":
					_validate_expression(condition, cmd.get("line", 0), script)
		for choice in node.choices:
			if choice.condition != "":
				_validate_expression(choice.condition, choice.line, script)
			if choice.disabled_if != "":
				_validate_expression(choice.disabled_if, choice.line, script)
			elif choice.hint != "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, choice.line, "Choice hint only shows while the choice is locked", "add 'disabled_if <condition>' before the hint"))


static func lint_flags(script: VNEngineStoryScript, flag_list: VNEngineFlagList) -> void:
	for node in script.nodes:
		for cmd in node.commands:
			var cname: String = cmd.get("name", "")
			if cname == "flag" or cname == "set_var":
				var cmd_args: String = cmd.get("args", "")
				var tokens: PackedStringArray = cmd_args.split(" ", false)
				if tokens.size() >= 1:
					_check_flag_id(tokens[0], cmd.get("line", 0), script, flag_list)
				var parts: PackedStringArray = VNEngineExpressionEvaluator.split_assignment(cmd_args)
				if not parts.is_empty() and VNEngineExpressionEvaluator.validate(parts[2]).is_empty() and not _is_lone_identifier(parts[2]):
					for id in VNEngineExpressionEvaluator.collect_identifiers(parts[2]):
						_check_flag_id(id, cmd.get("line", 0), script, flag_list)
			elif cname == "jump_if":
				var condition: String = _jump_if_condition(cmd)
				if condition != "":
					_lint_expression_flags(condition, cmd.get("line", 0), script, flag_list)

		_lint_text_vars(node.text, node.line, script, flag_list)

		for choice in node.choices:
			_lint_text_vars(choice.text, choice.line, script, flag_list)
			_lint_text_vars(choice.hint, choice.line, script, flag_list)
			if choice.condition != "":
				_lint_expression_flags(choice.condition, choice.line, script, flag_list)
			if choice.disabled_if != "":
				_lint_expression_flags(choice.disabled_if, choice.line, script, flag_list)


static func _lint_command(cmd: Dictionary, script: VNEngineStoryScript, reachable: Dictionary) -> void:
	var name: String = cmd.get("name", "")
	var args: String = cmd.get("args", "")
	var line_no: int = cmd.get("line", 0)

	if not VNEngineCommandRegistry.is_known(name):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Unknown command: '@%s'" % name, _suggest(name)))
		return

	match name:
		"jump":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump' expects a target"))
			else:
				var idx: int = script.index_of(args)
				if idx == -1:
					script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump' target not found: '%s'" % args))
				else:
					reachable[idx] = true
		"jump_if":
			_lint_jump_if(args, line_no, script, reachable)
		"call":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@call' expects a target"))
			else:
				var call_idx: int = script.index_of(args)
				if call_idx == -1:
					script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@call' target not found: '%s'" % args))
				else:
					reachable[call_idx] = true
		"return":
			pass
		"scene":
			_lint_scene(args, line_no, script)
		"set_var":
			_lint_set_var(args, line_no, script)
		"flag":
			_lint_flag(args, line_no, script)
		"goto_chapter":
			_lint_goto_chapter(args, line_no, script)
		"show":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@show' expects a character id"))
			_lint_flip(name, args, line_no, script)
		"hide", "leave":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' expects a character id" % name))
		"move":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@move' expects a character id"))
			_lint_flip(name, args, line_no, script)
		"movie":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@movie' expects a file name"))
		"sfx", "voice":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' expects an asset name" % name))
		"music", "ambient", "bgm_stop":
			_lint_fade_command(name, args, line_no, script)
		"bg":
			if args == "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@bg' expects a background name"))
		"wait":
			if args == "" or not args.is_valid_float():
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@wait' expects a valid number of seconds"))
		"choice_timer":
			var ct_tokens: PackedStringArray = args.split(" ", false)
			if ct_tokens.is_empty() or not ct_tokens[0].is_valid_float() or ct_tokens[0].to_float() <= 0.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@choice_timer' expects a valid number of seconds (>0)"))
			elif ct_tokens.size() > 1 and (not ct_tokens[1].is_valid_int() or ct_tokens[1].to_int() < 0):
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@choice_timer' default_index must be an integer >= 0: '%s'" % ct_tokens[1]))
		"animate":
			_lint_animate(args, line_no, script)
		"zoom":
			_lint_zoom(args, line_no, script)
		"weather":
			_lint_weather(args, line_no, script)
		"textfx":
			_lint_textfx(args, line_no, script)
		"tts":
			_lint_tts(args, line_no, script)
		"nvl":
			if args.strip_edges().to_lower() not in ["", "clear"]:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@nvl' only accepts 'clear': '%s'" % args))
		"adv":
			if args.strip_edges() != "":
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@adv' takes no arguments: '%s'" % args))
		"end":
			_lint_end(args, line_no, script)
		"shake":
			pass


static func _lint_flip(name: String, args: String, line_no: int, script: VNEngineStoryScript) -> void:
	for token: String in args.split(" ", false):
		if token.begins_with("flip=") and token.substr(5).to_lower() not in ["on", "off"]:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' flip must be on or off: '%s'" % [name, token.substr(5)]))


static func _lint_fade_command(name: String, args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var names: Array[String] = []
	for token: String in args.split(" ", false):
		if token.begins_with("fade="):
			var number: String = token.substr(5)
			if not number.is_valid_float() or number.to_float() < 0.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' fade must be a number >= 0: '%s'" % [name, number]))
		elif token.contains("="):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@%s' has an unknown parameter: '%s'" % [name, token]))
		else:
			names.append(token)
	if name != "bgm_stop" and names.is_empty():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' expects an asset name" % name))


static func _lint_zoom(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var tokens: PackedStringArray = args.split(" ", false)
	if tokens.is_empty():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' expects a scale or 'reset'"))
		return
	var is_reset: bool = tokens[0].to_lower() == "reset"
	if not is_reset:
		if not tokens[0].is_valid_float():
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' scale must be a number: '%s'" % tokens[0]))
			return
		if tokens[0].to_float() < 1.0:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' scale must be >= 1: '%s'" % tokens[0]))
	var i: int = 1
	while i < tokens.size():
		var token: String = tokens[i]
		if token == "at" and not is_reset:
			var ok: bool = i + 2 < tokens.size() and tokens[i + 1].is_valid_float() and tokens[i + 2].is_valid_float()
			if not ok:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' 'at' expects two numbers (x y)"))
				i += 1
				continue
			for k: int in range(1, 3):
				var value: float = tokens[i + k].to_float()
				if value < 0.0 or value > 1.0:
					script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' focus must be between 0 and 1: '%s'" % tokens[i + k]))
			i += 3
			continue
		if token.begins_with("time="):
			var number: String = token.substr(5)
			if not number.is_valid_float() or number.to_float() < 0.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' time must be a number >= 0: '%s'" % number))
		elif token.contains("="):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@zoom' has an unknown parameter: '%s'" % token))
		else:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@zoom' unexpected argument: '%s'" % token))
		i += 1


static func _lint_textfx(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var tokens: PackedStringArray = args.split(" ", false)
	if tokens.is_empty() or tokens[0].to_lower() not in ["glitch", "off"]:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@textfx' expects glitch or off"))
		return
	for i: int in range(1, tokens.size()):
		var token: String = tokens[i]
		if tokens[0].to_lower() == "glitch" and token.begins_with("strength="):
			var number: String = token.substr(9)
			if not number.is_valid_float() or number.to_float() < 0.05 or number.to_float() > 1.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@textfx' strength must be a number between 0.05 and 1: '%s'" % number))
		else:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@textfx' has an unknown parameter: '%s'" % token))


static func _lint_tts(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var text: String = args.strip_edges()
	if text.length() < 2 or not text.begins_with("\"") or not text.ends_with("\""):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@tts' expects text in quotes: @tts \"Hana slams the door.\""))
		return
	if not ProjectSettings.get_setting(VNEngineSpeech.PROJECT_SETTING, false):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@tts' is only read when Project Settings > Audio > General > Text to Speech is on"))


static func _lint_weather(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var tokens: PackedStringArray = args.split(" ", false)
	if tokens.is_empty():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' expects rain, snow, fog or stop"))
		return
	var type: String = tokens[0].to_lower()
	if type not in ["rain", "snow", "fog", "stop"]:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' unknown weather: '%s'" % tokens[0]))
		return
	for i: int in range(1, tokens.size()):
		var token: String = tokens[i]
		if token.begins_with("strength="):
			var number: String = token.substr(9)
			if not number.is_valid_float() or number.to_float() < 0.05 or number.to_float() > 1.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' strength must be a number between 0.05 and 1: '%s'" % number))
		elif token.begins_with("fade="):
			var number: String = token.substr(5)
			if not number.is_valid_float() or number.to_float() < 0.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' fade must be a number >= 0: '%s'" % number))
		elif token.begins_with("at="):
			if not VNEngineWeatherSystem.LAYERS.has(token.substr(3).to_lower()):
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' at must be behind, front or top: '%s'" % token.substr(3)))
		elif token.contains("="):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@weather' has an unknown parameter: '%s'" % token))
		else:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@weather' unexpected argument: '%s'" % token))


static func _lint_animate(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var plain: Array[String] = []
	for token in VNEngineCommand.parse_quoted_args(args):
		if token == "wait" or token.contains("="):
			continue
		plain.append(token)

	if plain.size() < 2:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@animate' expects <character> <animation>"))
		return

	for i in range(2, plain.size()):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Animation parameter must be key=value: '%s'" % plain[i]))

	_lint_animation_name(plain[1], line_no, script)


static func _lint_animation_name(anim_name: String, line_no: int, script: VNEngineStoryScript) -> void:
	if VNEnginePaths.content_root() == "" or VNEngineAnimationRegistry.has_animation(anim_name):
		return
	script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Unknown animation: '%s'" % anim_name, _suggest_animation(anim_name)))


static func _suggest_animation(anim_name: String) -> String:
	for known in VNEngineAnimationRegistry.known_names():
		if anim_name.begins_with(known) or known.begins_with(anim_name):
			return "suggestion: '%s'" % known
	return ""


static func _lint_jump_if(args: String, line_no: int, script: VNEngineStoryScript, reachable: Dictionary) -> void:
	if not args.contains("->"):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump_if' expects '<condition> -> <target>'"))
		return

	var parts: PackedStringArray = args.split("->", true, 1)
	var condition: String = parts[0].strip_edges()
	var target: String = parts[1].strip_edges()

	if condition == "":
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump_if' has an empty expression"))

	if target == "":
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump_if' expects a target"))
		return

	var idx: int = script.index_of(target)
	if idx == -1:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@jump_if' target not found: '%s'" % target))
	else:
		reachable[idx] = true


static func _lint_scene(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	if args == "":
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@scene' expects a file path"))
		return

	var tokens: PackedStringArray = args.split(" ", false)
	var file_arg: String = tokens[0]
	if file_arg.begins_with("res://") and not ResourceLoader.exists(file_arg):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Scene file not found: '%s'" % file_arg))


static func _lint_set_var(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	_lint_assignment("set_var", "variable", args, line_no, script)


static func _lint_flag(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	_lint_assignment("flag", "flag", args, line_no, script)


static func _lint_assignment(command: String, noun: String, args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var parts: PackedStringArray = VNEngineExpressionEvaluator.split_assignment(args)
	if parts.is_empty():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' expects <name> <op> <value>" % command))
		return

	var target: String = parts[0]
	var op: String = parts[1]
	var value_str: String = parts[2]

	if not target.is_valid_identifier():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Invalid %s name: '%s'" % [noun, target]))

	if not _SET_VAR_OPS.has(op):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "Unknown operator: '%s'" % op))
	elif op == "/=" and _is_zero_literal(value_str):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Division by zero, the operation will not run"))

	_validate_expression(value_str, line_no, script, true)
	if VNEngineExpressionEvaluator.has_zero_divisor(value_str):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Division by zero, the result will be 0"))


static func _lint_goto_chapter(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var words := _lint_transition_options("goto_chapter", args, line_no, script)
	if words.is_empty():
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@goto_chapter' expects a chapter id"))
	elif words.size() > 1:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@goto_chapter' expects a single chapter id: '%s'" % " ".join(words)))


static func _lint_end(args: String, line_no: int, script: VNEngineStoryScript) -> void:
	var words := _lint_transition_options("end", args, line_no, script)
	if words.size() > 1:
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@end' expects a single ending id: '%s'" % " ".join(words)))


static func _lint_transition_options(name: String, args: String, line_no: int, script: VNEngineStoryScript) -> PackedStringArray:
	var words := PackedStringArray()
	for token: String in args.split(" ", false):
		if token.begins_with("transition="):
			var kind: String = token.substr(11)
			if kind not in VNEngineScreenFader.KINDS:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' unknown transition: '%s'" % [name, kind]))
		elif token.begins_with("time="):
			var number: String = token.substr(5)
			if not number.is_valid_float() or number.to_float() < 0.0:
				script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'@%s' time must be a number >= 0: '%s'" % [name, number]))
		elif token.contains("="):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "'@%s' has an unknown parameter: '%s'" % [name, token]))
		else:
			words.append(token)
	return words


static func _lint_show_before_speak(script: VNEngineStoryScript) -> void:
	var shown: Dictionary = {}
	var warned: Dictionary = {}

	for node in script.nodes:
		for cmd in node.commands:
			if not cmd.get("after_line", false):
				_track_shown(cmd, shown)

		if node.speaker_id != "" and node.speaker_id != "narrator" and not shown.has(node.speaker_id) and not warned.has(node.speaker_id):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.INFO, node.line, "'%s' speaks with no sprite on screen" % node.speaker_id))
			warned[node.speaker_id] = true

		for cmd in node.commands:
			if cmd.get("after_line", false):
				_track_shown(cmd, shown)


static func _track_shown(cmd: Dictionary, shown: Dictionary) -> void:
	var cname: String = cmd.get("name", "")
	var cargs: String = cmd.get("args", "")
	var tokens: PackedStringArray = cargs.split(" ", false)
	if tokens.is_empty():
		return
	if cname == "show":
		shown[tokens[0].to_lower()] = true
	elif cname == "hide" or cname == "leave":
		shown.erase(tokens[0].to_lower())


static func _suggest(name: String) -> String:
	for known in VNEngineCommandRegistry.known_names():
		if name.begins_with(known) or known.begins_with(name):
			return "suggestion: '@%s'" % known
	return ""


static func _jump_if_condition(cmd: Dictionary) -> String:
	if cmd.has("cond"):
		return String(cmd["cond"])
	return _extract_jump_if_condition(cmd.get("args", ""))


static func _extract_jump_if_condition(args: String) -> String:
	if not args.contains("->"):
		return ""
	return args.split("->", true, 1)[0].strip_edges()


static func _lint_text(text: String, line_no: int, is_choice: bool, script: VNEngineStoryScript) -> void:
	if text == "":
		return
	for msg in VNEngineTextMarkup.validate(text):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, msg))
	for name in VNEngineTextMarkup.unknown_tags(text):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Unknown text tag '[%s]', it shows as plain text" % name, "check the spelling, or write [lb] and [rb] for literal brackets"))
	if is_choice:
		var parsed: Dictionary = VNEngineTextMarkup.parse(text)
		if not parsed["events"].is_empty() or parsed["no_wait"]:
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Text tags are ignored in choices"))


static func _lint_text_vars(text: String, line_no: int, script: VNEngineStoryScript, flag_list: VNEngineFlagList) -> void:
	for id in VNEngineTextMarkup.collect_vars(text):
		if not flag_list.has_flag(id):
			script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "Undefined flag: '%s'" % id.to_lower(), _suggest_flag(id, flag_list)))


static func _validate_expression(expr: String, line_no: int, script: VNEngineStoryScript, allow_rand: bool = false) -> void:
	for msg in VNEngineExpressionEvaluator.validate(expr):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, msg))
	if not allow_rand and VNEngineExpressionEvaluator.uses_rand(expr):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, "'rand' cannot be used in a condition, store it first with '@set_var roll = rand(...)' and compare the variable"))


static func _check_flag_id(id: String, line_no: int, script: VNEngineStoryScript, flag_list: VNEngineFlagList) -> void:
	if id == "":
		return
	if not flag_list.has_flag(id):
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.WARNING, line_no, "Undefined flag: '%s'" % id.to_lower(), _suggest_flag(id, flag_list)))


static func _lint_expression_flags(expr: String, line_no: int, script: VNEngineStoryScript, flag_list: VNEngineFlagList) -> void:
	for id in VNEngineExpressionEvaluator.collect_identifiers(expr):
		_check_flag_id(id, line_no, script, flag_list)

	var base_errors: PackedStringArray = VNEngineExpressionEvaluator.validate(expr)
	for msg in VNEngineExpressionEvaluator.validate(expr, flag_list):
		if base_errors.has(msg):
			continue
		script.diagnostics.append(VNEngineParseDiagnostic.new(VNEngineParseDiagnostic.Severity.ERROR, line_no, msg))


static func _suggest_flag(id: String, flag_list: VNEngineFlagList) -> String:
	var lowered: String = id.to_lower()
	for known in flag_list.ids():
		if lowered.begins_with(known) or known.begins_with(lowered):
			return "similar flag: '%s'" % known
	return ""
