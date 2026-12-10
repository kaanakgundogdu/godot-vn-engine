@tool
class_name VNEngineSpriteMatrixGapRule
extends VNEngineAssetLintRule


func title() -> String:
	return "5. Sprite matrix gaps"


func run(ctx: VNEngineAssetLintContext) -> void:
	if ctx.cast == null:
		ctx.info("characters.tres could not be loaded, rule skipped")
		return

	var map_entry: VNEngineAssetMapEntry = null
	for item in ctx.asset_map.entries:
		if item != null and item.kind == "character":
			map_entry = item

	var notes: PackedStringArray = []
	for entry in ctx.cast.characters:
		if entry == null or entry.is_narrator:
			continue
		if entry.default_outfit == "" and entry.default_pose == "" and entry.default_shot == "":
			continue

		var catalog := VNEngineSpriteCatalog.scan(map_entry, entry.id)
		for gap in catalog.gaps(entry):
			if gap["level"] == "warn":
				ctx.warn(gap["text"])
			elif catalog.layered:
				notes.append(gap["text"])

	if not notes.is_empty():
		ctx.info("; ".join(notes))
