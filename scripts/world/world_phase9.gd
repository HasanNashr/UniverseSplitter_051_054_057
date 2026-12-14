extends "res://scripts/world/world_proof.gd"
## Phase 9 entry scene: the complete eight-region world.
##
## Same controller/view/HUD wiring as the Phase 4 proof, now driven by the
## whole legacy contract (33 NPCs, 20 signs, 4 chests, 14 portals, 4 gates,
## 24 enemies, 9 trainers, the crate plate, three puzzles and the side quest).
## The browser QA bridge (`window.__vvCmd`) stays available in the Web build.
##
## Port ke Rust (gdext): VvWorldPhase9 memegang kontrak fase (nomor fase,
## jumlah region, parent script). Scene tetap Node lewat world_proof; shim
## membaca kontrak lewat _phase9_contract() dengan fallback GDScript asli.

var _rust_phase9: Object = null


func _ensure_rust_phase9() -> void:
	if _rust_phase9 != null:
		return
	if ClassDB.class_exists("VvWorldPhase9"):
		_rust_phase9 = ClassDB.class_call_static("VvWorldPhase9", "create")


func _phase9_contract() -> Dictionary:
	_ensure_rust_phase9()
	if _rust_phase9 != null:
		return _rust_phase9.call("contract")
	return _gd_phase9_contract()


func _gd_phase9_contract() -> Dictionary:
	return {"phase": 9, "regions": 8, "extends": "world_proof"}
