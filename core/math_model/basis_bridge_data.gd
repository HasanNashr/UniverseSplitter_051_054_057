extends Resource
## Authored data for the Bab 4 basis bridge puzzle (Jembatan Vektor).
##
## Edit this resource in the inspector (resources/math/basis_bridge.tres):
## the four vectors A-D, the target t, the tolerance and the water tiles the
## bridge covers. Runtime code never hardcodes the puzzle numbers.
##
## Port ke Rust (gdext): fungsi turunan memanggil VvBasisBridgeData bila
## ekstensi dimuat; field @export tetap hidup di resource ini.

@export_group("Vectors")
## Column 1 of the candidate matrix B = [a b]. A and B are parallel.
@export var vector_a := Vector2(1, 2)
@export var vector_b := Vector2(2, 4)
## Column 2 candidate: C and D are independent, so [C D] is a basis.
@export var vector_c := Vector2(1, 1)
@export var vector_d := Vector2(1, -1)
## Target vector t written in the chosen basis.
@export var target := Vector2(4, 2)

@export_group("Rules")
## |det B| below this counts as a dependent pair (Bab 4 span rule).
@export var epsilon := 1e-6
## Per-component tolerance when checking the typed coordinates.
@export var coordinate_tolerance := 1e-6
## Coins granted the first time the bridge opens.
@export var reward_coins := 20

@export_group("Placement")
## Region that owns the bridge (Hutan Titik = 1).
@export var map_index := 1
## Water tiles the finished bridge covers, in map tiles: x, y, w, h.
@export var bridge_rect := Rect2i(65, 44, 1, 4)
## Marker metadata id read back from the region scene (`entity_kind=puzzles`).
@export var marker_id := "puzzle:basis-bridge"
## Board position in map pixels when the region marker is missing.
@export var board_fallback := Vector2(1032.0, 728.0)


## The four candidates in A-D order (index 0 = A ... 3 = D).
func vectors() -> Array[Vector2]:
	if ClassDB.class_exists("VvBasisBridgeData"):
		var out: Array[Vector2] = []
		out.assign(ClassDB.class_call_static(
			"VvBasisBridgeData", "vectors", vector_a, vector_b, vector_c, vector_d
		))
		return out
	return _gd_vectors()


static func letters() -> Array[String]:
	if ClassDB.class_exists("VvBasisBridgeData"):
		var out: Array[String] = []
		out.assign(ClassDB.class_call_static("VvBasisBridgeData", "letters"))
		return out
	return _gd_letters()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_vectors() -> Array[Vector2]:
	return [vector_a, vector_b, vector_c, vector_d]


static func _gd_letters() -> Array[String]:
	return ["A", "B", "C", "D"]
