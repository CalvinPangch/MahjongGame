class_name TableView
extends Node3D
## The 3D table. Knows where every tile belongs for a given snapshot of the match,
## but nothing about rules. AnimationManager moves tiles between those places.

const TILE_W := 0.30
const TILE_H := 0.40
const TILE_D := 0.22
const PITCH := 0.306
const BLANK := 34.0
const BonusArt := preload("res://scripts/table/bonus_art.gd")
var bonus_rects: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
const DISCARD_COLS := 6
const DISCARD_START := 1.15
const WALL_R := 2.44
const HAND_R := 2.98
const HAND_DEPTH := 5.0 ## distance of the player's own tiles from the camera

var tiles: Array[MeshInstance3D] = []
var dice: Array[Node3D] = []
var camera: Camera3D
var _wide_eye := Vector3.ZERO
var _dice_eye := Vector3.ZERO
var dice_focus := 0.0:
	set(value):
		dice_focus = clampf(value, 0.0, 1.0)
		if camera:
			camera.position = _wide_eye.lerp(_dice_eye, dice_focus)
var selected := -1
## Screen-space placement of the player's hand, supplied by the UI (points).
var hand_area := Rect2(80, 330, 770, 90)
var split_hand := false
var top_reserve := 0.0
var side_reserve := 0.0 ## points kept clear on each side for player panels
var hand_slots: Dictionary = {} ## tile id -> Rect2 in points
var _center: Label3D
var _wind_labels: Array[Label3D] = []
var _turn_glow := MeshInstance3D.new()
var _turn := -1
var _turn_tween: Tween


func _ready() -> void:
	_build_environment()
	_build_table()
	_build_tiles()
	get_viewport().size_changed.connect(frame_camera)
	frame_camera()


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/env/studio.png")
	pano.energy_multiplier = 1.5
	sky.sky_material = pano
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("20100b")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.84
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.tonemap_white = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.90, 0.77)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-58, 38, 0)
	key.shadow_enabled = true
	key.shadow_blur = 1.6
	key.shadow_opacity = 0.86
	key.shadow_bias = 0.02
	key.shadow_normal_bias = 0.8
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 16.0
	add_child(key)
	var pool := SpotLight3D.new()
	pool.position = Vector3(0, 6.5, -0.4)
	pool.rotation_degrees = Vector3(-90, 0, 0)
	pool.spot_range = 11.0
	pool.spot_angle = 40.0
	pool.spot_angle_attenuation = 1.6
	pool.light_specular = 0.0
	pool.light_energy = 3.3
	pool.light_color = Color(1.0, 0.82, 0.56)
	add_child(pool)
	camera = Camera3D.new()
	camera.fov = 33.0
	camera.near = 0.5
	camera.far = 40.0
	add_child(camera)


func _build_table() -> void:
	var table: Node3D = load("res://assets/models/table.glb").instantiate()
	add_child(table)
	var walnut := StandardMaterial3D.new()
	walnut.albedo_texture = load("res://assets/art/walnut.webp")
	walnut.albedo_color = Color(0.67, 0.43, 0.32)
	walnut.roughness = 0.55 # satin: a gloss finish mirrored the light panel along the front edge
	walnut.metallic_specular = 0.3
	var felt := StandardMaterial3D.new()
	felt.albedo_texture = load("res://assets/art/felt.webp")
	felt.albedo_color = Color(0.96, 0.85, 0.61)
	felt.roughness = 1.0
	felt.metallic_specular = 0.1
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.86, 0.62, 0.30)
	gold.metallic = 1.0
	gold.roughness = 0.3
	var jade := StandardMaterial3D.new()
	jade.albedo_color = Color(0.39, 0.06, 0.035)
	jade.roughness = 0.16
	var by_name := {"Walnut": walnut, "Felt": felt, "Gold": gold, "Jade": jade}
	for mi: MeshInstance3D in table.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var n := mi.mesh.surface_get_material(i).resource_name
			if by_name.has(n):
				mi.set_surface_override_material(i, by_name[n])
	_build_inlay()
	# Fine gold line framing the play area.
	for s in 4:
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(7.04, 0.004, 0.014)
		line.mesh = box
		line.material_override = gold
		line.transform = _seat(s) * Transform3D(Basis(), Vector3(0, 0.002, 3.52))
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
	for mi: MeshInstance3D in [table.find_child("CenterDisc", true, false)]:
		mi.scale = Vector3(1.22, 1.0, 1.22)
	var acc: Node3D = load("res://assets/models/accessories.glb").instantiate()
	add_child(acc)
	var porcelain := ShaderMaterial.new()
	porcelain.shader = Shader.new()
	porcelain.shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
