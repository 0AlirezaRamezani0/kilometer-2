class_name GauntletCollisionBuilder
extends RefCounted

## Builds the banked-ribbon collider for the Gauntlet track from the surveyed
## centreline (GauntletTrackData). The cross-section follows the measured
## profile: flat bottom (Y ~0.30), shoulders rising to Y 1.22, safety walls
## rising at offsets -9.735/+10.679 (WALL_OFFSET 10.148; survey profile
## x TRACK_SCALE). Triangles are emitted in
## both windings so the ribbon collides from either side; the debug mesh
## reuses the same faces.

static func _ribbon_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	var rights := GauntletTrackData.dense_rights()
	var points := GauntletTrackData.dense_points()
	var n := points.size()
	var profile_n := GauntletTrackData.PROFILE_OFFSETS.size()
	for i in range(n):
		var j := (i + 1) % n
		var pi: Vector3 = points[i]
		var pj: Vector3 = points[j]
		var ri: Vector3 = rights[i]
		var rj: Vector3 = rights[j]
		for k in range(profile_n - 1):
			var a := pi + ri * GauntletTrackData.PROFILE_OFFSETS[k]
			a.y = GauntletTrackData.PROFILE_Y[k]
			var b := pi + ri * GauntletTrackData.PROFILE_OFFSETS[k + 1]
			b.y = GauntletTrackData.PROFILE_Y[k + 1]
			var c := pj + rj * GauntletTrackData.PROFILE_OFFSETS[k]
			c.y = GauntletTrackData.PROFILE_Y[k]
			var d := pj + rj * GauntletTrackData.PROFILE_OFFSETS[k + 1]
			d.y = GauntletTrackData.PROFILE_Y[k + 1]
			faces.append_array(PackedVector3Array([a, c, b, b, c, d, a, b, c, b, d, c]))
	return faces


static func build_collision() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "GauntletCollision"
	body.collision_layer = 1  # L1: drivable ribbon (cars + camera)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_ribbon_faces())
	var node := CollisionShape3D.new()
	node.name = "BankedRibbon"
	node.shape = shape
	body.add_child(node)
	return body


## Profile height (absolute Y) at a lateral offset, interpolated from the
## measured cross-section.
static func _profile_y(lat: float) -> float:
	var offs: Array = GauntletTrackData.PROFILE_OFFSETS
	var ys: Array = GauntletTrackData.PROFILE_Y
	if lat <= float(offs[0]):
		return float(ys[0])
	for i in range(offs.size() - 1):
		if lat >= float(offs[i]) and lat <= float(offs[i + 1]):
			var t: float = (lat - float(offs[i])) / (float(offs[i + 1]) - float(offs[i]))
			return lerpf(float(ys[i]), float(ys[i + 1]), t)
	return float(ys[ys.size() - 1])


## World point on/above the ribbon profile at track coordinates (s, lat).
static func _surf_point(s: float, lat: float, h_above: float) -> Vector3:
	var fr: Dictionary = GauntletTrackData.point_at(s)
	var p: Vector3 = (fr["point"] as Vector3) + (fr["right"] as Vector3) * lat
	p.y = _profile_y(lat) + h_above
	return p


## Appends one quad (corners in loop order p00-p01-p11-p10) in both windings
## so the surface collides from either side, like the ribbon.
static func _quad(faces: PackedVector3Array, p00: Vector3, p01: Vector3, p11: Vector3, p10: Vector3) -> void:
	faces.append_array(PackedVector3Array([p00, p01, p11, p00, p11, p10, p00, p11, p01, p00, p10, p11]))


