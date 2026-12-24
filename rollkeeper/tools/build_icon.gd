extends SceneTree
## Renders the app icon and the splash image from a real die.
## Run (needs a screen): $GODOT --path . -s tools/build_icon.gd


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://assets/icon")
	await _render("res://assets/icon/icon_1024.png", false, 1.0)
	await _render("res://assets/icon/splash.png", true, 0.8)
	quit()


func _render(path: String, transparent: bool, scale_factor: float) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 1024)
	viewport.own_world_3d = true
	viewport.transparent_bg = transparent
	viewport.msaa_3d = Viewport.MSAA_8X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)

	var camera := Camera3D.new()
	camera.fov = 22
	camera.position = Vector3(0, 8.0 / scale_factor, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	stage.add_child(camera)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("fff4dc")
	sky_material.sky_horizon_color = Color("c19a55")
	sky_material.ground_horizon_color = Color("4a3b22")
	sky_material.ground_bottom_color = Color("15130f")
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("14151a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 215, 0)
	sun.light_energy = 1.0
	sun.light_color = Color("fff0d2")
	sun.shadow_enabled = true
	stage.add_child(sun)

	if not transparent:
		var ground := MeshInstance3D.new()
		ground.mesh = PlaneMesh.new()
		ground.mesh.size = Vector2(12, 12)
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color("23252e")
		cloth.roughness = 0.95
		cloth.metallic_specular = 0.2
		ground.material_override = cloth
		ground.position.y = -1.0
		stage.add_child(ground)

	var skin := DiceSkin.new()
	skin.id = "icon"
	skin.body = Color("d8b45a")
	skin.ink = Color("1b1d24")
	skin.edge = Color("a77b22")
	var model := PolyhedronBuilder.model(20)
	var die := MeshInstance3D.new()
	die.mesh = PolyhedronBuilder.mesh(model, 1.22, 0.06)
	var material := StandardMaterial3D.new()
	var font: Font = (load("res://assets/theme/dark.tres") as Theme).get_font("number", "Palette")
	material.albedo_texture = FaceAtlas.texture(20, skin, false, font)
	material.metallic = 0.45
	material.roughness = 0.36
	die.material_override = material
	die.basis = model.basis_for(19)
	stage.add_child(die)

	for i in 20:
		await process_frame
	var image := viewport.get_texture().get_image()
	if not transparent:
		image.convert(Image.FORMAT_RGB8) # The App Store refuses an icon with transparency.
	print(path, ": ", error_string(image.save_png(path)))
	viewport.queue_free()
