class_name DiceTable
extends Node3D
## The 3D table: throws dice, waits until they lie still and reads the top faces.
## The physics simulation decides the outcome; only the throw itself is random (SecureRandom).
## Units: y is up, the top of the screen is -z.

signal settled

const CAMERA_HEIGHT := 18.0
const FOV := 38.0
const CEILING := 9.0
const STILL_TICKS := 12
const MAX_NUDGES := 1
const TIME_LIMIT := 15.0
## Shaking longer than this no longer moves the dice, so every roll ends.
const STIR_LIMIT := 8.0
const STIR_SPEED := 20.0

var dice: Dictionary[String, DieBody] = {}
var region := Rect2(-2.5, -4, 5, 7)
var camera := Camera3D.new()

var _walls: Array[CollisionShape3D] = []
var _floor := MeshInstance3D.new()
var _floor_material := StandardMaterial3D.new()
var _sun := DirectionalLight3D.new()
var _skin: DiceSkin
var _pips := true
var _font: Font
var _accent := Color.GOLD
var _waiting := false
var _elapsed := 0.0
var _radius := 0.6
var _stirring := false
var _stir_time := 0.0
var _push := Vector3.ZERO


func _init() -> void:
	camera.fov = FOV
	camera.near = 1.0
	camera.far = 40.0
	camera.position = Vector3(0, CAMERA_HEIGHT, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	add_child(camera)

	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	_floor.mesh = plane
	_floor.material_override = _floor_material
	_floor_material.metallic_specular = 0.15
	_floor_material.uv1_scale = Vector3(7, 7, 7)
	add_child(_floor)

	_sun.rotation_degrees = Vector3(-64, 205, 0)
	_sun.light_energy = 0.62
	_sun.light_color = Color("fff3de")
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.6
	_sun.shadow_opacity = 0.75
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 26.0
	add_child(_sun)

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("fff8ec")
	sky_material.sky_horizon_color = Color("b9a98a")
	sky_material.ground_horizon_color = Color("57503f")
	sky_material.ground_bottom_color = Color("26231d")
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_energy = 0.42
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var room := StaticBody3D.new()
	room.collision_layer = 1
	room.collision_mask = 0
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.35
	physics.friction = 0.7
	room.physics_material_override = physics
	for i in 6:
		var wall := CollisionShape3D.new()
		wall.shape = WorldBoundaryShape3D.new()
		_walls.append(wall)
		room.add_child(wall)
	add_child(room)
	_place_walls()


# --- Layout and looks --------------------------------------------------------

## Matches the walls to the part of the screen that is not covered by the interface.
func set_visible_area(screen: Vector2, top: float, bottom: float) -> void:
	var half_height := CAMERA_HEIGHT * tan(deg_to_rad(FOV / 2.0))
	var scale_factor := half_height * 2.0 / screen.y
	var half_width := screen.x * scale_factor / 2.0
	const MARGIN := 0.12
	# Dice have height; seen from above, the edge of the table lies a bit closer to the middle.
	var shrink := 1.0 - 0.6 / CAMERA_HEIGHT
	var top_z := (-half_height + top * scale_factor) * shrink + MARGIN
	var bottom_z := (half_height - bottom * scale_factor) * shrink - MARGIN
	var next := Rect2(-half_width * shrink + MARGIN, top_z, (half_width * shrink - MARGIN) * 2.0, maxf(2.5, bottom_z - top_z))
	if not next.is_equal_approx(region):
		region = next
		_place_walls()


func _place_walls() -> void:
	var planes: Array[Plane] = [
		Plane(Vector3.UP, 0.0), Plane(Vector3.DOWN, -CEILING),
		Plane(Vector3.RIGHT, region.position.x), Plane(Vector3.LEFT, -region.end.x),
		Plane(Vector3.BACK, region.position.y), Plane(Vector3.FORWARD, -region.end.y),
	]
	for i in planes.size():
		(_walls[i].shape as WorldBoundaryShape3D).plane = planes[i]


func set_look(skin: DiceSkin, surface: String, pips: bool, font: Font, accent: Color) -> void:
	_skin = skin
	_pips = pips
	_font = font
	_accent = accent
	_floor_material.albedo_texture = Surface.texture(surface)
	_floor_material.roughness = Surface.roughness(surface)
	# White cloth would otherwise burn out under the lamp.
	_floor_material.albedo_color = Color(0.84, 0.84, 0.84) if surface == "linen" else Color.WHITE
	for die: DieBody in dice.values():
		die.dress(skin, pips, font, accent)


## More dice means smaller dice: together they cover about a fifth of the table.
func _radius_for(count: int) -> float:
	return clampf(sqrt(region.get_area() * 0.2 / (maxi(count, 1) * PI)), 0.3, 0.85)


# --- Dice --------------------------------------------------------------------

func clear() -> void:
	for die: DieBody in dice.values():
		die.queue_free()
	dice.clear()


## Shows the chosen dice, neatly arranged with the highest face on top.
func preview(physical: Array[Dictionary]) -> void:
	clear()
	var faces := {}
	for die in physical:
		faces[die.id] = DieKind.face_count(die.kind) - 1 if die.kind != DieKind.COIN else 0
	_arrange(physical, faces, [])


## Puts dice down with the given faces, to continue a game that was left halfway.
func lay_out(physical: Array[Dictionary], faces: Dictionary) -> void:
	clear()
	_arrange(physical, faces, [])


## True when exactly these dice lie on the table with these faces on top.
func shows(faces: Dictionary) -> bool:
	if faces.size() != dice.size():
		return false
	return faces.keys().all(func(id: String) -> bool: return dice.has(id) and dice[id].reading().face == faces[id])


func set_held(ids: Array[String]) -> void:
	for id in dice:
		dice[id].set_held(ids.has(id))


## The die under a point on the screen, or "".
func die_at(point: Vector2) -> String:
	var best := ""
	var best_distance := 1e9
	for id in dice:
		var center := camera.unproject_position(dice[id].global_position)
		var edge := camera.unproject_position(dice[id].global_position + Vector3(dice[id].radius, 0, 0))
		var distance := center.distance_to(point)
		if distance < maxf(center.distance_to(edge) * 1.2, 22.0) and distance < best_distance:
			best = id
			best_distance = distance
	return best


## With `shaken` the dice jump up from where they lie and follow the phone, see stir().
func roll(physical: Array[Dictionary], held: Dictionary, flick: Vector2, quick: bool, shaken := false) -> Dictionary:
	if quick:
		var result := RollPlan.instant_faces(physical, held)
		_arrange(physical, result, held.keys())
		return result

	var wanted := physical.map(func(die: Dictionary) -> String: return die.id)
	for id: String in dice.keys():
		if not wanted.has(id) or not (shaken or held.has(id)):
			dice[id].queue_free()
			dice.erase(id)
	_radius = _radius_for(physical.size())
	# A swipe sets the direction and part of the speed; otherwise the dice come from the bottom.
	var direction := flick.normalized()
	if flick.length() < 40.0:
		direction = Vector2(SecureRandom.range_f(-0.3, 0.3), -1.0).normalized()
	var strength := clampf(flick.length() / 1100.0, 0.75, 1.4) if flick.length() >= 40.0 else 1.0
	var index := 0
	for item in physical:
		if not dice.has(item.id):
			_throw(_add(item), index, direction, strength)
			index += 1
		elif not held.has(item.id):
			_toss(dice[item.id])

	_elapsed = 0.0
	_stir_time = 0.0
	_waiting = true
	await settled

	var faces := {}
	for item in physical:
		faces[item.id] = held[item.id] if held.has(item.id) else dice[item.id].reading().face
	return faces


func _add(item: Dictionary) -> DieBody:
	var die := DieBody.create(item.id, item.kind, _radius)
	add_child(die)
	die.dress(_skin, _pips, _font, _accent)
	die.hit.connect(_on_hit)
	dice[item.id] = die
	return die


func _throw(die: DieBody, index: int, direction: Vector2, strength: float) -> void:
	var r := _radius
	var across := Vector2(-direction.y, direction.x)
	var start := region.get_center() - direction * region.size * 0.34
	var per_row := clampi(floori(region.size.x * 0.8 / (r * 2.3)), 1, 6)
	var column := (index % per_row) - (per_row - 1) / 2.0
	var layer := floori(index / float(per_row))
	start += across * column * r * 2.3 - direction * (layer % 3) * r * 2.2
	start += Vector2(SecureRandom.range_f(-0.1, 0.1), SecureRandom.range_f(-0.1, 0.1))
	var inner := region.grow(-die.radius * 1.05)
	start = start.clamp(inner.position, inner.end)
	var height := minf(2.2 + layer * r * 2.3 * 0.6, CEILING - die.radius * 1.1)
	die.global_transform = Transform3D(Basis(SecureRandom.rotation()), Vector3(start.x, height, start.y))
	var heading := direction.rotated(SecureRandom.range_f(-0.4, 0.4))
	var speed := SecureRandom.range_f(10.0, 16.0) * strength
	die.linear_velocity = Vector3(heading.x * speed, SecureRandom.range_f(0.5, 4.0), heading.y * speed)
	die.angular_velocity = SecureRandom.direction() * SecureRandom.range_f(14.0, 30.0)
	die.nudges = 0
	die.still_ticks = 0


## Lets a die jump up from its place. It gets a new random position of its faces, so how it lay before
## has no influence on the outcome.
func _toss(die: DieBody) -> void:
	die.freeze = false
	die.sleeping = false
	die.global_basis = Basis(SecureRandom.rotation())
	die.global_position.y = maxf(die.global_position.y, die.radius * 1.3)
	die.linear_velocity = Vector3(SecureRandom.range_f(-6.0, 6.0), SecureRandom.range_f(8.0, 14.0), SecureRandom.range_f(-6.0, 6.0))
	die.angular_velocity = SecureRandom.direction() * SecureRandom.range_f(14.0, 30.0)
	die.nudges = 0
	die.still_ticks = 0


## Call every physics step while the phone is shaken. The dice feel the same forces as dice in a cup:
## `motion` is the movement of the phone in g, `jolt` the strength of a change of direction (or 0).
func stir(active: bool, motion := Vector3.ZERO, jolt := 0.0) -> void:
	_stirring = active and _waiting and _stir_time < STIR_LIMIT
	if not _stirring:
		return
	# The screen lies flat on the table: up on the screen is -z, towards you is up.
	_push = Vector3(-motion.x, -motion.z, motion.y).limit_length(3.0) * 38.0
	if jolt <= 0.0:
		return
	var strength := clampf(jolt / 2.0, 0.35, 1.2)
	for die: DieBody in dice.values():
		if not die.freeze:
			die.sleeping = false
			die.linear_velocity.y = maxf(die.linear_velocity.y, SecureRandom.range_f(5.0, 11.0) * strength)
			die.angular_velocity += SecureRandom.direction() * SecureRandom.range_f(8.0, 20.0) * strength


func _follow_phone(delta: float) -> void:
	_stir_time += delta
	# The table only starts to slow the dice down once the shaking stops.
	_elapsed = minf(_elapsed, 0.6)
	for die: DieBody in dice.values():
		if die.freeze:
			continue
		die.sleeping = false
		die.linear_velocity = (die.linear_velocity + _push * delta).limit_length(STIR_SPEED)
		die.angular_velocity = die.angular_velocity.limit_length(34.0)
		die.still_ticks = 0


## Puts dice in rows without physics: quick mode, the preview and the last resort after a throw.
func _arrange(physical: Array[Dictionary], faces: Dictionary, held: Array) -> void:
	var wanted := physical.map(func(die: Dictionary) -> String: return die.id)
	for id: String in dice.keys():
		if not wanted.has(id):
			dice[id].queue_free()
			dice.erase(id)
	_radius = _radius_for(physical.size())
	var step := _radius * 2.45
	var columns := clampi(mini(floori(region.size.x / step), ceili(sqrt(physical.size() * region.size.x / region.size.y))), 1, physical.size())
	var rows := ceili(physical.size() / float(columns))
	step = minf(step, minf(region.size.x / columns, region.size.y / rows))
	for i in physical.size():
		var item := physical[i]
		var row := i / columns
		var in_row := mini(columns, physical.size() - row * columns)
		var at := region.get_center() + Vector2((i % columns) - (in_row - 1) / 2.0, row - (rows - 1) / 2.0) * step
		var is_new := not dice.has(item.id)
		var die: DieBody = _add(item) if is_new else dice[item.id]
		die.place(at, faces[item.id], SecureRandom.range_f(-0.25, 0.25))
		if is_new or not held.has(item.id):
			die.set_held(false)


# --- Settling ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _waiting:
		return
	_elapsed += delta
	if _stirring:
		_follow_phone(delta)
	var done := not _stirring
	# Round dice keep rolling for a long time; the table slowly brakes them.
	var brake := 0.35 + 4.0 * clampf((_elapsed - 1.2) / 2.0, 0.0, 1.0)
	for die: DieBody in dice.values():
		if die.freeze:
			continue
		die.angular_damp = brake
		var at := Vector2(die.global_position.x, die.global_position.z)
		if not region.grow(1.0).has_point(at) or die.global_position.y < -1.0 or not die.global_position.is_finite():
			_throw(die, 0, Vector2.UP, 0.8)
		die.still_ticks = die.still_ticks + 1 if die.is_still() else 0
		if die.still_ticks < STILL_TICKS:
			done = false
		elif die.is_crooked():
			_correct(die)
			done = false
	if done:
		_finish()
	elif _elapsed > TIME_LIMIT:
		_place_unfinished()
		_finish()


func _finish() -> void:
	_waiting = false
	_stirring = false
	# Deferred, so listeners may remove the table.
	settled.emit.call_deferred()


## Nudges a die that does not lie flat; if that does not help it is thrown again.
func _correct(die: DieBody) -> void:
	die.still_ticks = 0
	die.sleeping = false
	die.nudges += 1
	if die.nudges > MAX_NUDGES:
		_drop(die)
		return
	# Away from the nearest wall, so it does not fall back into the same corner.
	var inward := (region.get_center() - Vector2(die.global_position.x, die.global_position.z)).normalized() * 2.0
	die.apply_central_impulse(Vector3(inward.x + SecureRandom.range_f(-1.5, 1.5), SecureRandom.range_f(5.0, 8.0), inward.y + SecureRandom.range_f(-1.5, 1.5)))
	die.angular_velocity = SecureRandom.direction() * SecureRandom.range_f(6.0, 12.0)


## Throws one die again, straight down on the freest spot, so it does not disturb the others.
func _drop(die: DieBody) -> void:
	var spot := _free_spot(die)
	die.global_transform = Transform3D(Basis(SecureRandom.rotation()), Vector3(spot.x, 3.5, spot.y))
	die.linear_velocity = Vector3(SecureRandom.range_f(-1.0, 1.0), -4.0, SecureRandom.range_f(-1.0, 1.0))
	die.angular_velocity = SecureRandom.direction() * SecureRandom.range_f(10.0, 20.0)


func _free_spot(die: DieBody) -> Vector2:
	var best := region.get_center()
	var best_distance := -1.0
	var inner := region.grow(-die.radius * 1.2)
	for attempt in 40:
		var spot := Vector2(SecureRandom.range_f(inner.position.x, inner.end.x), SecureRandom.range_f(inner.position.y, inner.end.y))
		var nearest := minf(minf(spot.x - region.position.x, region.end.x - spot.x), minf(spot.y - region.position.y, region.end.y - spot.y))
		for other: DieBody in dice.values():
			if other != die:
				nearest = minf(nearest, spot.distance_to(Vector2(other.global_position.x, other.global_position.z)) - other.radius)
		if nearest > best_distance:
			best_distance = nearest
			best = spot
	return best


## Last resort when dice refuse to settle: a crooked die is never read, so it gets a secure random
## face and is put down flat on the freest spot.
func _place_unfinished() -> void:
	for die: DieBody in dice.values():
		if die.freeze or (die.is_still() and not die.is_crooked()):
			continue
		die.place(_free_spot(die), SecureRandom.index(DieKind.face_count(die.kind)), SecureRandom.range_f(0.0, TAU))


func _on_hit(strength: float, target: DieBody.Target, coin: bool) -> void:
	if _waiting:
		Feedback.impact(strength, target, coin)
