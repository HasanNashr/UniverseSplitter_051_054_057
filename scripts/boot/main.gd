extends Node
## Entry scene: hands the root over to the App autoload.


func _ready() -> void:
	App.mount(self)
