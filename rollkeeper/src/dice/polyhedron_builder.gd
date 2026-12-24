class_name PolyhedronBuilder
extends RefCounted
## Builds dice procedurally: convex hull of exact vertex sets, opposite faces add up to n+1.

static var _models: Dictionary[int, DieModel] = {}


static func model(kind: int) -> DieModel:
	var sides := DieKind.face_count(kind)
	if not _models.has(sides):
		_models[sides] = _coin() if sides == DieKind.COIN else _hull(sides)
	return _models[sides]


# --- Vertex sets -------------------------------------------------------------

static func _points(sides: int) -> PackedVector3Array:
	var phi := (1.0 + sqrt(5.0)) / 2.0
	var signs := [-1.0, 1.0]
	var points := PackedVector3Array()
	match sides:
		4:
			points = [Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)]
		6, 12:
			for x: float in signs:
				for y: float in signs:
					for z: float in signs:
						points.append(Vector3(x, y, z))
			if sides == 12:
				for s: float in signs:
					for t: float in signs:
						points.append(Vector3(0, s / phi, t * phi))
						points.append(Vector3(s / phi, t * phi, 0))
						points.append(Vector3(s * phi, 0, t / phi))
		8:
			points = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
		10:
			# Pentagonal trapezohedron; z0 makes the kite faces exactly planar.
			var z0 := (1.0 - cos(PI / 5.0)) / (1.0 + cos(PI / 5.0))
			points = [Vector3.UP, Vector3.DOWN]
			for k in 5:
				var a := k * TAU / 5.0
				points.append(Vector3(cos(a), z0, sin(a)))
				points.append(Vector3(cos(a + PI / 5.0), -z0, sin(a + PI / 5.0)))
		20:
			for s: float in signs:
				for t: float in signs:
					points.append(Vector3(0, s, t * phi))
					points.append(Vector3(s, t * phi, 0))
					points.append(Vector3(s * phi, 0, t))
	var longest := 0.0
	for point in points:
		longest = maxf(longest, point.length())
	for i in points.size():
		points[i] /= longest
	return points


# --- Hull --------------------------------------------------------------------

static func _hull(sides: int) -> DieModel:
	var result := DieModel.new()
	result.sides = sides
	result.vertices = _points(sides)
	var points := result.vertices
	var normals: Array[Vector3] = []
	for i in points.size():
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				var normal := (points[j] - points[i]).cross(points[k] - points[i])
				if normal.length() < 1e-5:
					continue
				normal = normal.normalized()
				var distance := normal.dot(points[i])
				if distance < 0.0:
					normal = -normal
					distance = -distance
				# The centre is inside, so a face plane has every point on or below it.
				var outside := false
				for point in points:
					if normal.dot(point) > distance + 1e-3:
						outside = true
						break
				if outside or normals.any(func(other: Vector3) -> bool: return other.dot(normal) > 0.9999):
					continue
				normals.append(normal)
				result.faces.append(_face(points, normal, distance))
	_assign_labels(result)
	_layout(result)
	return result


static func _face(points: PackedVector3Array, normal: Vector3, distance: float) -> DieModel.Face:
	var face := DieModel.Face.new()
	face.normal = normal
	var ids: Array[int] = []
	for i in points.size():
		if absf(normal.dot(points[i]) - distance) < 1e-3:
			ids.append(i)
			face.center += points[i]
	face.center /= ids.size()
	var u := (points[ids[0]] - face.center).normalized()
	var v := normal.cross(u)
	var angle := func(id: int) -> float:
		var offset := points[id] - face.center
		return atan2(offset.dot(v), offset.dot(u))
	ids.sort_custom(func(a: int, b: int) -> bool: return angle.call(a) < angle.call(b))
	face.vertex_ids = PackedInt32Array(ids)
	return face


static func _assign_labels(result: DieModel) -> void:
	result.label_count = result.faces.size()
	# A fixed order keeps the numbering the same on every launch.
	result.faces.sort_custom(func(a: DieModel.Face, b: DieModel.Face) -> bool:
		if absf(a.normal.y - b.normal.y) > 1e-3:
			return a.normal.y > b.normal.y
		if absf(a.normal.x - b.normal.x) > 1e-3:
			return a.normal.x > b.normal.x
		return a.normal.z > b.normal.z)
	if result.is_tetra():
		for i in result.faces.size():
			result.faces[i].label = i
		return
	var next := 0
	for face in result.faces:
		if face.label >= 0:
			continue
		for other in result.faces:
			if other.label < 0 and other.normal.dot(face.normal) < -0.999:
				# Alternating sides spreads high and low numbers over the die.
				face.label = next if next % 2 == 0 else result.label_count - 1 - next
				other.label = result.label_count - 1 - face.label
				next += 1
				break


# --- Coin --------------------------------------------------------------------

static func _coin() -> DieModel:
	const SEGMENTS := 40
	const HALF := 0.1
	var result := DieModel.new()
	result.sides = DieKind.COIN
	result.label_count = 2
	var heads := DieModel.Face.new()
	var tails := DieModel.Face.new()
	for i in SEGMENTS:
		var angle := i * TAU / SEGMENTS
		result.vertices.append(Vector3(cos(angle), HALF, sin(angle)))
		result.vertices.append(Vector3(cos(angle), -HALF, sin(angle)))
		heads.vertex_ids.append((SEGMENTS - 1 - i) * 2)
		tails.vertex_ids.append(i * 2 + 1)
		var rim := DieModel.Face.new()
		var next := (i + 1) % SEGMENTS
		rim.vertex_ids = PackedInt32Array([i * 2, next * 2, next * 2 + 1, i * 2 + 1])
		rim.normal = Vector3(cos(angle + PI / SEGMENTS), 0, sin(angle + PI / SEGMENTS))
		rim.center = rim.normal * cos(PI / SEGMENTS)
		result.faces.append(rim)
	heads.normal = Vector3.UP
	heads.center = Vector3.UP * HALF
	heads.label = 0
	tails.normal = Vector3.DOWN
	tails.center = Vector3.DOWN * HALF
	tails.label = 1
	result.faces.append(heads)
	result.faces.append(tails)
	_layout(result)
	return result


