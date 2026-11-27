class_name ProceduralArchitecture
extends RefCounted

var mat_shingle_warm: StandardMaterial3D
var mat_shingle_slate: StandardMaterial3D
var mat_stone: StandardMaterial3D
var mat_plaster: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_wood_dark: StandardMaterial3D
var mat_iron: StandardMaterial3D
var mat_ivy: StandardMaterial3D
var mat_warm_glow: StandardMaterial3D
var mat_foliage_oak: ShaderMaterial
var mat_foliage_blossom: ShaderMaterial
var mat_foliage_autumn: ShaderMaterial

var swaying_lanterns: Array = []
var chimney_sources: Array = []
var lantern_lights: Array = []

func _init() -> void:
	_build_materials()

func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D

func _build_materials() -> void:
	mat_shingle_warm = StandardMaterial3D.new()
	mat_shingle_warm.albedo_texture = _load_tex("res://assets/textures/shingle_warm_albedo.png")
	mat_shingle_warm.normal_enabled = true
	mat_shingle_warm.normal_texture = _load_tex("res://assets/textures/shingle_warm_normal.png")
	mat_shingle_warm.normal_scale = 1.15
	mat_shingle_warm.roughness_texture = _load_tex("res://assets/textures/shingle_warm_roughness.png")
	mat_shingle_warm.uv1_scale = Vector3(2.4, 2.4, 2.4)

	mat_shingle_slate = StandardMaterial3D.new()
	mat_shingle_slate.albedo_texture = _load_tex("res://assets/textures/shingle_slate_albedo.png")
	mat_shingle_slate.normal_enabled = true
	mat_shingle_slate.normal_texture = _load_tex("res://assets/textures/shingle_slate_normal.png")
	mat_shingle_slate.normal_scale = 1.15
	mat_shingle_slate.roughness_texture = _load_tex("res://assets/textures/shingle_slate_roughness.png")
	mat_shingle_slate.uv1_scale = Vector3(2.2, 2.2, 2.2)

	mat_stone = StandardMaterial3D.new()
	mat_stone.albedo_texture = _load_tex("res://assets/textures/stone_albedo.png")
	mat_stone.normal_enabled = true
	mat_stone.normal_texture = _load_tex("res://assets/textures/stone_normal.png")
	mat_stone.normal_scale = 1.35
	mat_stone.roughness_texture = _load_tex("res://assets/textures/stone_roughness.png")
	mat_stone.uv1_scale = Vector3(1.6, 1.6, 1.6)

	mat_plaster = StandardMaterial3D.new()
	mat_plaster.albedo_texture = _load_tex("res://assets/textures/plaster_albedo.png")
	mat_plaster.normal_enabled = true
	mat_plaster.normal_texture = _load_tex("res://assets/textures/plaster_normal.png")
	mat_plaster.normal_scale = 0.75
	mat_plaster.roughness = 0.88

	mat_wood = StandardMaterial3D.new()
	mat_wood.albedo_texture = _load_tex("res://assets/textures/wood_albedo.png")
	mat_wood.normal_enabled = true
	mat_wood.normal_texture = _load_tex("res://assets/textures/wood_normal.png")
	mat_wood.roughness = 0.82

	mat_wood_dark = mat_wood.duplicate() as StandardMaterial3D
	mat_wood_dark.albedo_color = Color(0.72, 0.58, 0.48)

	mat_iron = StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.16, 0.17, 0.19)
	mat_iron.metallic = 0.78
	mat_iron.roughness = 0.42

	mat_ivy = StandardMaterial3D.new()
	mat_ivy.albedo_color = Color(0.26, 0.44, 0.21)
	mat_ivy.roughness = 0.85

	mat_warm_glow = StandardMaterial3D.new()
	mat_warm_glow.albedo_color = Color(1.0, 0.94, 0.78)
	mat_warm_glow.emission_enabled = true
	mat_warm_glow.emission = Color(1.0, 0.71, 0.30)
	mat_warm_glow.emission_energy_multiplier = 2.0
	mat_warm_glow.roughness = 0.22

	var foliage_shader := load("res://shaders/foliage_card.gdshader") as Shader
	mat_foliage_oak = ShaderMaterial.new()
	mat_foliage_oak.shader = foliage_shader
	mat_foliage_oak.set_shader_parameter("foliage_tex", _load_tex("res://assets/textures/foliage_oak.png"))
	mat_foliage_oak.set_shader_parameter("backlight_color", Color(0.85, 0.96, 0.48))

	mat_foliage_blossom = ShaderMaterial.new()
	mat_foliage_blossom.shader = foliage_shader
	mat_foliage_blossom.set_shader_parameter("foliage_tex", _load_tex("res://assets/textures/foliage_blossom.png"))
	mat_foliage_blossom.set_shader_parameter("backlight_color", Color(1.0, 0.82, 0.88))

	mat_foliage_autumn = ShaderMaterial.new()
	mat_foliage_autumn.shader = foliage_shader
	mat_foliage_autumn.set_shader_parameter("foliage_tex", _load_tex("res://assets/textures/foliage_autumn.png"))
	mat_foliage_autumn.set_shader_parameter("backlight_color", Color(1.0, 0.76, 0.35))

