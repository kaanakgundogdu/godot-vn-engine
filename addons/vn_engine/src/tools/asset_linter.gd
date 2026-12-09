@tool
class_name VNEngineAssetLinter
extends EditorScript


const CONTENT_ROOT := "res://addons/vn_engine/sample_game/"
const REPORT_PATH := "res://vn_engine_reports/asset_lint_report.md"


func _run() -> void:
	run(CONTENT_ROOT)


static func run(content_root: String) -> String:
	VNEnginePaths.set_content_root(content_root)
	var ctx := VNEngineAssetLintContext.new()
	if not ctx.setup():
		return ""

	var rules: Array[VNEngineAssetLintRule] = [
		VNEngineNamingConventionRule.new(),
		VNEngineOrphanAssetRule.new(),
		VNEngineMissingAssetRule.new(),
		VNEngineCgBackgroundMixupRule.new(),
		VNEngineSpriteMatrixGapRule.new(),
		VNEngineUnmatchedVoiceRule.new(),
		VNEngineCgChapterFolderRule.new(),
		VNEngineManifestReferenceRule.new(),
		VNEngineDuplicateIdRule.new(),
		VNEngineUnknownCommandRule.new(),
		VNEngineMissingSpriteRule.new(),
		VNEngineUnknownSpeakerRule.new(),
		VNEngineTranslationRule.new(),
		VNEngineFaceFramesRule.new(),
	]

	var sections: Array[String] = []
	for rule in rules:
		ctx.reset_section()
		rule.run(ctx)
		sections.append(ctx.build_section(rule.title()))

	return _write_report(sections, ctx.scenario_paths.size(), content_root)


static func _write_report(sections: Array[String], scenario_file_count: int, content_root: String) -> String:
	var body := "# Asset Lint Report (AssetLinter)\n\n"
	body += "Game: %s\n\n" % content_root
	body += "Generated: %s\n\n" % Time.get_datetime_string_from_system()
	body += "Scanned scenario files: %d.\n\n" % scenario_file_count

	var full_body := ""
	for section_text in sections:
		full_body += section_text

	var error_count: int = full_body.count("[ERROR]")
	var warning_count: int = full_body.count("[WARNING]")

	body += "**Summary:** %d ERROR, %d WARNING.\n\n" % [error_count, warning_count]
	body += "---\n\n"
	body += full_body
	body += "---\n"

	var path: String = REPORT_PATH
	var report_dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(report_dir):
		DirAccess.make_dir_recursive_absolute(report_dir)

	var report_file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if report_file == null:
		VNEngineLog.error("AssetLinter", "Could not write report: %s (error code %d)" % [path, FileAccess.get_open_error()])
		return ""
	report_file.store_string(body)
	report_file.close()

	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()

	VNEngineLog.info("AssetLinter", "Report written: %s" % path)
	VNEngineLog.info("AssetLinter", "Summary: %d ERROR, %d WARNING" % [error_count, warning_count])
	return path
