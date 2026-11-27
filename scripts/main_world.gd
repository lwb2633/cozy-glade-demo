extends Node3D

const WATER_LEVEL: float = -0.32
const LAKE_CENTER := Vector2(5.4, 4.2)

var arch: ProceduralArchitecture
var orbit_cam: TouchOrbitCamera
var world_env: WorldEnvironment
var env_res: Environment
var sky_mat: ShaderMaterial
var sun_light: DirectionalLight3D
var water_mat: ShaderMaterial
var grass_mat: ShaderMaterial

var active_tool: String = "inspect"
var place_rotation: float = 0.0
var is_drawing: bool = false
var last_draw_point: Vector3 = Vector3.ZERO
var pointer_down_pos: Vector2 = Vector2.ZERO

var wall_segments: Array = []
var path_nodes: Array = []
var undo_stack: Array = []
var sheep_list: Array = []
var ducks: Array = []
var smoke_puffs: Array = []
var pop_anims: Array = []
var hint_label: Label

var target_time_key: String = "sunset"
var smoke_timer: float = 0.0
var elapsed: float = 0.0

var TIME_PRESETS := {
	"morning": {
		"top": Color(0.41, 0.66, 0.85), "horizon": Color(1.0, 0.90, 0.80), "bottom": Color(0.84, 0.89, 0.86),
		"fog": Color(0.87, 0.92, 0.87), "fog_density": 0.012,
		"sun_rot": Vector3(-0.62, -0.75, 0.0), "sun_col": Color(1.0, 0.96, 0.86), "sun_energy": 1.65,
		"emissive": 0.4, "point_energy": 0.2, "glow": 0.22, "stars": 0.0
	},
	"sunset": {
		"top": Color(0.22, 0.39, 0.58), "horizon": Color(0.96, 0.72, 0.52), "bottom": Color(0.84, 0.65, 0.54),
		"fog": Color(0.85, 0.70, 0.58), "fog_density": 0.010,
		"sun_rot": Vector3(-0.34, 0.88, 0.0), "sun_col": Color(1.0, 0.78, 0.52), "sun_energy": 1.85,
		"emissive": 2.0, "point_energy": 1.5, "glow": 0.40, "stars": 0.06
	},
	"night": {
		"top": Color(0.04, 0.08, 0.16), "horizon": Color(0.12, 0.20, 0.34), "bottom": Color(0.07, 0.12, 0.20),
		"fog": Color(0.09, 0.14, 0.22), "fog_density": 0.013,
		"sun_rot": Vector3(-0.68, -2.2, 0.0), "sun_col": Color(0.62, 0.76, 0.96), "sun_energy": 0.52,
		"emissive": 3.4, "point_energy": 2.8, "glow": 0.72, "stars": 1.0
	}
}

func _ready() -> void:
	randomize()
	arch = ProceduralArchitecture.new()
	_setup_environment_and_lights()
	_setup_camera()
	_build_terrain()
	_build_water()
	_build_grass_sea()
	_build_showcase_diorama()
	_build_mobile_hud()

func get_terrain_height(x: float, z: float) -> float:
	var dx := (x - LAKE_CENTER.x) / 6.3
	var dz := (z - LAKE_CENTER.y) / 5.0
	var lake_dist := sqrt(dx * dx + dz * dz + 0.12 * sin(x * 0.7) * cos(z * 0.6))
	var h := 0.35 * sin(x * 0.14 + 0.4) * cos(z * 0.15 - 0.3)
	h += 0.22 * sin(x * 0.28 - z * 0.22)

	var hill_dist := Vector2(x + 7.5, z + 6.5).length()
	h += 1.65 * exp(-(hill_dist * hill_dist) / 58.0)

	if lake_dist < 1.35:
		var t := smoothstep(0.35, 1.35, lake_dist)
		h = lerpf(-1.55, h, t)

	var radial := Vector2(x, z).length()
	if radial > 18.5:
		h -= smoothstep(18.5, 25.0, radial) * 3.8
	return h

func is_water(x: float, z: float) -> bool:
	return get_terrain_height(x, z) < WATER_LEVEL + 0.08