func _make_box(size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	return mi

func _make_cyl(top_r: float, bot_r: float, h: float, segs: int, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi

# -----------------------------------------------------------------------------
# CURVED FAIRY-TALE SAGGING ROOF (Procedural SurfaceTool Mesh — Not Flat Boxes!)
# -----------------------------------------------------------------------------
func _build_curved_roof_mesh(half_w: float, length: float, height: float, sag: float = 0.22, flare: float = 0.24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var u_steps := 12 # across slope from left eave -> ridge -> right eave
	var v_steps := 12 # along length from -length/2 -> +length/2

	var grid: Array = []
	for iv in range(v_steps + 1):
		var row: Array = []
		var tv := float(iv) / float(v_steps)
		var z := lerpf(-length * 0.5, length * 0.5, tv)
		# Gentle fairy-tale ridge sag in the middle of the roof
		var sag_factor := sin(tv * PI)
		var z_sag := -sag * sag_factor

		for iu in range(u_steps + 1):
			var tu := float(iu) / float(u_steps)
			var s := (tu - 0.5) * 2.0 # -1 to +1
			var abs_s := absf(s)
			var x := s * half_w
			# Concave fairy-tale curve (flared eaves + steep pitch)
			var pitch_y := height * pow(1.0 - abs_s, 1.32)
			var eave_lift := flare * pow(abs_s, 3.0)
			var y := pitch_y + eave_lift + z_sag * (1.0 - abs_s * 0.45)
			row.append(Vector3(x, y, z))
		grid.append(row)

	for iv in range(v_steps):
		for iu in range(u_steps):
			var p00: Vector3 = grid[iv][iu]
			var p10: Vector3 = grid[iv][iu + 1]
			var p01: Vector3 = grid[iv + 1][iu]
			var p11: Vector3 = grid[iv + 1][iu + 1]

			var u0 := float(iu) / float(u_steps) * 2.0
			var u1 := float(iu + 1) / float(u_steps) * 2.0
			var v0 := float(iv) / float(v_steps) * 2.0
			var v1 := float(iv + 1) / float(v_steps) * 2.0

			# Top surface
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

			# Underside thickness so eaves look solid from below
			var thick := Vector3(0, -0.14, 0)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00 + thick)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11 + thick)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10 + thick)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00 + thick)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01 + thick)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11 + thick)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func create_hanging_lantern() -> Node3D:
	var pivot := Node3D.new()
	pivot.add_child(_make_cyl(0.015, 0.015, 0.28, 6, mat_iron, Vector3(0, -0.14, 0)))
	pivot.add_child(_make_cyl(0.01, 0.14, 0.12, 6, mat_iron, Vector3(0, -0.30, 0)))
	pivot.add_child(_make_cyl(0.085, 0.07, 0.20, 6, mat_warm_glow, Vector3(0, -0.44, 0)))
	pivot.add_child(_make_cyl(0.09, 0.05, 0.06, 6, mat_iron, Vector3(0, -0.56, 0)))
	swaying_lanterns.append({"node": pivot, "phase": randf() * TAU})
	return pivot