# --- Texture tiles -----------------------------------------------------------

## Projects each face into its own square tile. Numbers point to a corner, as on real dice;
## on the d6 and the coin to an edge, on the d10 to the sharp tip.
static func _layout(result: DieModel) -> void:
	var largest := 0.0
	for face in result.faces:
		if face.label >= 0:
			for id in face.vertex_ids:
				largest = maxf(largest, (result.vertices[id] - face.center).length())
	for face in result.faces:
		if face.label < 0:
			continue
		var first := result.vertices[face.vertex_ids[0]] - face.center
		face.up = first
		if result.sides == 6:
			face.up = first + result.vertices[face.vertex_ids[1]] - face.center
		elif result.sides == DieKind.COIN:
			face.up = Vector3.FORWARD
		elif result.sides == 10:
			for id in face.vertex_ids:
				if absf(result.vertices[id].y) > 0.99:
					face.up = result.vertices[id] - face.center
		face.up = face.up.normalized()
		var right := face.up.cross(face.normal)
		for id in face.vertex_ids:
			var offset := (result.vertices[id] - face.center) * 0.47 / largest
			face.tile.append(Vector2(0.5 + offset.dot(right), 0.5 - offset.dot(face.up)))


# --- Mesh --------------------------------------------------------------------

## Mesh with rounded edges: faces are slightly inset and joined by strips whose normals blend from
## face to face. Godot's front faces are clockwise, the model is counter-clockwise.
static func mesh(die: DieModel, radius: float, bevel := 0.07) -> ArrayMesh:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var grid := float(die.grid_size())
	var blank := Vector2((die.label_count % die.grid_size() + 0.5) / grid, (die.label_count / die.grid_size() + 0.5) / grid)
	var inner := {} # "face:vertex" -> position
	var edges := {} # "a:b" -> face index
	var corners := {} # vertex -> face indices

	for f in die.faces.size():
		var face := die.faces[f]
		var base := positions.size()
		var count := face.vertex_ids.size()
		var inset := bevel if face.label >= 0 or die.sides != DieKind.COIN else 0.0
		if die.sides == DieKind.COIN:
			inset *= 0.5
		for k in count:
			var id := face.vertex_ids[k]
			var point := face.center + (die.vertices[id] - face.center) * (1.0 - inset)
			inner[Vector2i(f, id)] = point
			positions.append(point * radius)
			normals.append(face.normal)
			if face.label >= 0:
				var tile := Vector2(0.5, 0.5) + (face.tile[k] - Vector2(0.5, 0.5)) * (1.0 - inset)
				uvs.append((Vector2(face.label % die.grid_size(), face.label / die.grid_size()) + tile) / grid)
			else:
				uvs.append(blank)
			edges[Vector2i(id, face.vertex_ids[(k + 1) % count])] = f
			if not corners.has(id):
				corners[id] = []
			corners[id].append(f)
		for k in range(1, count - 1):
			indices.append_array([base, base + k + 1, base + k])

	var strip := func(polygon: Array) -> void:
		var base := positions.size()
		var outward := Vector3.ZERO
		for item: Array in polygon:
			positions.append(item[0] * radius)
			normals.append(die.faces[item[1]].normal)
			uvs.append(blank)
			outward += die.faces[item[1]].normal
		for k in range(1, polygon.size() - 1):
			var a: Vector3 = positions[base]
			var side := (positions[base + k] - a).cross(positions[base + k + 1] - a)
			if side.dot(outward) > 0.0:
				indices.append_array([base, base + k + 1, base + k])
			else:
				indices.append_array([base, base + k, base + k + 1])

	for edge: Vector2i in edges:
		var other := Vector2i(edge.y, edge.x)
		if edge.x < edge.y and edges.has(other):
			var f: int = edges[edge]
			var g: int = edges[other]
			strip.call([[inner[Vector2i(f, edge.x)], f], [inner[Vector2i(f, edge.y)], f], [inner[Vector2i(g, edge.y)], g], [inner[Vector2i(g, edge.x)], g]])
	for id: int in corners:
		var outward := die.vertices[id].normalized()
		var u := outward.cross(Vector3(0.31, 0.77, 0.55)).normalized()
		var v := outward.cross(u)
		var around: Array = corners[id]
		around.sort_custom(func(a: int, b: int) -> bool:
			var pa: Vector3 = inner[Vector2i(a, id)]
			var pb: Vector3 = inner[Vector2i(b, id)]
			return atan2(pa.dot(v), pa.dot(u)) < atan2(pb.dot(v), pb.dot(u)))
		strip.call(around.map(func(f: int) -> Array: return [inner[Vector2i(f, id)], f]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


static func shape(die: DieModel, radius: float) -> ConvexPolygonShape3D:
	var result := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for vertex in die.vertices:
		points.append(vertex * radius)
	result.points = points
	result.margin = 0.01
	return result