void vertex() { point = VERTEX; }
void fragment() {
	float a = atan(point.z, point.x + 0.00001);
	float h = point.y;
	float r = length(point.xz);
	float line = min(abs(h - 0.36), abs(h - 0.336));
	if (h < 0.09) { line = min(abs(r - 0.36), abs(r - 0.335)); }
	float stripe = 1.0 - smoothstep(0.007, 0.016, line);
	float vine = 1.0 - smoothstep(0.006, 0.016, abs(h - 0.22 - 0.04 * sin(a * 10.0)));
	ALBEDO = mix(vec3(0.92, 0.92, 0.85), vec3(0.02, 0.08, 0.26), max(vine, stripe));
	ROUGHNESS = 0.21;
}
"""
	for crock: MeshInstance3D in acc.find_children("*", "MeshInstance3D", true, false):
		for surface in crock.mesh.get_surface_count():
			if crock.mesh.surface_get_material(surface).resource_name == "Celadon":
				crock.set_surface_override_material(surface, porcelain)
	acc.get_node("Gaiwan").position = Vector3(4.62, 0, 1.44)
	acc.get_node("Vase").position = Vector3(-4.9, 0, -1.5)
	for i in 3:
		var d: Node3D = load("res://assets/models/die.glb").instantiate()
		d.visible = false
		add_child(d)
		dice.append(d)
	var font: Font = load("res://assets/fonts/Figtree.ttf")
	var kai: Font = load("res://assets/fonts/wenkai_subset.ttf")
	_center = _flat_label("", 78, Color(0.96, 0.88, 0.68), font)
	_center.position = Vector3(0, 0.05, 0.0)
	add_child(_center)
	for s in 4:
		var w := _flat_label("", 66, Color(0.80, 0.66, 0.40), kai)
		w.transform = _seat(s) * Transform3D(w.basis, Vector3(0, 0.05, 0.41))
		add_child(w)
		_wind_labels.append(w)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.012, 0.035)
	_turn_glow.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.36)
	_turn_glow.material_override = mat
	_turn_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn_glow.visible = false
	add_child(_turn_glow)


# Four brass key-pattern corners share one mesh and material.
func _build_inlay() -> void:
	var mesh := ImmediateMesh.new()
	var brass := StandardMaterial3D.new()
	brass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brass.albedo_color = Color("b68a4c")
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var points := PackedVector2Array([Vector2(0, 0.88), Vector2(0, 0.33), Vector2(0.33, 0.33), Vector2(0.33, 0), Vector2(0.88, 0)])
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, brass)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			for i in range(1, points.size()):
				var p := points[i - 1]
				var q := points[i]
				var low := Vector2(minf(p.x, q.x), minf(p.y, q.y)) - Vector2.ONE * 0.014
				var high := Vector2(maxf(p.x, q.x), maxf(p.y, q.y)) + Vector2.ONE * 0.014
				var b := Vector2(high.x, low.y)
				var d := Vector2(low.x, high.y)
				for v: Vector2 in [low, b, high, low, high, d]:
					mesh.surface_add_vertex(Vector3((3.66 - v.x) * sx, 0.007, (3.66 - v.y) * sz))
	mesh.surface_end()
	var inlay := MeshInstance3D.new()
	inlay.mesh = mesh
	inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inlay)


func _flat_label(text: String, size: int, color: Color, font: Font) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = 0.0041
	l.modulate = color
	l.outline_size = 0
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return l


func _build_tiles() -> void:
	var src: Node = load("res://assets/models/tile.glb").instantiate()
	var mesh: Mesh = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	src.free()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/tile.gdshader")
	mat.set_shader_parameter("faces", load("res://assets/tiles/tile_faces.png"))
	mat.set_shader_parameter("engraving", load("res://assets/tiles/tile_normal.png"))
	var bonus_mat := mat.duplicate() as ShaderMaterial
	bonus_mat.set_shader_parameter("faces", BonusArt.texture())
	for id in TileManager.MAX_TILES:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat if id < TileManager.TILE_COUNT else bonus_mat
		mi.visible = false
		add_child(mi)
		tiles.append(mi)


## Fits the table between the top edge and the player's hand for any aspect ratio.
func frame_camera() -> void:
	if camera == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var available := hand_area.position.y - top_reserve
	var top_edge := top_reserve + 0.0175 * vp.y
	var bottom_edge := hand_area.position.y - clampf((available - 300.0) * 0.6 + 27.0, 6.0, 64.0)
	var rack_center := hand_area.get_center().x
	var board_width := maxf(1.0, hand_area.size.x - 2.0 * side_reserve)
	# In a tall window use the extra space above and below the table evenly.
	var spare := maxf(0.0, bottom_edge - top_edge - board_width * 0.82)
	top_edge += spare * 0.5
	var pitch := deg_to_rad(61.0)
	var tan_v := tan(deg_to_rad(camera.fov) / 2.0)
	# World extents that must stay visible: far hand to near wall, and both side hands.
	var top := Vector3(0, 0.42, -HAND_R - 0.24)
	var bottom := Vector3(0, 0.0, WALL_R + 0.24)
	var fwd := Vector3(0, -sin(pitch), -cos(pitch))
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var dist := 6.0
	var look := Vector3.ZERO
	for i in 560:
		dist += 0.05
		# Solve the vertical pan that puts `top` at the upper edge, then test the rest.
		var eye := -fwd * dist
		var tv := top - eye
		var want := (1.0 - 2.0 * top_edge / vp.y) * tan_v * tv.dot(fwd)
		look = up * (tv.dot(up) - want)
		eye += look
		var bv := bottom - eye
		var by := bv.dot(up) / (bv.dot(fwd) * tan_v)
		var sv := Vector3(HAND_R + 0.3, 0.2, 0.6) - eye
		var sx := sv.x / (sv.dot(fwd) * tan_v * aspect)
		if by >= 1.0 - 2.0 * bottom_edge / vp.y and sx <= board_width / vp.x:
			break
	look.x = (1.0 - 2.0 * rack_center / vp.x) * dist * tan_v * aspect
	camera.basis = Basis(Vector3.RIGHT, up, -fwd)
	_wide_eye = -fwd * dist + look
	# Dolly in along the table's vertical plane. Recompute both endpoints on
	# resize, keeping the roll centred between the safe horizontal edges.
	var close_dist := maxf(4.85, 3.2 / (2.0 * tan_v * aspect))
	_dice_eye = Vector3(look.x * close_dist / dist, 0.19, 0.0) - fwd * close_dist
	camera.position = _wide_eye.lerp(_dice_eye, dice_focus)


## Local frame of a seat: +X is the player's right, +Z points out to the player.
func _seat(s: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3.ZERO)


# --- Layout ---------------------------------------------------------------

## Where every tile belongs: Array of {xf, face, shadow} indexed by tile id.
## `snap` is TurnManager.to_dict().
func layout(snap: Dictionary, reveal: Array = []) -> Array:
	var out: Array = []
	out.resize(TileManager.MAX_TILES)
	var wall: Dictionary = snap["wall"]
	var sum: int = snap["dice"][0] + snap["dice"][1] + snap["dice"][2]
	var side: int = [0, 3, 2, 1][(snap["dealer"] + sum - 1) % 4]
	var sg: bool = wall["tiles"].size() == TileManager.MAX_TILES
	var start: int = ([0, 19, 37, 56][side] if sg else side * 17) + sum
	for i in range(wall["head"], wall["tail"]):
		out[wall["tiles"][i]] = {"xf": wall_transform(i, start, sg, wall["tail"]), "face": BLANK}
	for s in 4:
		if sg:
			_layout_bonuses(s, snap["bonuses"][s], out)
		_layout_discards(s, snap, out)
		if s == 0:
			_layout_own(snap, out)
		else:
			_layout_other(s, snap, out, reveal.has(s))
	return out


func _layout_bonuses(seat: int, ids: Array, out: Array) -> void:
	var rect := bonus_rects[seat]
	var width := minf(22.0, rect.size.x / maxi(ids.size(), 1))
	for i in ids.size():
		var id: int = ids[i]
		var point := Vector2(rect.position.x + (i + 0.5) * width, rect.get_center().y)
		out[id] = {"xf": _rack_transform(point, width * 0.95, -0.06), "face": bonus_face(id), "own": true}


func bonus_face(id: int) -> float:
	return BLANK + 1.0 + (id - TileManager.TILE_COUNT)


func wall_transform(i: int, start: int, sg: bool = false, tail: int = 136) -> Transform3D:
	var stack := i / 2
	if sg:
		# 74 stacks alternate between 19 and 18 along the four rails.
		var slot := (start + stack) % 74
		var rail := (slot / 37) * 2 + int(slot % 37 >= 19)
		var count := 19 - rail % 2
		var index: int = slot - [0, 19, 37, 56][rail]
		var scale_x := 17.0 / count
		var high := i % 2 == 0 if stack * 2 + 1 < tail else false
		var offset := ((count - 1) * 0.5 - index) * PITCH * scale_x - 0.16
		var point := Vector3(offset, TILE_D * (1.5 if high else 0.5), WALL_R)
		var rotation := Basis(Vector3.RIGHT, PI).scaled(Vector3(scale_x, 1.0, 1.0))
		return _seat([0, 3, 2, 1][rail]) * Transform3D(rotation, point)
	# Supplement tiles are taken from the far end, upper tile first.
	var upper := (i % 2 == 0) if stack < 61 else (i % 2 == 1)
	var p := (start + stack) % 68
	var seat: int = [0, 3, 2, 1][p / 17]
	var k := p % 17
	var pos := Vector3((8 - k) * PITCH - 0.16, TILE_D * (1.5 if upper else 0.5), WALL_R)
	return _seat(seat) * Transform3D(Basis(Vector3.RIGHT, PI), pos)


func _layout_discards(s: int, snap: Dictionary, out: Array) -> void:
	var n := 0
	for d: Dictionary in snap["discards"][s]:
		if d["claimed"]:
			continue
		var row := mini(n / DISCARD_COLS, 2)
		var col := n - row * DISCARD_COLS
		# Tiny per-tile variation so rows look placed by hand.
		var j := float((d["tile"] * 37) % 11 - 5)
		var pos := Vector3((col - 2.5) * (PITCH + 0.004) + j * 0.0012, TILE_D * 0.5, DISCARD_START + row * (TILE_H + 0.012))
		out[d["tile"]] = {"xf": _seat(s) * Transform3D(Basis(Vector3.UP, j * 0.004), pos), "face": float(d["tile"] >> 2)}
		n += 1


func _layout_other(s: int, snap: Dictionary, out: Array, shown: bool) -> void:
	var hand: Array = snap["hands"][s]
	var melds: Array = snap["melds"][s]
	var meld_w := 0.0
	for m: Dictionary in melds:
		meld_w += 3 * PITCH + 0.08
	var separate: bool = snap["current"] == s and hand.has(snap["drawn"])
	var hand_w := hand.size() * PITCH + (0.12 if separate else 0.0)
	var total := hand_w + (meld_w + 0.18 if meld_w > 0.0 else 0.0)
	var x := -total / 2.0
	for i in hand.size():
		var id: int = hand[i]
		if separate and id == snap["drawn"]:
			x += 0.12
		var xf: Transform3D
		if shown:
			xf = Transform3D(Basis(), Vector3(x + PITCH * 0.5, TILE_D * 0.5, HAND_R))
		else:
			xf = Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.06), Vector3(x + PITCH * 0.5, TILE_H * 0.5, HAND_R))
		# Hidden faces stay blank on the mesh itself, so no camera angle can reveal them.
		out[id] = {"xf": _seat(s) * xf, "face": float(id >> 2) if shown else BLANK}
		x += PITCH
	x += 0.18
	for m: Dictionary in melds:
		_layout_meld(m, func(slot: float, lift: float, down: bool) -> Transform3D:
			return _seat(s) * Transform3D(Basis(Vector3.RIGHT, PI) if down else Basis(), Vector3(x + PITCH * (slot + 0.5), TILE_D * (0.5 + lift), HAND_R)), out)
		x += 3 * PITCH + 0.08


func _layout_meld(m: Dictionary, place: Callable, out: Array) -> void:
	var concealed: bool = m["kind"] == Meld.Kind.KONG_CONCEALED
	for i: int in m["tiles"].size():
		var id: int = m["tiles"][i]
		var top := i == 3
		out[id] = {
			"xf": place.call(1.0 if top else float(i), 1.0 if top else 0.0, concealed and (i == 0 or i == 2)),
			"face": float(id >> 2),
		}


## The player's own tiles sit on a virtual rack in front of the camera, sized in
## screen points so they stay large on every phone.
func _layout_own(snap: Dictionary, out: Array) -> void:
	var hand: Array = snap["hands"][0]
	var melds: Array = snap["melds"][0]
	var drawn: int = snap["drawn"] if snap["current"] == 0 else -1
	var order: Array = hand.filter(func(id: int) -> bool: return id != drawn)
	order.sort()
	if drawn >= 0 and hand.has(drawn):
		order.append(drawn)
	var meld_scale := 0.78
	var units := order.size() + (0.28 if drawn >= 0 else 0.0) + melds.size() * (3 * meld_scale + 0.16) + (0.3 if melds.size() > 0 else 0.0)
	# On narrow cover displays put up to seven tiles on the upper row.
	# Keep exposed sets together on the bottom row, separate from taps.
	var upper := mini(7, order.size()) if split_hand else 0
	var upper_units := upper + (0.28 if split_hand and order.size() == upper and drawn >= 0 else 0.0)
	var row_units := maxf(upper_units, units - upper_units) if split_hand else units
	var w := minf(hand_area.size.x / row_units, (hand_area.size.y - 6.0) * 0.75)
	if split_hand:
		w = minf(w, hand_area.size.y * 0.31)
	var x := hand_area.position.x + (hand_area.size.x - units * w) / 2.0
	var base_y := hand_area.end.y
	var row_gap := hand_area.size.y * 0.52
	if split_hand:
		x = hand_area.get_center().x - upper_units * w * 0.5
		base_y -= row_gap
	hand_slots.clear()
	for id: int in order:
		if split_hand and hand_slots.size() == upper:
			base_y = hand_area.end.y
			x = hand_area.get_center().x - (units - upper_units) * w * 0.5
		if id == drawn:
			x += 0.28 * w
		var h := w / 0.75
		var lift := h * (0.13 if split_hand else 0.24) if id == selected else 0.0
		out[id] = {"xf": _rack_transform(Vector2(x + w * 0.5, base_y - h * 0.5 - lift), w, -0.10), "face": bonus_face(id) if id >= TileManager.TILE_COUNT else float(id >> 2), "own": true}
		if split_hand:
			hand_slots[id] = Rect2(x, base_y - row_gap, w, row_gap)
		else:
			hand_slots[id] = Rect2(x, base_y - h - lift - 8.0, w, h + lift + 8.0)
		x += w
	if split_hand and order.size() <= upper:
		base_y = hand_area.end.y
		x = hand_area.get_center().x - (units - upper_units) * w * 0.5
	x += 0.3 * w
	for m: Dictionary in melds:
		var mw := w * meld_scale
		var mh := mw / 0.75
		var ox := x
		_layout_meld(m, func(slot: float, lift: float, down: bool) -> Transform3D:
			var c := Vector2(ox + mw * (slot + 0.5), base_y - mh * 0.5 - lift * mh * 0.42)
			var xf := _rack_transform(c, mw, -0.10, lift * 0.25)
			return xf * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO) if down else xf, out)
		for id: int in m["tiles"]:
			out[id]["own"] = true
		x += w * (3 * meld_scale + 0.16)


## A tile `width` points wide centred on a screen position, facing the camera.
func _rack_transform(screen: Vector2, width: float, tilt: float, nearer: float = 0.0) -> Transform3D:
	var vp := get_viewport().get_visible_rect().size
	var d := HAND_DEPTH - nearer
	var per_point := 2.0 * d * tan(deg_to_rad(camera.fov) / 2.0) / vp.y
	var local := Vector3((screen.x - vp.x / 2.0) * per_point, (vp.y / 2.0 - screen.y) * per_point, -d)
	var s := width * per_point / PITCH
	var b := Basis(Vector3.RIGHT, PI / 2.0 + tilt).scaled(Vector3.ONE * s)
	return camera.global_transform * Transform3D(b, local)


func set_center(wall_left: int, winds: Array, turn: int) -> void:
	_center.text = str(wall_left)
	for s in 4:
		_wind_labels[s].text = TileManager.WIND_GLYPHS[winds[s]]
		_wind_labels[s].modulate = Color(1.0, 0.45, 0.32) if winds[s] == 0 else Color(0.80, 0.66, 0.40)
	_point_to(turn)


## Carry the gold marker around the wind disc when the turn changes.
func _point_to(turn: int) -> void:
	if turn == _turn and not SettingsManager.reduced_motion:
		return
	if _turn_tween and _turn_tween.is_valid():
		_turn_tween.kill()
	var animate := _turn >= 0 and _center.visible and not SettingsManager.reduced_motion
	_turn = turn
	_turn_glow.visible = _center.visible and turn >= 0
	if turn < 0:
		return
	var start := _turn_glow.rotation.y
	var target := turn * PI * 0.5
	if not animate:
		_move_marker(target, 1.0)
		return
	var move := func(t: float) -> void:
		_move_marker(lerp_angle(start, target, t), 1.0 - 0.6 * sin(t * PI))
	_turn_tween = create_tween()
	_turn_tween.tween_method(move, 0.0, 1.0, 0.28 / SettingsManager.game_speed()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _move_marker(angle: float, width: float) -> void:
	var rot := Basis(Vector3.UP, angle)
	_turn_glow.transform = Transform3D(rot.scaled_local(Vector3(width, 1, 1)), rot * Vector3(0, 0.009, 0.83))


func show_center(on: bool) -> void:
	_center.visible = on
	_turn_glow.visible = on and _turn >= 0
	for w in _wind_labels:
		w.visible = on


func own_tile_at(point: Vector2) -> int:
	for id: int in hand_slots:
		if (hand_slots[id] as Rect2).has_point(point):
			return id
	return -1