func _setup_environment_and_lights() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/cozy_sky.gdshader") as Shader
	sky_mat.set_shader_parameter("top_color", TIME_PRESETS["sunset"]["top"])
	sky_mat.set_shader_parameter("horizon_color", TIME_PRESETS["sunset"]["horizon"])
	sky_mat.set_shader_parameter("bottom_color", TIME_PRESETS["sunset"]["bottom"])
	sky_mat.set_shader_parameter("star_intensity", TIME_PRESETS["sunset"]["stars"])

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.78
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.05
	env_res.glow_enabled = true
	env_res.glow_intensity = 0.40
	env_res.glow_bloom = 0.25
	env_res.glow_hdr_threshold = 0.92
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_density = 0.010
	env_res.fog_light_color = Color(0.85, 0.70, 0.58)

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.78, 0.52)
	sun_light.light_energy = 1.85
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.04
	sun_light.directional_shadow_max_distance = 55.0
	sun_light.rotation = Vector3(-0.34, 0.88, 0.0)
	add_child(sun_light)

func _setup_camera() -> void:
	orbit_cam = TouchOrbitCamera.new()
	add_child(orbit_cam)

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var res := 96
	var half := 25.0
	var c_lush := Color(0.39, 0.55, 0.28)
	var c_warm := Color(0.50, 0.64, 0.32)
	var c_sand := Color(0.79, 0.71, 0.54)
	var c_bed := Color(0.29, 0.42, 0.39)

	var pts: Array = []
	var cols: Array = []
	for iz in range(res + 1):
		var row_p: Array = []
		var row_c: Array = []
		var z := lerpf(-half, half, float(iz) / float(res))
		for ix in range(res + 1):
			var x := lerpf(-half, half, float(ix) / float(res))
			var y := get_terrain_height(x, z)
			row_p.append(Vector3(x, y, z))
			var col: Color
			if y < WATER_LEVEL - 0.12:
				col = c_bed
			elif y < WATER_LEVEL + 0.22:
				col = c_sand.lerp(c_warm, clampf((y - (WATER_LEVEL - 0.12)) / 0.34, 0.0, 1.0))
			else:
				var b := 0.5 + 0.5 * sin(x * 0.25) * cos(z * 0.25)
				col = c_lush.lerp(c_warm, b)
			row_c.append(col)
		pts.append(row_p)
		cols.append(row_c)

	for iz in range(res):
		for ix in range(res):
			st.set_color(cols[iz][ix]); st.add_vertex(pts[iz][ix])
			st.set_color(cols[iz][ix + 1]); st.add_vertex(pts[iz][ix + 1])
			st.set_color(cols[iz + 1][ix + 1]); st.add_vertex(pts[iz + 1][ix + 1])

			st.set_color(cols[iz][ix]); st.add_vertex(pts[iz][ix])
			st.set_color(cols[iz + 1][ix + 1]); st.add_vertex(pts[iz + 1][ix + 1])
			st.set_color(cols[iz + 1][ix]); st.add_vertex(pts[iz + 1][ix])

	st.generate_normals()
	var terrain_mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = terrain_mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mi.material_override = mat
	add_child(mi)

	# Static collider for accurate touch/mouse raycasting
	var body := StaticBody3D.new()
	var col_shape := CollisionShape3D.new()
	col_shape.shape = terrain_mesh.create_trimesh_shape()
	body.add_child(col_shape)
	add_child(body)

func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var res := 48
	var w_x := 17.5
	var w_z := 15.0
	var grid: Array = []
	var depths: Array = []
	for iz in range(res + 1):
		var row_p: Array = []
		var row_d: Array = []
		var lz := lerpf(-w_z * 0.5, w_z * 0.5, float(iz) / float(res))
		for ix in range(res + 1):
			var lx := lerpf(-w_x * 0.5, w_x * 0.5, float(ix) / float(res))
			row_p.append(Vector3(lx, 0.0, lz))
			var d := WATER_LEVEL - get_terrain_height(lx + LAKE_CENTER.x, lz + LAKE_CENTER.y)
			row_d.append(Color(d, 0.0, 0.0, 1.0))
		grid.append(row_p)
		depths.append(row_d)

	for iz in range(res):
		for ix in range(res):
			st.set_color(depths[iz][ix]); st.add_vertex(grid[iz][ix])
			st.set_color(depths[iz][ix + 1]); st.add_vertex(grid[iz][ix + 1])
			st.set_color(depths[iz + 1][ix + 1]); st.add_vertex(grid[iz + 1][ix + 1])

			st.set_color(depths[iz][ix]); st.add_vertex(grid[iz][ix])
			st.set_color(depths[iz + 1][ix + 1]); st.add_vertex(grid[iz + 1][ix + 1])
			st.set_color(depths[iz + 1][ix]); st.add_vertex(grid[iz + 1][ix])

	st.generate_normals()
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/cozy_water.gdshader") as Shader

	var water_mi := MeshInstance3D.new()
	water_mi.mesh = st.commit()
	water_mi.material_override = water_mat
	water_mi.position = Vector3(LAKE_CENTER.x, WATER_LEVEL, LAKE_CENTER.y)
	add_child(water_mi)