## Prism for one ramp: [s0, s1, lat0, lat1, height]. Descending ramps have
## their vertical face at s0; the jump ramp rises from s0 and drops at s1.
static func _ramp_faces(faces: PackedVector3Array, ramp: Array, ascending: bool) -> void:
	var s0: float = float(ramp[0])
	var s1: float = float(ramp[1])
	var lat0: float = float(ramp[2]) + 0.15
	var lat1: float = float(ramp[3]) - 0.15
	var h: float = float(ramp[4])
	var fracs: Array[float] = [0.0, 0.34, 0.67, 1.0]
	var heights: Array[float] = []
	if ascending:
		heights = [0.03 * h, 0.36 * h, 0.68 * h, 1.0 * h]
	else:
		heights = [1.0 * h, 0.68 * h, 0.36 * h, 0.03 * h]
	var lat_segs := 4
	var bot: Array = []
	var top: Array = []
	for si in range(fracs.size()):
		var s: float = lerpf(s0, s1, fracs[si])
		var brow: Array = []
		var trow: Array = []
		for li in range(lat_segs + 1):
			var lat: float = lerpf(lat0, lat1, float(li) / float(lat_segs))
			brow.append(_surf_point(s, lat, 0.0))
			trow.append(_surf_point(s, lat, heights[si]))
		bot.append(brow)
		top.append(trow)
	for si in range(fracs.size() - 1):
		for li in range(lat_segs):
			_quad(faces, top[si][li], top[si][li + 1], top[si + 1][li + 1], top[si + 1][li])
		_quad(faces, bot[si][0], top[si][0], top[si + 1][0], bot[si + 1][0])
		_quad(faces, bot[si][lat_segs], bot[si + 1][lat_segs], top[si + 1][lat_segs], top[si][lat_segs])
	var hi_si: int = fracs.size() - 1 if ascending else 0
	var lo_si: int = 0 if ascending else fracs.size() - 1
	for li in range(lat_segs):
		_quad(faces, bot[hi_si][li], bot[hi_si][li + 1], top[hi_si][li + 1], top[hi_si][li])
		_quad(faces, bot[lo_si][li], top[lo_si][li], top[lo_si][li + 1], bot[lo_si][li + 1])


## Drivable surfaces over the three crowned spine bands (measured grids).
static func _spine_faces(faces: PackedVector3Array) -> void:
	for band_name in GauntletSpineData.BANDS.keys():
		var band: Array = GauntletSpineData.BANDS[band_name]
		var s0: float = float(band[0])
		var lat0: float = float(band[1])
		var rows: int = int(band[2])
		var cols: int = int(band[3])
		var data: PackedFloat32Array = band[4]
		for i in range(rows - 1):
			for j in range(cols - 1):
				var h00: float = data[i * cols + j]
				var h01: float = data[i * cols + j + 1]
				var h10: float = data[(i + 1) * cols + j]
				var h11: float = data[(i + 1) * cols + j + 1]
				if maxf(maxf(h00, h01), maxf(h10, h11)) < 0.02:
					continue
				var s_i: float = s0 + float(i) * GauntletSpineData.S_STEP
				var s_j: float = s0 + float(i + 1) * GauntletSpineData.S_STEP
				var l_j: float = lat0 + float(j) * GauntletSpineData.L_STEP
				var l_k: float = lat0 + float(j + 1) * GauntletSpineData.L_STEP
				_quad(faces, _surf_point(s_i, l_j, h00), _surf_point(s_i, l_k, h01), _surf_point(s_j, l_k, h11), _surf_point(s_j, l_j, h10))


## Solid colliders for the on-road props measured from the GLB art: ramp
## prisms and spine crowns as one concave shape, crate stacks as boxes.
## (GauntletPropData / GauntletSpineData hold the measurements.)
static func build_prop_collision() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "GauntletPropCollision"
	body.collision_layer = 1  # L1: on-road props (cars + camera)
	var faces := PackedVector3Array()
	for ramp_v in GauntletPropData.RAMPS_DESC:
		_ramp_faces(faces, ramp_v, false)
	for ramp_v in GauntletPropData.RAMPS_ASC:
		_ramp_faces(faces, ramp_v, true)
	_spine_faces(faces)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "RampsAndSpines"
	node.shape = shape
	body.add_child(node)
	var inset := 0.18
	for crate_v in GauntletPropData.CRATES:
		var crate: Array = crate_v
		var s0: float = float(crate[0]) + inset
		var s1: float = float(crate[1]) - inset
		var lat0: float = float(crate[2]) + inset
		var lat1: float = float(crate[3]) - inset
		var h: float = float(crate[4])
		var s_mid: float = (s0 + s1) * 0.5
		var lat_mid: float = (lat0 + lat1) * 0.5
		var fr: Dictionary = GauntletTrackData.point_at(s_mid)
		var origin: Vector3 = (fr["point"] as Vector3) + (fr["right"] as Vector3) * lat_mid
		origin.y = _profile_y(lat_mid) + h * 0.5 - 0.06
		var tangent: Vector3 = fr["tangent"]
		var cs := CollisionShape3D.new()
		cs.name = "CrateStack"
		var bs := BoxShape3D.new()
		bs.size = Vector3(lat1 - lat0, h, s1 - s0)
		cs.shape = bs
		cs.transform = Transform3D(Basis.looking_at(tangent, Vector3.UP), origin)
		body.add_child(cs)
	return body


