class_name DieBody
extends RigidBody3D
## One physical die on the table.

## What a die bumped into.
enum Target { TABLE, EDGE, DIE }

## Strength 0..1.
signal hit(strength: float, target: Target, coin: bool)

const HIT_IMPULSE := 1.4
const HIT_INTERVAL := 75

var die_id := ""
var kind := 6
var radius := 0.5
var model: DieModel
var nudges := 0
var still_ticks := 0
var _material := StandardMaterial3D.new()
var _ring: MeshInstance3D
var _last_hit := 0


static func create(id: String, p_kind: int, p_radius: float) -> DieBody:
	var die := DieBody.new()
	die.die_id = id
	die.kind = p_kind
	die.radius = p_radius * shape_scale(p_kind)
	die.model = PolyhedronBuilder.model(p_kind)
	die.mass = 1.0
	die.continuous_cd = true
	die.contact_monitor = true
	die.max_contacts_reported = 4
	die.linear_damp = 0.1
	die.angular_damp = 0.35
	die.collision_layer = 2
	die.collision_mask = 3
	die.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.35
	physics.friction = 0.5
	die.physics_material_override = physics
	var collision := CollisionShape3D.new()
	collision.shape = PolyhedronBuilder.shape(die.model, die.radius)
	die.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.mesh = PolyhedronBuilder.mesh(die.model, die.radius)
	visual.material_override = die._material
	die.add_child(visual)
	return die


## Makes the kinds look equally big next to each other.
static func shape_scale(p_kind: int) -> float:
	return {4: 1.2, 6: 1.0, 2: 0.92, 8: 1.02}.get(p_kind, 1.0)


func dress(skin: DiceSkin, pips: bool, font: Font, accent: Color) -> void:
	_material.albedo_texture = FaceAtlas.texture(kind, skin, pips, font)
	_material.metallic = skin.metallic
	_material.roughness = skin.roughness
	_material.metallic_specular = 0.35
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if _ring == null:
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 1.08
		torus.outer_radius = radius * 1.2
		torus.rings = 48
		torus.ring_segments = 8
		_ring.mesh = torus
		_ring.top_level = true
		_ring.visible = false
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.material_override = StandardMaterial3D.new()
		_ring.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		add_child(_ring)
	_ring.material_override.albedo_color = accent


## A held die becomes kinematic, so other dice bounce off it without moving it.
func set_held(held: bool) -> void:
	freeze = held
	_ring.visible = held
	_ring.global_position = Vector3(global_position.x, 0.03, global_position.z)
	_material.emission_enabled = held
	_material.emission = _ring.material_override.albedo_color
	_material.emission_energy_multiplier = 0.18


func reading() -> Dictionary:
	return model.read(global_basis)


func resting_height() -> float:
	return model.inradius() * radius


## Crooked: leaning against something, or lying on top of another die.
func is_crooked() -> bool:
	return reading().flatness < 0.99 or global_position.y > resting_height() * 1.35


func is_still() -> bool:
	return sleeping or (linear_velocity.length() < 0.08 and angular_velocity.length() < 0.15)


## Puts the die down with the given face on top, without physics.
func place(at: Vector2, face: int, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(model.basis_for(face, yaw), Vector3(at.x, resting_height(), at.y))
	reset_physics_interpolation()
	if _ring:
		_ring.global_position = Vector3(at.x, 0.03, at.y)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hit < HIT_INTERVAL:
		return
	var strongest := 0.0
	var target := Target.TABLE
	for i in state.get_contact_count():
		var impulse := state.get_contact_impulse(i).length()
		if impulse > strongest:
			strongest = impulse
			if state.get_contact_collider_object(i) is DieBody:
				target = Target.DIE
			else:
				target = Target.TABLE if absf(state.get_contact_local_normal(i).y) > 0.5 else Target.EDGE
	if strongest > HIT_IMPULSE:
		_last_hit = now
		hit.emit(clampf(strongest / 16.0, 0.08, 1.0), target, kind == DieKind.COIN)