func _build_grass_sea() -> void:
	# Curved grass blade geometry
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v0 := Vector3(-0.055, 0.0, 0.0)
	var v1 := Vector3(0.055, 0.0, 0.0)
	var v2 := Vector3(-0.036, 0.25, 0.02)
	var v3 := Vector3(0.036, 0.25, 0.02)
	var v4 := Vector3(0.0, 0.54, 0.09)
	st.add_vertex(v0); st.add_vertex(v1); st.add_vertex(v2)
	st.add_vertex(v1); st.add_vertex(v3); st.add_vertex(v2)
	st.add_vertex(v2); st.add_vertex(v3); st.add_vertex(v4)
	st.generate_normals()

	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/wind_grass.gdshader") as Shader

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()

	var count := 6000
	mm.instance_count = count
	var c1 := Color(0.32, 0.49, 0.23)
	var c2 := Color(0.54, 0.68, 0.30)

	var placed := 0
	var attempts := 0
	while placed < count and attempts < 24000:
		attempts += 1
		var r := sqrt(randf()) * 18.0
		var a := randf() * TAU
		var x := cos(a) * r
		var z := sin(a) * r
		var y := get_terrain_height(x, z)
		if y < WATER_LEVEL + 0.14:
			continue
		var s := randf_range(0.75, 1.45)
		var basis := Basis.from_euler(Vector3(randf_range(-0.1, 0.1), randf() * TAU, 0.0))
		basis = basis.scaled(Vector3(s, s * randf_range(0.85, 1.35), s))
		mm.set_instance_transform(placed, Transform3D(basis, Vector3(x, y - 0.03, z)))
		mm.set_instance_color(placed, c1.lerp(c2, randf()))
		placed += 1

	mm.visible_instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _add_wall_segment(p1: Vector3, p2: Vector3, record := true) -> void:
	var mid := (p1 + p2) * 0.5
	var is_arch := false
	for pn in path_nodes:
		if Vector2(pn.pos.x - mid.x, pn.pos.z - mid.z).length() < 1.2:
			is_arch = true
			break
	var mesh_node := arch.build_wall_segment(p1, p2, is_arch)
	add_child(mesh_node)
	_animate_pop(mesh_node)
	var seg := {"p1": p1, "p2": p2, "is_arch": is_arch, "node": mesh_node}
	wall_segments.append(seg)
	if record:
		undo_stack.append({"type": "wall", "seg": seg})

func _add_path_stone(pos: Vector3, record := true) -> void:
	var g := Node3D.new()
	g.position = Vector3(pos.x, pos.y + 0.03, pos.z)
	for i in range(3):
		var rad := randf_range(0.24, 0.40)
		var st_mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = rad; cm.bottom_radius = rad * 1.08; cm.height = 0.09; cm.radial_segments = 7
		st_mi.mesh = cm; st_mi.material_override = arch.mat_stone
		st_mi.position = Vector3(randf_range(-0.26, 0.26), 0.0, randf_range(-0.26, 0.26))
		st_mi.rotation.y = randf() * TAU
		g.add_child(st_mi)
	add_child(g)
	var pnode := {"pos": pos, "node": g}
	path_nodes.append(pnode)

	# Auto-morph intersecting stone wall into a medieval archway!
	for seg in wall_segments:
		if seg.is_arch:
			continue
		var mid: Vector3 = (seg.p1 + seg.p2) * 0.5
		if Vector2(pos.x - mid.x, pos.z - mid.z).length() < 1.28:
			seg.node.queue_free()
			seg.is_arch = true
			seg.node = arch.build_wall_segment(seg.p1, seg.p2, true)
			add_child(seg.node)
			_animate_pop(seg.node)
			_set_hint("✨ 石径穿过石墙，自动变形为带挂灯的中世纪石拱门！")

	if record:
		undo_stack.append({"type": "path", "pnode": pnode})

