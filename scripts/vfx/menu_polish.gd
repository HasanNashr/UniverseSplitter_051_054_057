class_name MenuPolish
extends Control
## Crystal facet frame + animated focus glow for any Vector Flow Control.
##
## Usage: add as a sibling of the widget you want to decorate, set
## target_path (or call bind()), and toggle focused. Draws only a border
## quad, so it costs one draw call per focused element.

const SHADER := preload("res://assets/shaders/hd2d_ui_focus.gdshader")

@export var target_path: NodePath
@export var accent := Color(0.22, 0.80, 0.74)
@export var gold := Color(0.85, 0.70, 0.45)
@export var focused := true:
	set(value):
		focused = value
		if _material != null:
			_material.set_shader_parameter("focus", 1.0 if focused else 0.35)
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if _material != null:
			_material.set_shader_parameter("reduced_motion", reduced_motion)

## The frame sits slightly outside the target so its border never covers the
## widget's own text at the edges.
@export var frame_margin := 3.0

var _frame: ColorRect
var _material: ShaderMaterial
var _target: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("accent", accent)
	_material.set_shader_parameter("gold", gold)
	_material.set_shader_parameter("focus", 1.0 if focused else 0.35)
	_material.set_shader_parameter("reduced_motion", reduced_motion)
	_material.set_shader_parameter("line_width", 0.03)
	_frame = ColorRect.new()
	_frame.name = "FacetFrame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.material = _material
	add_child(_frame)
	if not target_path.is_empty():
		var node := get_node_or_null(target_path)
		if node is Control:
			bind(node)
	set_process(true)


func bind(target: Control) -> void:
	_target = target
	_sync()


func set_focused(value: bool) -> void:
	focused = value


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	if _target == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		return
	if not is_inside_tree():
		return
	var rect := Rect2(_target.global_position, _target.size)
	# Relative to the parent's origin: using our own transform here would feed
	# back into the next frame and drift the frame to zero.
	var parent_item := get_parent() as CanvasItem
	var parent_xform := parent_item.get_global_transform() if parent_item != null else Transform2D.IDENTITY
	var outset := Vector2(frame_margin, frame_margin)
	position = parent_xform.affine_inverse() * (rect.position - outset)
	size = rect.size + outset * 2.0
	_frame.position = Vector2.ZERO
	_frame.size = size