## Bridge/tunnel windows in CURRENT track coordinates (the three
## underpass sections where the GLB art carries decks, abutments and
## tunnel walls). Used by the wedge-prune and the bridge-art collider.
const BRIDGE_WINDOWS: Array = [
	[786.8, 846.8],
	[436.8, 496.8],
	[294.8, 356.8],
]


static func _in_bridge_window(s: float) -> bool:
	for w_v in BRIDGE_WINDOWS:
		var w: Array = w_v
		if s >= float(w[0]) and s <= float(w[1]):
			return true
	return false


static func _window_box(s0: float, s1: float) -> AABB:
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for ss in [s0, (s0 + s1) * 0.5, s1]:
		for ll in [-11.0, 11.0]:
			var pp: Vector3 = GauntletTrackData.pose_at(ss, ll).origin
			lo = lo.min(pp)
			hi = hi.max(pp)
	lo.y = GauntletTrackData.FLAT_Y - 1.5
	hi.y = GauntletTrackData.FLAT_Y + 5.0
	lo -= Vector3(4.0, 0.0, 4.0)
	hi += Vector3(4.0, 0.0, 4.0)
	return AABB(lo, hi - lo)


## The GLB carries a custom "WedgeRepairPatches" mesh (floor patches at
## the three bridge underpasses, covering art holes). Its low triangles
## are load-bearing visuals and stay; but several triangles bulge up to
## ~1.3 m above the road as smooth grey lumps that block the lane under
## each bridge. Rebuilds the mesh without the offending triangles
## (centroid inside a bridge window AND >0.45 m above the ribbon
## profile). Returns the number of triangles dropped.
static func prune_wedge_lumps(track_root: Node) -> int:
	var wedge := track_root.get_node_or_null("WedgeRepairPatches") as MeshInstance3D
	if wedge == null or wedge.mesh == null:
		return 0
	var gt: Transform3D = wedge.global_transform
	var old_mesh: Mesh = wedge.mesh
	var new_mesh := ArrayMesh.new()
	var dropped := 0
	for si in range(old_mesh.get_surface_count()):
		var arrs: Array = old_mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var indexed: bool = idx.size() > 0
		var tri_count: int = (idx.size() / 3) if indexed else (verts.size() / 3)
		var keep_idx: Array[int] = []
		for t in range(tri_count):
			var i0: int = idx[t * 3] if indexed else t * 3
			var i1: int = idx[t * 3 + 1] if indexed else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if indexed else t * 3 + 2
			var cen: Vector3 = (gt * verts[i0] + gt * verts[i1] + gt * verts[i2]) / 3.0
			var nd: Dictionary = GauntletTrackData.nearest_on_track(cen)
			var sw: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var latw: float = float(nd["lateral"])
			if _in_bridge_window(sw) and cen.y > _profile_y(latw) + 0.45:
				dropped += 1
				continue
			keep_idx.append(i0)
			keep_idx.append(i1)
			keep_idx.append(i2)
		var out_arrs: Array = []
		out_arrs.resize(Mesh.ARRAY_MAX)
		if indexed:
			for a in range(Mesh.ARRAY_MAX):
				out_arrs[a] = arrs[a]
			var new_idx := PackedInt32Array()
			for vi in keep_idx:
				new_idx.append(vi)
			out_arrs[Mesh.ARRAY_INDEX] = new_idx
		else:
			for a in range(Mesh.ARRAY_MAX):
				var src: Variant = arrs[a]
				if src == null:
					continue
				if src is PackedVector3Array:
					var dst := PackedVector3Array()
					for vi in keep_idx:
						dst.append(src[vi])
					out_arrs[a] = dst
				elif src is PackedVector2Array:
					var dst2 := PackedVector2Array()
					for vi in keep_idx:
						dst2.append(src[vi])
					out_arrs[a] = dst2
				elif src is PackedColorArray:
					var dst3 := PackedColorArray()
					for vi in keep_idx:
						dst3.append(src[vi])
					out_arrs[a] = dst3
				elif src is PackedFloat32Array:
					var dst4 := PackedFloat32Array()
					for vi in keep_idx:
						dst4.append(src[vi])
					out_arrs[a] = dst4
		new_mesh.add_surface_from_arrays(old_mesh.surface_get_primitive_type(si), out_arrs)
		var mat: Material = old_mesh.surface_get_material(si)
		if mat != null:
			new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, mat)
	wedge.mesh = new_mesh
	return dropped