func _create_sheep(x: float, z: float) -> Dictionary:
	var root := Node3D.new()
	var wool_mat := StandardMaterial3D.new(); wool_mat.albedo_color = Color(0.97, 0.95, 0.91); wool_mat.roughness = 0.95
	var face_mat := StandardMaterial3D.new(); face_mat.albedo_color = Color(0.23, 0.21, 0.19); face_mat.roughness = 0.85

	for p in [[0,0.46,0,0.34],[0.16,0.48,0.12,0.25],[-0.16,0.48,0.12,0.25],[0.14,0.46,-0.15,0.26],[-0.14,0.46,-0.15,0.26],[0,0.52,-0.22,0.24]]:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = p[3]; sm.height = p[3] * 1.9; sm.radial_segments = 8; sm.rings = 6
		m.mesh = sm; m.material_override = wool_mat
		m.position = Vector3(p[0], p[1], p[2])
		root.add_child(m)

	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 0.54, 0.32)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.17; hm.height = 0.34
	head.mesh = hm; head.material_override = face_mat
	head.position = Vector3(0, 0, 0.12)
	head_pivot.add_child(head)
	root.add_child(head_pivot)

	var legs: Array = []
	for lp in [[-0.14,0.14],[0.14,0.14],[-0.14,-0.16],[0.14,-0.16]]:
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new(); lm.top_radius = 0.045; lm.bottom_radius = 0.038; lm.height = 0.32; lm.radial_segments = 6
		leg.mesh = lm; leg.material_override = face_mat
		leg.position = Vector3(lp[0], 0.16, lp[1])
		root.add_child(leg)
		legs.append(leg)

	root.position = Vector3(x, get_terrain_height(x, z), z)
	add_child(root)

	var data := {
		"node": root, "head": head_pivot, "legs": legs,
		"home": Vector2(x, z), "target": Vector2(x, z),
		"state": "graze", "timer": randf_range(1.0, 4.0),
		"hop_y": 0.0, "hop_vel": 0.0, "walk_phase": randf() * TAU
	}
	sheep_list.append(data)
	return data

func _create_duck(angle_offset: float, radius: float) -> void:
	var g := Node3D.new()
	var body_mat := StandardMaterial3D.new(); body_mat.albedo_color = Color(0.98, 0.97, 0.94); body_mat.roughness = 0.7
	var beak_mat := StandardMaterial3D.new(); beak_mat.albedo_color = Color(0.95, 0.62, 0.22); beak_mat.roughness = 0.5

	var b := MeshInstance3D.new(); var bm := SphereMesh.new(); bm.radius = 0.22; bm.height = 0.32; b.mesh = bm; b.material_override = body_mat
	b.scale = Vector3(0.9, 0.85, 1.35)
	g.add_child(b)
	var h := MeshInstance3D.new(); var hm := SphereMesh.new(); hm.radius = 0.13; hm.height = 0.26; h.mesh = hm; h.material_override = body_mat
	h.position = Vector3(0, 0.21, 0.20)
	g.add_child(h)
	var bk := MeshInstance3D.new(); var bkm := CylinderMesh.new(); bkm.top_radius = 0.01; bkm.bottom_radius = 0.055; bkm.height = 0.15; bk.mesh = bkm; bk.material_override = beak_mat
	bk.rotation.x = PI * 0.5; bk.position = Vector3(0, 0.19, 0.34)
	g.add_child(bk)
	add_child(g)
	ducks.append({"node": g, "angle": angle_offset, "radius": radius, "speed": randf_range(0.26, 0.38)})

