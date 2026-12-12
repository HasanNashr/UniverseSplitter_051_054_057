extends Control
## Isolated editor preview of the Vector Flow V2 static composition.
##
## Open VectorFlowPreviewV2.tscn in the Godot editor (or run it) to inspect and
## edit the layout with representative data. It intentionally never
## instantiates VfData or RpgSession, so it cannot read or change real player
## state - the party page is filled through its `show_sample()` path.

@onready var _party: VfPartyV2 = get_node_or_null("Party") as VfPartyV2
@onready var _nav: VfNavigationV2 = get_node_or_null("Navigation") as VfNavigationV2


func _ready() -> void:
	if _party != null:
		_party.show_sample()
	if _nav != null:
		_nav.set_active("party")