func create_window_with_flowerbox() -> Node3D:
	var g := Node3D.new()
	g.add_child(_make_box(Vector3(0.76, 0.92, 0.12), mat_wood_dark))
	g.add_child(_make_box(Vector3(0.62, 0.78, 0.04), mat_warm_glow, Vector3(0, 0, 0.05)))
	g.add_child(_make_box(Vector3(0.045, 0.80, 0.05), mat_wood_dark, Vector3(0, 0, 0.065)))
	g.add_child(_make_box(Vector3(0.64, 0.045, 0.05), mat_wood_dark, Vector3(0, 0.08, 0.065)))

	# Open wooden shutters
	g.add_child(_make_box(Vector3(0.24, 0.88, 0.05), mat_wood, Vector3(-0.48, 0, 0.05), Vector3(0, 0.24, 0)))
	g.add_child(_make_box(Vector3(0.24, 0.88, 0.05), mat_wood, Vector3(0.48, 0, 0.05), Vector3(0, -0.24, 0)))

	# Flower box + blossoms
	g.add_child(_make_box(Vector3(0.86, 0.22, 0.26), mat_wood, Vector3(0, -0.52, 0.15)))
	var cols := [Color(0.97, 0.65, 0.72), Color(1.0, 0.90, 0.48), Color(1, 1, 1), Color(1.0, 0.56, 0.48)]
	for i in range(7):
		var fx := -0.30 + float(i) * 0.10
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.095; sm.height = 0.17; sm.radial_segments = 6; sm.rings = 4
		leaf.mesh = sm; leaf.material_override = mat_ivy
		leaf.position = Vector3(fx, -0.39, 0.18)
		g.add_child(leaf)

		var fl := MeshInstance3D.new()
		var fm := SphereMesh.new(); fm.radius = 0.058; fm.height = 0.11; fm.radial_segments = 6; fm.rings = 4
		fl.mesh = fm
		var fmat := StandardMaterial3D.new(); fmat.albedo_color = cols[i % cols.size()]; fmat.roughness = 0.6
		fl.material_override = fmat
		fl.position = Vector3(fx, -0.31 + randf_range(-0.02, 0.04), 0.22)
		g.add_child(fl)
	return g