func _build_showcase_diorama() -> void:
	# Main Cottage with curved sagging roof
	var cottage := arch.create_cozy_cottage()
	cottage.position = Vector3(-3.8, get_terrain_height(-3.8, -2.6) - 0.08, -2.6)
	cottage.rotation.y = 0.48
	add_child(cottage)

	# Stone Tower
	var tower := arch.create_stone_tower()
	tower.position = Vector3(-7.2, get_terrain_height(-7.2, -5.0) - 0.12, -5.0)
	tower.rotation.y = 0.6
	add_child(tower)

	# Curved medieval stone wall + archway path
	var w_coords := [Vector2(-1.0, 2.2), Vector2(0.4, 1.3), Vector2(1.9, 0.2), Vector2(3.3, -1.0), Vector2(4.5, -2.4)]
	for i in range(w_coords.size() - 1):
		var a: Vector2 = w_coords[i]; var b: Vector2 = w_coords[i + 1]
		_add_wall_segment(Vector3(a.x, get_terrain_height(a.x, a.y), a.y), Vector3(b.x, get_terrain_height(b.x, b.y), b.y), false)

	for p in [Vector2(-2.8,-0.4), Vector2(-1.9,0.1), Vector2(-0.9,0.5), Vector2(0.2,0.8), Vector2(1.15,0.78), Vector2(2.0,1.3), Vector2(2.8,1.9), Vector2(3.5,2.5)]:
		if not is_water(p.x, p.y):
			_add_path_stone(Vector3(p.x, get_terrain_height(p.x, p.y), p.y), false)

	# Ghibli Foliage-Card Trees
	var trees := [
		[-7.6, -1.2, "blossom", 1.15], [-1.8, -6.2, "blossom", 1.08],
		[-9.2, -4.2, "oak", 1.25], [1.6, -5.4, "oak", 1.12],
		[7.8, -3.2, "autumn", 1.14], [-5.2, 4.8, "oak", 1.05],
		[9.6, 1.2, "blossom", 1.10], [-9.8, 3.2, "autumn", 1.18]
	]
	for t in trees:
		var tr := arch.create_ghibli_tree(str(t[2]))
		tr.position = Vector3(t[0], get_terrain_height(t[0], t[1]) - 0.08, t[1])
		tr.scale = Vector3.ONE * float(t[3])
		tr.rotation.y = randf() * TAU
		add_child(tr)

	# Stone Lanterns
	for lp in [Vector2(-1.6, 1.2), Vector2(2.4, 2.5), Vector2(5.2, -1.8)]:
		var l := arch.create_stone_lantern()
		l.position = Vector3(lp.x, get_terrain_height(lp.x, lp.y) - 0.04, lp.y)
		add_child(l)

	# Sheep & Ducks
	_create_sheep(-2.8, 3.8)
	_create_sheep(-1.2, 4.9)
	_create_sheep(-4.6, 2.4)
	_create_duck(0.4, 1.8)
	_create_duck(2.9, 1.15)

func _animate_pop(node: Node3D) -> void:
	node.scale = Vector3.ONE * 0.02
	pop_anims.append({"node": node, "t": 0.0})

# =============================================================================
# INPUT & BUILDING INTERACTION
# =============================================================================
func _raycast_terrain(screen_pos: Vector2) -> Dictionary:
	var from := orbit_cam.camera.project_ray_origin(screen_pos)
	var dir := orbit_cam.camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0)
	return get_world_3d().direct_space_state.intersect_ray(query)

func _unhandled_input(event: InputEvent) -> void:
	var is_press := false
	var is_release := false
	var is_move := false
	var pos := Vector2.ZERO

	if event is InputEventScreenTouch and event.index == 0:
		pos = event.position
		is_press = event.pressed
		is_release = not event.pressed
	elif event is InputEventScreenDrag and event.index == 0:
		pos = event.position
		is_move = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		is_press = event.pressed
		is_release = not event.pressed
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		pos = event.position
		is_move = true
	else:
		return

	if is_press:
		pointer_down_pos = pos
		if active_tool == "wall" or active_tool == "path":
			var hit := _raycast_terrain(pos)
			if not hit.is_empty():
				var pt: Vector3 = hit.position
				if not is_water(pt.x, pt.z) and Vector2(pt.x, pt.z).length() < 18.2:
					orbit_cam.input_locked = true
					is_drawing = true
					last_draw_point = pt
					if active_tool == "path":
						_add_path_stone(pt)

	elif is_move and is_drawing:
		var hit := _raycast_terrain(pos)
		if not hit.is_empty():
			var pt: Vector3 = hit.position
			if not is_water(pt.x, pt.z):
				if active_tool == "wall" and pt.distance_to(last_draw_point) >= 1.55:
					_add_wall_segment(last_draw_point, pt)
					last_draw_point = pt
				elif active_tool == "path" and pt.distance_to(last_draw_point) >= 0.85:
					_add_path_stone(pt)
					last_draw_point = pt

	elif is_release:
		if is_drawing:
			is_drawing = false
			orbit_cam.input_locked = false
			return
		if pos.distance_to(pointer_down_pos) > 14.0:
			return

		var hit := _raycast_terrain(pos)
		if hit.is_empty():
			return
		var pt: Vector3 = hit.position

		# Tap near sheep -> happy hop!
		for s in sheep_list:
			if s.node.global_position.distance_to(pt) < 1.1:
				s.hop_vel = 4.4
				_set_hint("🐑 小绵羊开心地蹦了起来！")
				return

		if active_tool in ["inspect", "wall", "path"]:
			return
		if is_water(pt.x, pt.z) or Vector2(pt.x, pt.z).length() > 18.0:
			_set_hint("💧 湖面上无法直接建造，请轻点草地哦")
			return

		var obj: Node3D = null
		match active_tool:
			"cottage":
				obj = arch.create_cozy_cottage()
				obj.position = pt + Vector3(0, -0.08, 0)
				obj.rotation.y = place_rotation
			"tower":
				obj = arch.create_stone_tower()
				obj.position = pt + Vector3(0, -0.1, 0)
				obj.rotation.y = place_rotation
			"tree":
				var styles := ["blossom", "oak", "autumn"]
				obj = arch.create_ghibli_tree(styles[randi() % styles.size()])
				obj.position = pt + Vector3(0, -0.08, 0)
				obj.rotation.y = randf() * TAU
			"lantern":
				obj = arch.create_stone_lantern()
				obj.position = pt + Vector3(0, -0.04, 0)
			"sheep":
				var sd := _create_sheep(pt.x, pt.z)
				sd.hop_vel = 3.2
				_animate_pop(sd.node)
				undo_stack.append({"type": "sheep", "data": sd})
				return

		if obj:
			add_child(obj)
			_animate_pop(obj)
			undo_stack.append({"type": "obj", "node": obj})

