class_name VNEngineCmdUnwear
extends VNEngineCommand

func command_name() -> String:
	return "unwear"

func apply(args: String, ctx: VNEngineCommandContext) -> void:
	VNEngineCmdWear.change(args, ctx, false)
