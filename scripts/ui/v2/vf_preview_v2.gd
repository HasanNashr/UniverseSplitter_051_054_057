extends Control
## Isolated editor preview of the Vector Flow V2 static composition.
##
## Open VectorFlowPreviewV2.tscn in the Godot editor (or run it) to inspect and
## edit the layout with representative data. It intentionally never
## instantiates VfData or RpgSession, so it cannot read or change real player
## state - the party page is filled through its `show_sample()` path.
##
## Port ke Rust (gdext): VvVfPreviewV2 memegang keputusan murni (target preview);
## node Party/Navigation tetap di sini. Bila ekstensi tidak dimuat, _ready jatuh
## ke implementasi GDScript asli (_gd_ready).

@onready var _party: VfPartyV2 = get_node_or_null("Party") as VfPartyV2
@onready var _nav: VfNavigationV2 = get_node_or_null("Navigation") as VfNavigationV2


func _ready() -> void:
	if not ClassDB.class_exists("VvVfPreviewV2"):
		_gd_ready()
		return
	var state: Dictionary = ClassDB.class_call_static("VvVfPreviewV2", "preview_state", _party != null, _nav != null)
	if bool(state["party_sample"]) and _party != null:
		_party.show_sample()
	if bool(state["nav_active"]) and _nav != null:
		_nav.set_active(str(state["nav_page"]))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_ready() -> void:
	if _party != null:
		_party.show_sample()
	if _nav != null:
		_nav.set_active("party")