func create_cozy_cottage() -> Node3D:
	var root := Node3D.new()

	# 1. Stone foundation plinth
	root.add_child(_make_box(Vector3(3.48, 0.78, 2.88), mat_stone, Vector3(0, 0.32, 0)))

	# 2. Cream plaster walls
	root.add_child(_make_box(Vector3(3.2, 2.08, 2.6), mat_plaster, Vector3(0, 1.66, 0)))

	# 3. Half-timbered oak posts & belt beams
	for cx in [-1.6, 1.6]:
		for cz in [-1.3, 1.3]:
			root.add_child(_make_box(Vector3(0.18, 2.14, 0.18), mat_wood_dark, Vector3(cx, 1.68, cz)))
	for by in [0.72, 2.64]:
		root.add_child(_make_box(Vector3(3.34, 0.14, 0.14), mat_wood_dark, Vector3(0, by, 1.31)))
		root.add_child(_make_box(Vector3(3.34, 0.14, 0.14), mat_wood_dark, Vector3(0, by, -1.31)))
		root.add_child(_make_box(Vector3(0.14, 0.14, 2.74), mat_wood_dark, Vector3(-1.61, by, 0)))
		root.add_child(_make_box(Vector3(0.14, 0.14, 2.74), mat_wood_dark, Vector3(1.61, by, 0)))

	# 4. Gable infill prism
	var gable := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(3.22, 1.72, 2.6)
	gable.mesh = pm
	gable.material_override = mat_plaster
	gable.position = Vector3(0, 3.54, 0)
	root.add_child(gable)

	# 5. Curved Fairy-tale Sagging Roof!
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = _build_curved_roof_mesh(2.28, 3.55, 2.12, 0.24, 0.24)
	roof_mi.material_override = mat_shingle_warm
	roof_mi.position = Vector3(0, 2.48, 0)
	root.add_child(roof_mi)

	# 6. Door + Porch Overhang + Stone Steps + Swinging Lantern
	root.add_child(_make_box(Vector3(0.96, 1.48, 0.18), mat_wood_dark, Vector3(-0.62, 1.42, 1.32)))
	root.add_child(_make_box(Vector3(0.78, 1.36, 0.14), mat_wood, Vector3(-0.62, 1.38, 1.36)))
	root.add_child(_make_box(Vector3(1.36, 0.12, 0.86), mat_shingle_warm, Vector3(-0.62, 2.34, 1.68), Vector3(0.24, 0, 0)))
	root.add_child(_make_box(Vector3(1.18, 0.24, 0.56), mat_stone, Vector3(-0.62, 0.12, 1.66)))
	root.add_child(_make_box(Vector3(1.02, 0.22, 0.36), mat_stone, Vector3(-0.62, 0.32, 1.54)))

	var lantern := create_hanging_lantern()
	lantern.position = Vector3(-0.08, 2.26, 1.94)
	root.add_child(lantern)

	# 7. Windows with flower boxes
	var w_front := create_window_with_flowerbox()
	w_front.position = Vector3(0.75, 1.72, 1.31)
	root.add_child(w_front)

	var w_right := create_window_with_flowerbox()
	w_right.position = Vector3(1.61, 1.72, 0)
	w_right.rotation.y = PI * 0.5
	root.add_child(w_right)

	var w_left := create_window_with_flowerbox()
	w_left.position = Vector3(-1.61, 1.72, -0.2)
	w_left.rotation.y = -PI * 0.5
	root.add_child(w_left)

	# Round attic glow window
	var attic := _make_cyl(0.30, 0.30, 0.12, 16, mat_warm_glow, Vector3(0, 3.32, 1.29))
	attic.rotation.x = PI * 0.5
	root.add_child(attic)

	# 8. Stone Chimney + Smoke Anchor
	root.add_child(_make_box(Vector3(0.68, 2.65, 0.68), mat_stone, Vector3(1.05, 3.65, -0.78)))
	root.add_child(_make_box(Vector3(0.84, 0.16, 0.84), mat_stone, Vector3(1.05, 5.0, -0.78)))
	var smoke_anchor := Node3D.new()
	smoke_anchor.position = Vector3(1.05, 5.18, -0.78)
	root.add_child(smoke_anchor)
	chimney_sources.append(smoke_anchor)

	# 9. Climbing ivy along corner
	for i in range(20):
		var t := float(i) / 20.0
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.12 + randf() * 0.06; sm.height = sm.radius * 1.8; sm.radial_segments = 6; sm.rings = 4
		leaf.mesh = sm; leaf.material_override = mat_ivy
		leaf.position = Vector3(1.64, 0.38 + t * 2.25, 0.72 + sin(t * 7.0) * 0.35)
		root.add_child(leaf)

	# Warm cottage point light
	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.70, 0.34)
	pl.light_energy = 1.6
	pl.omni_range = 9.5
	pl.position = Vector3(0.2, 2.1, 2.3)
	root.add_child(pl)
	lantern_lights.append(pl)

	return root

