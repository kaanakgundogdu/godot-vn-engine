@tool
class_name VNEngineMissingSpriteRule
extends VNEngineAssetLintRule


func title() -> String:
	return "11. Missing sprites"


func run(ctx: VNEngineAssetLintContext) -> void:
	for ref in ctx.refs.get("character", []):
		var look: Dictionary = ctx.resolver.resolve_look(ref["char_id"], ref["outfit"], ref["pose"], ref["expression"], ref["shot"])
		if look["layered"]:
			var paths: PackedStringArray = look["paths"]
			if look["face"] == "" or paths.is_empty() or not paths[0].get_file().begins_with("body"):
				ctx.error("`%s` (layered character) has no body or face layer for %s/%s/%s, referenced by %s line %d" % [ref["char_id"], ref["pose"], ref["expression"], ref["shot"], ref["source"], ref["line"]])
		elif look["face"] == "":
			var suffix: String = "%s_%s_%s_%s_%s.png" % [ref["char_id"], ref["outfit"], ref["pose"], ref["expression"], ref["shot"]]
			ctx.error("`%s` (character) is referenced by %s line %d but does not exist on disk" % [suffix, ref["source"], ref["line"]])
