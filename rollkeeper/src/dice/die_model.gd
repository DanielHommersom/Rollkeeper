class_name DieModel
extends RefCounted
## Geometry of one kind of die at unit scale (largest radius 1), independent of rendering.


class Face:
	var vertex_ids := PackedInt32Array() ## Counter-clockwise seen from outside.
	var normal := Vector3.ZERO
	var center := Vector3.ZERO
	var label := -1 ## Face index, or -1 for the rim of the coin.
	var up := Vector3.ZERO ## Direction in the face that the top of the number points to.
	var tile := PackedVector2Array() ## Polygon in its texture tile, 0..1 with y down.


var sides := 6
var vertices := PackedVector3Array()
var faces: Array[Face] = []
var label_count := 0


func is_tetra() -> bool:
	return sides == 4


## One extra tile at the end stays blank: rim and bevels.
func grid_size() -> int:
	return ceili(sqrt(label_count + 1.0))


func face_by_label(label: int) -> Face:
	for face in faces:
		if face.label == label:
			return face
	return null


## Reads the die: {face, flatness, height}. A d4 shows its result at the top corner.
## Flatness is 1 when the die lies perfectly flat.
func read(basis: Basis) -> Dictionary:
	if is_tetra():
		var best_vertex := 0
		var flatness := -1.0
		for i in vertices.size():
			if (basis * vertices[i]).y > (basis * vertices[best_vertex]).y:
				best_vertex = i
		for face in faces:
			flatness = maxf(flatness, -(basis * face.normal).y)
		return {"face": best_vertex, "flatness": flatness}
	var best: Face = null
	var best_y := -2.0
	for face in faces:
		if face.label >= 0 and (basis * face.normal).y > best_y:
			best_y = (basis * face.normal).y
			best = face
	return {"face": best.label, "flatness": best_y}


## Distance from the centre to the face it lies on.
func inradius() -> float:
	return absf(faces[0].normal.dot(faces[0].center)) if sides != DieKind.COIN else absf(face_by_label(0).center.y)


## Orientation in which the die shows `label`, with its number readable from the front (+z is towards the player).
func basis_for(label: int, yaw := 0.0) -> Basis:
	var top := vertices[label].normalized() if is_tetra() else face_by_label(label).normal
	var toward := face_by_label(label).up if not is_tetra() else (vertices[(label + 1) % 4] - top * vertices[(label + 1) % 4].dot(top)).normalized()
	var source := Basis(toward.cross(top).normalized(), top, -toward)
	return Basis(Vector3.UP, yaw) * source.inverse()