func create_stone_tower() -> Node3D:
	var root := Node3D.new()
	root.add_child(_make_cyl(1.38, 1.56, 1.1, 14, mat_stone, Vector3(0, 0.52, 0)))
	root.add_child(_make_cyl(1.24, 1.36, 3.6, 14, mat_stone, Vector3(0, 2.7, 0)))
	root.add_child(_make_cyl(1.44, 1.30, 0.42, 14, mat_wood_dark, Vector3(0, 4.65, 0)))
	root.add_child(_make_cyl(0.04, 1.82, 2.65, 14, mat_shingle_slate, Vector3(0, 6.12, 0)))
	root.add_child(_make_cyl(0.03, 0.05, 0.9, 6, mat_iron, Vector3(0, 7.72, 0)))

	var flag_mat := StandardMaterial3D.new(); flag_mat.albedo_color = Color(0.86, 0.42, 0.32)
	root.add_child(_make_box(Vector3(0.58, 0.24, 0.03), flag_mat, Vector3(0.30, 7.95, 0)))

	for idx in range(3):
		var ang: float = [0.0, PI * 0.65, -PI * 0.65][idx]
		var y := 3.45 if idx == 0 else 2.35
		var w := _make_box(Vector3(0.42, 0.68, 0.14), mat_wood_dark, Vector3(sin(ang) * 1.25, y, cos(ang) * 1.25), Vector3(0, ang, 0))
		root.add_child(w)
		var g := _make_box(Vector3(0.30, 0.54, 0.04), mat_warm_glow, Vector3(sin(ang) * 1.32, y, cos(ang) * 1.32), Vector3(0, ang, 0))
		root.add_child(g)

	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.72, 0.36)
	pl.light_energy = 1.3
	pl.omni_range = 8.0
	pl.position = Vector3(0, 3.4, 1.9)
	root.add_child(pl)
	lantern_lights.append(pl)

	return root

# -----------------------------------------------------------------------------
# GHIBLI PAINTERLY FOLIAGE-CARD TREE (Replaces Plastic Spheres!)
# -----------------------------------------------------------------------------
func _build_foliage_canopy_mesh(card_count: int = 34, radius: float = 1.55) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(card_count):
		# Fibonacci sphere distribution for lush, even canopy silhouette
		var phi := acos(1.0 - 2.0 * (float(i) + 0.5) / float(card_count))
		var theta := PI * (1.0 + sqrt(5.0)) * float(i)
		var dir := Vector3(sin(phi) * cos(theta), cos(phi) * 0.78, sin(phi) * sin(theta)).normalized()
		var dist := radius * (0.48 + 0.52 * randf())
		var center := dir * dist + Vector3(0, 3.05, 0)
		var card_size := randf_range(0.95, 1.45)

		# Create a quad facing outward + slight random tilt
		var up := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
		var right := up.cross(dir).normalized()
		var real_up := dir.cross(right).normalized()
		var roll := randf() * TAU
		var cr := cos(roll); var sr := sin(roll)
		var r_vec := (right * cr + real_up * sr) * (card_size * 0.5)
		var u_vec := (-right * sr + real_up * cr) * (card_size * 0.5)

		var p0 := center - r_vec - u_vec
		var p1 := center + r_vec - u_vec
		var p2 := center + r_vec + u_vec
		var p3 := center - r_vec + u_vec

		# Key Ghibli lighting trick: assign spherical outward normal to all 4 corners!
		var soft_n := (dir + Vector3(0, 0.35, 0)).normalized()
		st.set_normal(soft_n); st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_normal(soft_n); st.set_uv(Vector2(1, 1)); st.add_vertex(p1)
		st.set_normal(soft_n); st.set_uv(Vector2(1, 0)); st.add_vertex(p2)

		st.set_normal(soft_n); st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_normal(soft_n); st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_normal(soft_n); st.set_uv(Vector2(0, 0)); st.add_vertex(p3)

	return st.commit()