## Real colliders for the bridge-portal art that protrudes into the
## ribbon corridor: tunnel side walls (closer than the ribbon walls),
## abutment blocks and portal pillars. Collects GLB triangles inside
## the bridge windows whose centroid sits >0.35 m above the ribbon
## profile at |lat| > 3.8 (i.e. surfaces a car would visually clip
## through today), below the deck underside, and emits them as a
## double-winding concave shape. The low wedge floor patches are
## excluded (the ribbon already covers them).
static func build_bridge_art_collision(track_root: Node) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "BridgeArtCollision"
	body.collision_layer = 2  # L2: bridge pillars/abutments (cars + camera)
	var faces := PackedVector3Array()
	var boxes: Array[AABB] = []
	for w_v in BRIDGE_WINDOWS:
		var w: Array = w_v
		boxes.append(_window_box(float(w[0]), float(w[1])))
	var stack: Array[Node] = [track_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.visible and mi.name != "WedgeRepairPatches":
				_collect_protrusions(mi, boxes, faces)
		for ch in n.get_children():
			stack.append(ch)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "BridgeProtrusions"
	node.shape = shape
	body.add_child(node)
	return body


static func _collect_protrusions(mi: MeshInstance3D, boxes: Array[AABB], faces: PackedVector3Array) -> void:
	var gt: Transform3D = mi.global_transform
	var ga: AABB = gt * mi.get_aabb()
	var relevant := false
	for bx in boxes:
		if ga.intersects(bx):
			relevant = true
			break
	if not relevant:
		return
	var mesh: Mesh = mi.mesh
	for si in range(mesh.get_surface_count()):
		var arrs: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var indexed: bool = idx.size() > 0
		var tri_count: int = (idx.size() / 3) if indexed else (verts.size() / 3)
		for t in range(tri_count):
			var i0: int = idx[t * 3] if indexed else t * 3
			var i1: int = idx[t * 3 + 1] if indexed else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if indexed else t * 3 + 2
			var w0: Vector3 = gt * verts[i0]
			var w1: Vector3 = gt * verts[i1]
			var w2: Vector3 = gt * verts[i2]
			var cen: Vector3 = (w0 + w1 + w2) / 3.0
			var in_box := false
			for bx in boxes:
				if bx.has_point(cen):
					in_box = true
					break
			if not in_box:
				continue
			var nd: Dictionary = GauntletTrackData.nearest_on_track(cen)
			var sw: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var latw: float = float(nd["lateral"])
			if not _in_bridge_window(sw):
				continue
			if absf(latw) <= 3.8:
				continue
			if cen.y < _profile_y(latw) + 0.35 or cen.y > GauntletTrackData.FLAT_Y + 2.25:
				continue
			faces.append_array(PackedVector3Array([w0, w1, w2, w0, w2, w1]))


## Wing rule v2 (Phase 6): low geometry crossing the lane inside a bridge
## window -- portal wings and diagonal fin sheets whose undersides hang
## ~1.07-1.9 m over the road. Cars must pass UNDER them (they used to
## clip roofs), but the chase camera must not fly through the art, so this
## goes to a camera-only body on layer 4 (car masks exclude 4; the camera
## rig mask is 7 = L1+L2+L4). Classification: centroid 0.35..2.2 m above
## the cross-section profile AND |lat| <= LANE_LIMIT (lane-crossing).
static func build_wing_camera_collision(track_root: Node) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "WingCameraCollision"
	body.collision_layer = 4  # L4: camera-only
	var boxes: Array[AABB] = []
	for w_v in BRIDGE_WINDOWS:
		var w: Array = w_v
		boxes.append(_window_box(float(w[0]), float(w[1])))
	var faces := PackedVector3Array()
	var stack: Array[Node] = [track_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.visible and mi.name != "WedgeRepairPatches":
				_collect_wings(mi, boxes, faces)
		for ch in n.get_children():
			stack.append(ch)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "PortalWings"
	node.shape = shape
	body.add_child(node)
	return body


static func _collect_wings(mi: MeshInstance3D, boxes: Array[AABB], faces: PackedVector3Array) -> void:
	var gt: Transform3D = mi.global_transform
	var ga: AABB = gt * mi.get_aabb()
	var relevant := false
	for bx in boxes:
		if ga.intersects(bx):
			relevant = true
			break
	if not relevant:
		return
	var mesh: Mesh = mi.mesh
	for si in range(mesh.get_surface_count()):
		var arrs: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var indexed: bool = idx.size() > 0
		var tri_count: int = (idx.size() / 3) if indexed else (verts.size() / 3)
		for t in range(tri_count):
			var i0: int = idx[t * 3] if indexed else t * 3
			var i1: int = idx[t * 3 + 1] if indexed else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if indexed else t * 3 + 2
			var w0: Vector3 = gt * verts[i0]
			var w1: Vector3 = gt * verts[i1]
			var w2: Vector3 = gt * verts[i2]
			var cen: Vector3 = (w0 + w1 + w2) / 3.0
			var in_box := false
			for bx in boxes:
				if bx.has_point(cen):
					in_box = true
					break
			if not in_box:
				continue
			var nd: Dictionary = GauntletTrackData.nearest_on_track(cen)
			var sw: float = GauntletTrackData.wrap_progress(float(nd["progress"]))
			var latw: float = float(nd["lateral"])
			if not _in_bridge_window(sw):
				continue
			if absf(latw) > GauntletTrackData.LANE_LIMIT:
				continue
			var excess: float = cen.y - _profile_y(latw)
			if excess <= 0.35 or excess >= 2.2:
				continue
			# Phase 7 roofline rule: triangles BELOW every car roof
			# (road + deck + 1.95; tallest roof Megan 1.705 + margin)
			# intersect the vehicle envelope itself. Cars drill them at
			# full restored size (the pre-wipe "pass under by rule"
			# held only for the x0.55 cars), and an L4 collider there
			# pinned the chase camera at arm-floor inside the fin band
			# (probe: camera at 0.5 m, penetration unavoidable). Only
			# art STRICTLY above the roofline stays camera-solid — the
			# sweep + endpoint candidate check then keep the camera
			# under it. Below-roofline scrims keep no collider at all
			# (not L2: they are in-lane), so nothing invisible blocks
			# either vehicle.
			if cen.y <= GauntletTrackData.FLAT_Y + GauntletTrackData.deck_lift_at(sw) + 1.95:
				continue
			faces.append_array(PackedVector3Array([w0, w1, w2, w0, w2, w1]))


## Transparent copy of the collider surface for the Collision Inspector.
static func build_debug_mesh() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := _ribbon_faces()
	for v in faces:
		st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "CollisionDebugRibbon"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.30)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Hides only the huge skybox shells (global AABB wider than 400 m on X or Z),
## identified from the GLB survey as nodes Object_208/209/210. Returns names.
static func hide_sky_shells(track_root: Node) -> Array[String]:
	var hidden: Array[String] = []
	var stack: Array[Node] = [track_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var ga := _global_aabb(mi)
			if ga.size.x > 400.0 or ga.size.z > 400.0:
				mi.visible = false
				hidden.append(mi.name)
		for c in node.get_children():
			stack.append(c)
	return hidden


static func _global_aabb(mi: MeshInstance3D) -> AABB:
	var a := mi.get_aabb()
	var t := mi.global_transform
	var out := AABB()
	var first := true
	for ix in [0.0, 1.0]:
		for iy in [0.0, 1.0]:
			for iz in [0.0, 1.0]:
				var c: Vector3 = t * Vector3(lerpf(a.position.x, a.end.x, ix), lerpf(a.position.y, a.end.y, iy), lerpf(a.position.z, a.end.z, iz))
				if first:
					out = AABB(c, Vector3.ZERO)
					first = false
				else:
					out = out.expand(c)
	return out
