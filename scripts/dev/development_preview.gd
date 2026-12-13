class_name DevelopmentPreview
extends RefCounted
## Shared switch for reversible candidate-art previews.
##
## Candidates are the normal presentation in editor and qa_bridge runs, so
## finished development work is visible on a plain F5 without extra flags.
## Headless runs and production exports keep the approved resources, and
## --legacy-art (or VV_LEGACY_ART=1) restores them explicitly.
##
## See AGENTS.md, "Visibilitas fitur pengembangan".


static func candidates_enabled() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if legacy_requested():
		return false
	return OS.has_feature("editor") or OS.has_feature("qa_bridge")


static func legacy_requested() -> bool:
	if OS.get_environment("VV_LEGACY_ART") == "1":
		return true
	for arg in OS.get_cmdline_user_args():
		if arg == "--legacy-art":
			return true
	return false