func create_ghibli_tree(style: String = "blossom") -> Node3D:
	var root := Node3D.new()
	var trunk := _make_cyl(0.18, 0.36, 2.4, 8, mat_wood_dark, Vector3(0, 1.15, 0))
	trunk.rotation.z = randf_range(-0.08, 0.08)
	root.add_child(trunk)

	for i in range(3):
		var a := float(i) / 3.0 * TAU + randf() * 0.4
		var br := _make_cyl(0.06, 0.14, 1.2, 6, mat_wood_dark, Vector3(cos(a) * 0.38, 2.1, sin(a) * 0.38))
		br.rotation = Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)
		root.add_child(br)

	var canopy := MeshInstance3D.new()
	canopy.mesh = _build_foliage_canopy_mesh(36, 1.65)
	match style:
		"blossom":
			canopy.material_override = mat_foliage_blossom
		"autumn":
			canopy.material_override = mat_foliage_autumn
		_:
			canopy.material_override = mat_foliage_oak
	root.add_child(canopy)
	return root

func create_stone_lantern() -> Node3D:
	var root := Node3D.new()
	root.add_child(_make_cyl(0.12, 0.18, 1.35, 6, mat_stone, Vector3(0, 0.65, 0)))
	root.add_child(_make_cyl(0.16, 0.16, 0.32, 6, mat_warm_glow, Vector3(0, 1.46, 0)))
	root.add_child(_make_cyl(0.02, 0.38, 0.30, 6, mat_stone, Vector3(0, 1.75, 0)))

	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.72, 0.34)
	pl.light_energy = 1.4
	pl.omni_range = 6.5
	pl.position = Vector3(0, 1.5, 0)
	root.add_child(pl)
	lantern_lights.append(pl)
	return root

func build_wall_segment(p1: Vector3, p2: Vector3, is_arch: bool) -> Node3D:
	var root := Node3D.new()
	var mid := (p1 + p2) * 0.5
	var length := p1.distance_to(p2)
	var yaw := atan2(p2.x - p1.x, p2.z - p1.z)
	root.position = Vector3(mid.x, minf(p1.y, p2.y), mid.z)
	root.rotation.y = yaw

	if not is_arch:
		root.add_child(_make_box(Vector3(0.46, 1.26, length + 0.18), mat_stone, Vector3(0, 0.56, 0)))
		root.add_child(_make_box(Vector3(0.56, 0.14, length + 0.24), mat_stone, Vector3(0, 1.22, 0)))
		root.add_child(_make_box(Vector3(0.58, 1.44, 0.58), mat_stone, Vector3(0, 0.66, length * 0.5)))
	else:
		var arch_w := maxf(length, 1.60)
		var half := arch_w * 0.5
		for z_off in [-half, half]:
			root.add_child(_make_box(Vector3(0.62, 1.86, 0.54), mat_stone, Vector3(0, 0.88, z_off)))
			root.add_child(_make_box(Vector3(0.72, 0.16, 0.64), mat_stone, Vector3(0, 1.82, z_off)))

		var arch_count := 9
		for i in range(arch_count):
			var t := float(i) / float(arch_count - 1)
			var theta := PI * (1.0 - t)
			var az := cos(theta) * half
			var ay := 1.75 + sin(theta) * (half * 0.88)
			var is_key := (i == arch_count / 2)
			var sz := Vector3(0.68 if is_key else 0.58, 0.44 if is_key else 0.34, 0.34)
			root.add_child(_make_box(sz, mat_stone, Vector3(0, ay, az), Vector3(-(theta - PI * 0.5), 0, 0)))

		var lantern := create_hanging_lantern()
		lantern.position = Vector3(0, 1.75 + half * 0.78, 0)
		root.add_child(lantern)

		var pl := OmniLight3D.new()
		pl.light_color = Color(1.0, 0.72, 0.34)
		pl.light_energy = 1.5
		pl.omni_range = 7.5
		pl.position = Vector3(0, 1.9, 0)
		root.add_child(pl)
		lantern_lights.append(pl)

	return root