# =============================================================================
# PROCESS LOOP (Atmosphere Lerp, Animals, Lanterns, Chimney Smoke)
# =============================================================================
func _process(delta: float) -> void:
	elapsed += delta
	var dt := minf(delta, 0.05)

	# Smooth atmosphere transition
	var p: Dictionary = TIME_PRESETS[target_time_key]
	var s := minf(dt * 2.5, 1.0)
	var cur_top: Color = sky_mat.get_shader_parameter("top_color")
	var cur_hor: Color = sky_mat.get_shader_parameter("horizon_color")
	var cur_bot: Color = sky_mat.get_shader_parameter("bottom_color")
	var cur_stars: float = float(sky_mat.get_shader_parameter("star_intensity"))
	sky_mat.set_shader_parameter("top_color", cur_top.lerp(p.top, s))
	sky_mat.set_shader_parameter("horizon_color", cur_hor.lerp(p.horizon, s))
	sky_mat.set_shader_parameter("bottom_color", cur_bot.lerp(p.bottom, s))
	sky_mat.set_shader_parameter("star_intensity", lerpf(cur_stars, float(p.stars), s))

	water_mat.set_shader_parameter("sky_reflect_color", p.horizon)
	water_mat.set_shader_parameter("sun_color", p.sun_col)
	water_mat.set_shader_parameter("sun_direction", -sun_light.global_basis.z)

	env_res.fog_light_color = env_res.fog_light_color.lerp(p.fog, s)
	env_res.fog_density = lerpf(env_res.fog_density, p.fog_density, s)
	env_res.glow_intensity = lerpf(env_res.glow_intensity, p.glow, s)

	sun_light.rotation = sun_light.rotation.lerp(p.sun_rot, s)
	sun_light.light_color = sun_light.light_color.lerp(p.sun_col, s)
	sun_light.light_energy = lerpf(sun_light.light_energy, p.sun_energy, s)

	arch.mat_warm_glow.emission_energy_multiplier = lerpf(arch.mat_warm_glow.emission_energy_multiplier, p.emissive, s)
	for pl in arch.lantern_lights:
		if is_instance_valid(pl):
			pl.light_energy = lerpf(pl.light_energy, p.point_energy, s)

	# Pop-in elastic scale
	for i in range(pop_anims.size() - 1, -1, -1):
		var pa = pop_anims[i]
		if not is_instance_valid(pa.node):
			pop_anims.remove_at(i); continue
		pa.t += dt * 3.8
		if pa.t >= 1.0:
			pa.node.scale = Vector3.ONE
			pop_anims.remove_at(i)
		else:
			var sc: float = lerpf(0.05, 1.0, float(pa.t)) * (1.0 + sin(float(pa.t) * PI) * 0.16 * (1.0 - float(pa.t)))
			pa.node.scale = Vector3.ONE * sc

	# Swinging lanterns
	for item in arch.swaying_lanterns:
		if is_instance_valid(item.node):
			item.node.rotation.z = sin(elapsed * 1.8 + item.phase) * 0.08
			item.node.rotation.x = cos(elapsed * 1.4 + item.phase) * 0.05

	# Chimney curling smoke
	smoke_timer += dt
	if smoke_timer > 0.45:
		smoke_timer = 0.0
		for src in arch.chimney_sources:
			if not is_instance_valid(src): continue
			var puff := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.18; sm.height = 0.34; sm.radial_segments = 6; sm.rings = 4
			puff.mesh = sm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.96, 0.94, 0.90, 0.46)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 1.0
			puff.material_override = mat
			puff.global_position = src.global_position
			add_child(puff)
			smoke_puffs.append({"node": puff, "mat": mat, "age": 0.0, "dx": randf_range(0.24, 0.40), "dz": randf_range(-0.14, 0.14)})

	for i in range(smoke_puffs.size() - 1, -1, -1):
		var sp = smoke_puffs[i]
		sp.age += dt
		sp.node.position += Vector3(sp.dx, 0.65, sp.dz) * dt
		sp.node.scale = Vector3.ONE * (1.0 + sp.age * 0.85)
		sp.mat.albedo_color.a = maxf(0.0, 0.46 * (1.0 - sp.age / 3.2))
		if sp.age > 3.2:
			sp.node.queue_free()
			smoke_puffs.remove_at(i)

	# Sheep AI
	for sh in sheep_list:
		if not is_instance_valid(sh.node): continue
		sh.timer -= dt
		if sh.state == "graze":
			sh.head.rotation.x = lerpf(sh.head.rotation.x, 0.52 + sin(elapsed * 3.4 + sh.walk_phase) * 0.08, dt * 4.0)
			if sh.timer <= 0.0:
				var tx: float = sh.home.x + randf_range(-2.2, 2.2)
				var tz: float = sh.home.y + randf_range(-2.2, 2.2)
				if not is_water(tx, tz):
					sh.target = Vector2(tx, tz)
					sh.state = "walk"
					sh.timer = randf_range(3.0, 5.5)
		else:
			sh.head.rotation.x = lerpf(sh.head.rotation.x, 0.0, dt * 5.0)
			var dx: float = sh.target.x - sh.node.position.x
			var dz: float = sh.target.y - sh.node.position.z
			var dist := sqrt(dx * dx + dz * dz)
			if dist < 0.2 or sh.timer <= 0.0:
				sh.state = "graze"
				sh.timer = randf_range(2.5, 5.0)
			else:
				var nx: float = sh.node.position.x + (dx / dist) * 0.62 * dt
				var nz: float = sh.node.position.z + (dz / dist) * 0.62 * dt
				if not is_water(nx, nz):
					sh.node.position.x = nx
					sh.node.position.z = nz
					sh.node.rotation.y = lerp_angle(sh.node.rotation.y, atan2(dx, dz), dt * 4.0)
					sh.walk_phase += dt * 7.0
					sh.legs[0].rotation.x = sin(sh.walk_phase) * 0.4
					sh.legs[3].rotation.x = sin(sh.walk_phase) * 0.4
					sh.legs[1].rotation.x = -sin(sh.walk_phase) * 0.4
					sh.legs[2].rotation.x = -sin(sh.walk_phase) * 0.4
				else:
					sh.state = "graze"

		if sh.hop_vel != 0.0 or sh.hop_y > 0.0:
			sh.hop_y += sh.hop_vel * dt
			sh.hop_vel -= 13.5 * dt
			if sh.hop_y <= 0.0:
				sh.hop_y = 0.0
				sh.hop_vel = 0.0
		sh.node.position.y = get_terrain_height(sh.node.position.x, sh.node.position.z) + sh.hop_y

	# Ducks swimming
	for dk in ducks:
		dk.angle += dk.speed * dt
		var d_ang: float = float(dk.angle)
		var d_rad: float = float(dk.radius)
		var x: float = LAKE_CENTER.x + cos(d_ang) * d_rad
		var z: float = LAKE_CENTER.y + sin(d_ang * 1.15) * (d_rad * 0.78)
		var nx: float = LAKE_CENTER.x + cos(d_ang + 0.05) * d_rad
		var nz: float = LAKE_CENTER.y + sin((d_ang + 0.05) * 1.15) * (d_rad * 0.78)
		dk.node.position = Vector3(x, WATER_LEVEL + 0.06 + sin(elapsed * 3.0 + dk.angle) * 0.025, z)
		dk.node.rotation.y = atan2(nx - x, nz - z)

# =============================================================================
# MOBILE GLASSMORPHISM HUD
# =============================================================================
func _set_hint(txt: String) -> void:
	if hint_label:
		hint_label.text = txt

func _make_pill_button(text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.add_theme_font_size_override("font_size", 15)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.12, 0.16, 0.68)
	sb.border_color = Color(1.0, 0.94, 0.82, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	btn.add_theme_stylebox_override("normal", sb)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(0.95, 0.78, 0.49, 0.88)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.pressed.connect(cb)
	return btn

func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# Top bar: Time of Day
	var top_box := HBoxContainer.new()
	top_box.position = Vector2(18, 18)
	top_box.add_theme_constant_override("separation", 8)
	for item in [["🌅 晨雾", "morning"], ["🌇 日落", "sunset"], ["🌌 星夜", "night"]]:
		var key: String = item[1]
		top_box.add_child(_make_pill_button(item[0], func():
			target_time_key = key
			_set_hint("✨ 已切换氛围：" + item[0])
		))
	canvas.add_child(top_box)

	# Hint Banner
	hint_label = Label.new()
	hint_label.text = "单指拖拽旋转 · 双指缩放 · 试试「画石墙 + 绘石径穿墙成拱」"
	hint_label.position = Vector2(18, 72)
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90, 0.92))
	canvas.add_child(hint_label)

	# Left Camera Presets
	var cam_box := VBoxContainer.new()
	cam_box.anchor_top = 0.5
	cam_box.anchor_bottom = 0.5
	cam_box.offset_left = 18
	cam_box.offset_top = -90
	cam_box.add_theme_constant_override("separation", 8)
	cam_box.add_child(_make_pill_button("🌄 全景", func(): orbit_cam.go_to_preset(Vector3(0, 1.4, 0), 0.72, 0.54, 24.0)))
	cam_box.add_child(_make_pill_button("🏡 小屋特写", func(): orbit_cam.go_to_preset(Vector3(-3.8, 2.2, -2.5), 0.72, 0.28, 8.2)))
	cam_box.add_child(_make_pill_button("🏛️ 拱门石径", func(): orbit_cam.go_to_preset(Vector3(0.8, 1.4, 0.5), 0.85, 0.26, 7.6)))
	cam_box.add_child(_make_pill_button("🦆 湖畔视角", func(): orbit_cam.go_to_preset(Vector3(4.5, 0.5, 3.6), 0.78, 0.25, 10.5)))
	canvas.add_child(cam_box)

	# Bottom Toolbar (Scrollable for phones)
	var scroll := ScrollContainer.new()
	scroll.anchor_left = 0.02
	scroll.anchor_right = 0.98
	scroll.anchor_top = 1.0
	scroll.anchor_bottom = 1.0
	scroll.offset_top = -72
	scroll.offset_bottom = -14
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var tool_box := HBoxContainer.new()
	tool_box.add_theme_constant_override("separation", 8)
	var tools := [
		["👀 观赏", "inspect", "观赏模式 · 旋转视角，轻点小绵羊互动"],
		["🧱 画石墙", "wall", "画石墙 · 在草地上按住拖拽绘制弧形石墙"],
		["🪨 绘石径", "path", "绘石径 · 穿过石墙会自动变形为中世纪拱门！"],
		["🏡 花屋", "cottage", "点击草地放置弧形屋顶木构花屋"],
		["🏰 圆塔", "tower", "点击草地放置石砌圆塔"],
		["🌸 花树", "tree", "点击草地种植吉卜力手绘叶片大树"],
		["🏮 石灯", "lantern", "点击草地放置暖光石灯"],
		["🐑 绵羊", "sheep", "点击草地放出一只小绵羊"]
	]
	for t in tools:
		var t_key: String = t[1]
		var t_hint: String = t[2]
		tool_box.add_child(_make_pill_button(t[0], func():
			active_tool = t_key
			_set_hint(t_hint)
		))
	tool_box.add_child(_make_pill_button("🔄 旋转", func():
		place_rotation += PI * 0.25
		_set_hint("🔄 已旋转朝向")
	))
	tool_box.add_child(_make_pill_button("↩️ 撤销", func():
		if undo_stack.is_empty(): return
		var last = undo_stack.pop_back()
		match last.type:
			"obj": last.node.queue_free()
			"wall":
				last.seg.node.queue_free()
				wall_segments.erase(last.seg)
			"path":
				last.pnode.node.queue_free()
				path_nodes.erase(last.pnode)
			"sheep":
				last.data.node.queue_free()
				sheep_list.erase(last.data)
	))
	scroll.add_child(tool_box)
	canvas.add_child(scroll)
