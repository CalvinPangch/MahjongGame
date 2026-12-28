class_name AnimationManager
extends Node
## Turns match events into motion, sound and haptics. Every method finishes with
## each tile exactly at its layout position, so animation can never desync state.

signal beat(kind: String, seat: int)

var table: TableView
var skipping := false
var _tweens: Dictionary = {}
var _placed: Array = []
var _glow_tween: Tween
var _rack_draw := -1
var _ripple: MeshInstance3D
var _ripple_tween: Tween


func speed() -> float:
	return 1.0 / SettingsManager.game_speed()


func reduced() -> bool:
	return SettingsManager.reduced_motion


func _exit_tree() -> void:
	# Leaving during a roll or reveal reuses the same camera and tile meshes.
	if is_instance_valid(table):
		_clear_dice()
		_reset_lighting()


func _clear_dice() -> void:
	table.dice_focus = 0.0
	for die in table.dice:
		die.hide()


## Snap every tile into place without animating.
func place_all(snap: Dictionary, reveal: Array = []) -> void:
	_rack_draw = snap["drawn"] if snap["current"] == 0 else -1
	if _ripple:
		_ripple.hide()
	table.show_center(true)
	_clear_dice()
	_reset_lighting()
	var lay := table.layout(snap, reveal)
	for id in lay.size():
		_kill(id)
		_apply(id, lay[id])
	_placed = lay
	highlight_discard(snap)


## A finished hand, with the winner's tiles laid open.
func place_result(snap: Dictionary) -> void:
	var r: Dictionary = snap["result"]
	if r.get("winner", -1) < 0:
		place_all(snap)
		return
	place_all(_opened(snap, r), [r["winner"]])
	table.tiles[r["tile"]].set_instance_shader_parameter("glow", 0.55)


func _opened(snap: Dictionary, r: Dictionary) -> Dictionary:
	var hand: Array = snap["hands"][r["winner"]]
	hand.erase(r["tile"])
	hand.sort()
	hand.append(r["tile"])
	snap["drawn"] = r["tile"]
	snap["current"] = r["winner"]
	return snap


func _apply(id: int, e: Variant) -> void:
	var node := table.tiles[id]
	if e == null:
		node.visible = false
		return
	node.visible = true
	node.transform = e["xf"]
	node.set_instance_shader_parameter("face", e["face"])
	node.set_instance_shader_parameter("rack", 1.0 if e.get("own", false) else 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if e.get("own", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _kill(id: int) -> void:
	if _tweens.has(id) and _tweens[id].is_valid():
		_tweens[id].kill()
	_tweens.erase(id)


enum Motion { SLIDE, LIFT, TOSS, TUCK, DEAL }

## Arcs are measured in table units. Selection and sorting use the camera's
## frame because the player's rack is held close to the lens.
func fly(id: int, to: Dictionary, dur: float, arc: float = 0.0, delay: float = 0.0, face_at: float = 0.0, motion: Motion = Motion.SLIDE) -> void:
	_kill(id)
	var node := table.tiles[id]
	if skipping or dur <= 0.0 or not node.visible:
		_apply(id, to)
		return
	if reduced():
		arc = 0.0
		motion = Motion.SLIDE
	var from := node.transform
	var target: Transform3D = to["xf"]
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := target.basis.get_rotation_quaternion()
	var s0 := from.basis.get_scale().x
	var s1 := target.basis.get_scale().x
	var camera_frame := table.camera.global_basis
	var bank := -1.0 if (target.origin - from.origin).dot(camera_frame.x) < 0.0 else 1.0
	var state := {"faced": false}
	var step := func(t: float) -> void:
		var e := 1.0 - pow(1.0 - t, 3.0)
		var u := t
		var lift := Vector3.ZERO
		var roll := 0.0
		match motion:
			Motion.LIFT:
				# Rise just beyond the picked position, then settle under the finger.
				var back := t - 1.0
				e = 1.0 + back * back * (2.5 * back + 1.5)
				lift = camera_frame.z * (0.095 * sin(PI * t))
				roll = 0.045 * sin(PI * t)
			Motion.TOSS:
				# Contact at 80%, followed by one small, vertical rebound.
				u = minf(t / 0.8, 1.0)
				e = smoothstep(0.0, 1.0, u)
				roll = bank * 0.19 * sin(PI * u)
				lift.y = 0.035 * sin(PI * maxf(0.0, (t - 0.8) / 0.2))
			Motion.DEAL:
				e = smoothstep(0.0, 1.0, t)
			Motion.TUCK:
				# Carry the kept draw in front of its neighbours as the gap closes.
				e = smoothstep(0.08, 0.92, t)
				lift = (camera_frame.z * 0.32 + camera_frame.y * 0.12) * sin(PI * t)
		var p := from.origin.lerp(target.origin, e) + lift
		p.y += arc * 4.0 * u * (1.0 - u)
		var rot := Basis(q0.slerp(q1, smoothstep(0.0, 0.85, u)))
		if roll != 0.0:
			rot = rot.rotated(camera_frame.z, roll)
		node.transform = Transform3D(rot.scaled(Vector3.ONE * lerpf(s0, s1, e)), p)
		if not state["faced"] and t >= face_at:
			state["faced"] = true
			node.set_instance_shader_parameter("face", to["face"])
	var tw := create_tween()
	_tweens[id] = tw
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(step, 0.0, 1.0, dur)
	tw.tween_callback(_apply.bind(id, to))


## Slides everything that moved to its new home.
func settle(snap: Dictionary, dur: float = 0.18, reveal: Array = [], except: Array = []) -> Array:
	var lay := table.layout(snap, reveal)
	for id in lay.size():
		if except.has(id):
			continue
		var old: Variant = _placed[id] if _placed.size() == lay.size() else null
		var now: Variant = lay[id]
		if now == null:
			_kill(id)
			_apply(id, null)
		elif old == null or not (old["xf"] as Transform3D).is_equal_approx(now["xf"]) or old["face"] != now["face"]:
			var motion := Motion.LIFT if id == table.selected else Motion.SLIDE
			fly(id, now, dur * speed(), 0.0, 0.0, 0.0, motion)
	_placed = lay
	return lay


func wait(sec: float) -> void:
	if skipping or sec <= 0.0:
		return
	var left := sec * speed()
	while left > 0.0 and not skipping:
		await get_tree().process_frame
		# SceneTree still emits process_frame when paused. Bound tweens stop.
		if not get_tree().paused:
			left -= get_process_delta_time()


func play(ev: Dictionary, snap: Dictionary) -> void:
	match ev["type"]:
		"hand_started":
			await _open_hand(snap)
		"draw", "refill":
			await _draw(ev, snap)
		"bonus":
			await _bonus(ev, snap)
		"discard":
			await _discard(ev, snap)
		"meld":
			await _meld(ev, snap)
		"kong_declared":
			beat.emit("kong", ev["seat"])
			await wait(0.35)
		"hand_over":
			await _finish(ev, snap)


func highlight_discard(snap: Dictionary) -> void:
	for t in table.tiles:
		t.set_instance_shader_parameter("glow", 0.0)
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	var lg: Array = snap["log"]
	if lg.is_empty():
		return
	var last: Dictionary = lg[-1]
	var pile: Array = snap["discards"][last["seat"]]
	if pile.is_empty() or pile[-1]["claimed"]:
		return
	var node := table.tiles[last["tile"]]
	node.set_instance_shader_parameter("glow", 1.35)
	if reduced():
		return
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_method(func(v: float) -> void: node.set_instance_shader_parameter("glow", v), 1.35, 0.72, 0.9).set_trans(Tween.TRANS_SINE)
	_glow_tween.tween_method(func(v: float) -> void: node.set_instance_shader_parameter("glow", v), 0.72, 1.35, 0.9).set_trans(Tween.TRANS_SINE)


# --- Sequences ------------------------------------------------------------

func _open_hand(snap: Dictionary) -> void:
	table.selected = -1
	_clear_dice()
	highlight_discard({"log": []})
	AudioManager.play("shuffle")
	if skipping or reduced():
		place_all(snap)
		await wait(0.5)
		return
	table.show_center(false)
	var full := snap.duplicate(true)
	full["wall"]["head"] = 0
	for s in 4:
		full["hands"][s] = []
	var wall := table.layout(full)
	for extra in range(snap["wall"]["tiles"].size(), table.tiles.size()):
		_kill(extra)
		table.tiles[extra].hide()
	await _collect_and_shuffle(wall, snap["wall"]["tiles"])
	if not skipping and not reduced():
		AudioManager.play("wall")
		var ids: Array = snap["wall"]["tiles"]
		for i in ids.size():
			var id: int = ids[i]
			fly(id, wall[id], 0.38 * speed(), 0.24 if i % 2 == 0 else 0.13, (i / 2) * 0.006 * speed())
		await wait(0.83)
	if not skipping and not reduced():
		await _roll_dice(snap["dice"])
	_clear_dice()
	if not skipping and not reduced():
		await _deal(snap, wall)
	# Always cancel pending tile flights on Skip, including during the last packet.
	place_all(snap)


## Give each tile a lane so the backs stay on the felt during the wash.
## Match the ending angles to the wall to keep the rebuild local.
func _collect_and_shuffle(wall: Array, ids: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(ids)
	var lanes: Array[Vector3] = []
	var counts := [8, 18, 27, 37, 46]
	if ids.size() == TileManager.MAX_TILES:
		counts = [9, 19, 30, 40, 50]
	for ring in counts.size():
		var count: int = counts[ring]
		var radius := 0.68 + 0.51 * ring
		var sweep := (1.0 if ring % 2 == 0 else -1.0) * (2.85 - 0.38 * ring)
		var start := rng.randf()
		for k in count:
			var angle := TAU * (k + start) / count
			lanes.append(Vector3(angle, radius + rng.randf_range(-0.025, 0.025), sweep))
	lanes.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var order := ids.duplicate()
	var angle_of := func(id: int) -> float:
		var p: Vector3 = wall[id]["xf"].origin
		return fposmod(atan2(p.x, p.z), TAU)
	order.sort_custom(func(a: int, b: int) -> bool: return angle_of.call(a) < angle_of.call(b))
	var collecting := not _placed.is_empty()
	for id: int in order:
		_kill(id)
		if not collecting or not table.tiles[id].visible:
			_apply(id, wall[id])
	# Start from the nearest part of the table, including the screen-space rack.
	var pickup := _pickup_order(order, lanes)
	var origins: Array[Transform3D] = []
	for id: int in pickup:
		origins.append(table.tiles[id].transform)
	var face_down := Basis(Vector3.RIGHT, PI)
	var wash := func(t: float) -> void:
		var spin := smoothstep(0.24, 1.0, t)
		for i in order.size():
			var lane := lanes[i]
			var angle := lane.x - (1.0 - spin) * lane.z
			var swivel := 0.075 * sin(i * 17.0 + spin * TAU)
			var pos := Vector3(sin(angle) * lane.y, 0.11, cos(angle) * lane.y)
			var pose := Transform3D(Basis(Vector3.UP, angle + swivel) * face_down, pos)
			var u := smoothstep(0.02 * (i % 5), 0.32 + 0.02 * (i % 5), t)
			if u < 1.0:
				pose = origins[i].interpolate_with(pose, u)
				pose.origin.y += sin(PI * u) * (0.18 + 0.05 * (i % 4))
			table.tiles[pickup[i]].transform = pose
	var duration := (1.65 if collecting else 1.34) * speed()
	var tw := create_tween()
	tw.tween_method(wash, 0.0, 1.0, duration)
	if collecting:
		tw.parallel().tween_callback(func() -> void:
			for id: int in order:
				var tile := table.tiles[id]
				tile.set_instance_shader_parameter("face", TableView.BLANK)
				tile.set_instance_shader_parameter("rack", 0.0)
				tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		).set_delay(duration * 0.23)
	await _finish_tween(tw, true)
	if not skipping and not reduced():
		# Once all faces are hidden, match the backs to the new shuffle.
		var poses: Array[Transform3D] = []
		for id: int in pickup:
			poses.append(table.tiles[id].transform)
		for i in order.size():
			table.tiles[order[i]].transform = poses[i]


func _pickup_order(ids: Array, lanes: Array[Vector3]) -> Array:
	var by_angle := ids.duplicate()
	var angles := {}
	var center := table.camera.unproject_position(Vector3.ZERO)
	for id: int in ids:
		var point := table.camera.unproject_position(table.tiles[id].global_position) - center
		angles[id] = fposmod(atan2(point.x, point.y), TAU)
	by_angle.sort_custom(func(a: int, b: int) -> bool: return angles[a] < angles[b])
	var slots := range(lanes.size())
	slots.sort_custom(func(a: int, b: int) -> bool:
		return fposmod(lanes[a].x - lanes[a].z, TAU) < fposmod(lanes[b].x - lanes[b].z, TAU))
	var pickup := ids.duplicate()
	for i in slots.size():
		pickup[slots[i]] = by_angle[i]
	return pickup


## The concealed wall backs are interchangeable. Assign them in draw order
## before revealing any faces so each packet leaves from adjacent stacks.
func _deal(snap: Dictionary, wall: Array) -> void:
	var final := table.layout(snap)
	var draw_order: Array = snap["wall"]["tiles"]
	var cursor := 0
	var step := 0.145
	var flight := 0.245
	var pace := speed()
	var timeline := create_tween().set_parallel()
	for round_i in 4:
		for k in 4:
			var seat: int = (snap["dealer"] + k) % 4
			var hand: Array = snap["hands"][seat]
			var packet := hand.slice(round_i * 4, round_i * 4 + 4)
			for id: int in packet:
				_apply(id, wall[draw_order[cursor]])
				cursor += 1
			var delay := (round_i * 4 + k) * step
			timeline.tween_callback(_send_packet.bind(packet, final, flight * pace)).set_delay(delay * pace)
			if seat == 0:
				timeline.tween_callback(AudioManager.play.bind("tile_%d" % (round_i % 3))).set_delay((delay + flight) * pace)
	timeline.tween_interval((15.0 * step + flight + 0.04) * pace)
	await _finish_tween(timeline, true)


func _send_packet(packet: Array, final: Array, duration: float) -> void:
	for i in packet.size():
		var id: int = packet[i]
		fly(id, final[id], duration, 0.51 if i % 2 == 0 else 0.34, 0.0, 0.42, Motion.DEAL)


func _finish_tween(tw: Tween, opening: bool = false) -> void:
	while get_tree().paused or (tw.is_valid() and tw.is_running()):
		if (skipping or (opening and reduced())) and not get_tree().paused:
			if tw.is_valid():
				tw.kill()
			return
		await get_tree().process_frame


func _later(sec: float, fn: Callable) -> void:
	if skipping:
		return
	# Bind delayed cues to this playback, including pause and cancellation.
	var cue := create_tween()
	cue.tween_interval(sec * speed())
	cue.tween_callback(fn)


const DIE_SCALE := 2.0
const DIE_UP := {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.BACK, 5: Vector3.FORWARD, 3: Vector3.RIGHT, 4: Vector3.LEFT}

## Independent throws with a shared camera move. The roll determines the
## top faces before playback. Animation never consumes the match RNG.
func _roll_dice(values: Array) -> void:
	if skipping or reduced():
		return
	AudioManager.play("dice")
	SettingsManager.haptic(12)
	var pace := speed()
	var tw := create_tween().set_parallel()
	tw.tween_property(table, "dice_focus", 1.0, 0.64 * pace).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in 3:
		var die := table.dice[i]
		var land := Vector3((i - 1) * 0.304, 0.035, -0.32 if i == 1 else 0.155)
		var travel := Vector3(0.48, 0.0, 1.16) + Vector3(land.x, 0.0, land.z) * 0.78
		var up: Vector3 = DIE_UP[values[i]]
		var heading: float = 0.48 + i * 1.25 + values[i] * 0.13
		var final := Basis(Vector3.UP, heading) * (Basis(Quaternion(up, Vector3.UP)) if up != Vector3.DOWN else Basis(Vector3.RIGHT, PI))
		var axis: Vector3 = [Vector3(-1, 0.38, 0.23), Vector3(-0.7, -0.32, 0.72), Vector3(-0.84, 0.51, 0.61)][i]
		var duration: float = [0.89, 0.81, 0.98][i]
		var restitution: float = [0.59, 0.60, 0.61][i]
		var roll := _tumble.bind(die, land, travel, final, axis.normalized(), duration, restitution)
		roll.call(0.0)
		die.show()
		tw.tween_method(roll, 0.0, 1.0, duration * pace)
	await _finish_tween(tw, true)
	if not reduced():
		await wait(0.58)
	if not skipping and not reduced():
		var back := create_tween()
		back.tween_property(table, "dice_focus", 0.0, 0.38 * speed()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _finish_tween(back, true)


func _tumble(t: float, die: Node3D, land: Vector3, travel: Vector3, final: Basis, axis: Vector3, duration: float, restitution: float) -> void:
	var remaining := 1.0 - t
	var p := land + travel * pow(remaining, 2.45)
	# Flight times shrink by restitution, so each successive bounce peaks
	# at restitution squared times the previous height, under equal gravity.
	var span := duration * (1.0 - restitution)
	var elapsed := duration * t
	while elapsed > span and span > 0.012:
		elapsed -= span
		span *= restitution
	var h := 21.0 * elapsed * maxf(0.0, span - elapsed)
	var rot := Basis(axis, 16.0 * duration * pow(remaining, 1.85)) * final
	# The mesh has a half-edge of 0.085 and a bevel radius of 0.026.
	var extent := absf(rot.x.y) + absf(rot.y.y) + absf(rot.z.y)
	var surface := smoothstep(0.60, 0.76, Vector2(p.x, p.z).length())
	p.y += h + DIE_SCALE * (0.026 + 0.059 * extent) - surface * land.y
	die.transform = Transform3D(rot.scaled(Vector3.ONE * DIE_SCALE), p)


## One reusable ring on the felt. Depth testing keeps the light below the tiles.
func _impact(point: Vector3) -> void:
	if skipping or reduced():
		return
	if not _ripple:
		_ripple = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.92
		ring.outer_radius = 1.0
		ring.rings = 48
		ring.ring_segments = 6
		_ripple.mesh = ring
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gold.albedo_color = Color("ffcf72")
		_ripple.material_override = gold
		_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ripple)
	if _ripple_tween and _ripple_tween.is_valid():
		_ripple_tween.kill()
	_ripple.global_position = table.to_global(Vector3(point.x, 0.024, point.z))
	_ripple.show()
	var expand := func(t: float) -> void:
		_ripple.scale = Vector3.ONE * lerpf(0.19, 0.52, t)
		_ripple.material_override.albedo_color.a = 0.88 * (1.0 - t)
	expand.call(0.0)
	_ripple_tween = create_tween()
	_ripple_tween.tween_method(expand, 0.0, 1.0, 0.34 * speed()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ripple_tween.tween_callback(_ripple.hide)


func _bonus(ev: Dictionary, snap: Dictionary) -> void:
	var id: int = ev["tile"]
	var lay := settle(snap, 0.18, [], [id])
	if skipping or reduced():
		_apply(id, lay[id])
		return
	var center := Vector2(table.hand_area.get_center().x, table.hand_area.position.y * 0.47)
	var reveal := {"xf": table._rack_transform(center, 56.0, -0.06, 0.6), "face": table.bonus_face(id), "own": true}
	fly(id, reveal, 0.24 * speed(), 0.18, 0.0, 0.25, Motion.DEAL)
	await wait(0.19)
	if not skipping:
		AudioManager.play("tile_1")
		beat.emit("bonus_%d" % id, ev["seat"])
	await wait(0.39)
	fly(id, lay[id], 0.28 * speed(), 0.08, 0.0, 0.0, Motion.DEAL)
	await wait(0.3)
	_kill(id)
	_apply(id, lay[id])


func _draw(ev: Dictionary, snap: Dictionary) -> void:
	var id: int = ev["tile"]
	var own: bool = ev["seat"] == 0
	_rack_draw = id if own and ev["type"] == "draw" else -1
	if own:
		AudioManager.play("draw")
	var lay := settle(snap, 0.16, [], [id])
	var duration := 0.36 if own else 0.28
	fly(id, lay[id], duration * speed(), 0.42 if own else 0.58, 0.0, 0.32, Motion.TOSS)
	await wait(duration if own or ev["type"] == "refill" else 0.21)


func _discard(ev: Dictionary, snap: Dictionary) -> void:
	var id: int = ev["tile"]
	table.selected = -1
	highlight_discard({"log": []})
	var lay := table.layout(snap)
	var landing: Transform3D = lay[id]["xf"]
	table.tiles[id].set_instance_shader_parameter("face", lay[id]["face"])
	var duration := 0.34
	fly(id, lay[id], duration * speed(), 0.48, 0.0, 0.0, Motion.TOSS)
	_later(duration * 0.8, func() -> void:
		_impact(landing.origin)
		AudioManager.play("discard_%d" % (id % 3))
		if ev["seat"] == 0:
			SettingsManager.haptic(18))
	await wait(0.12)
	var tuck: bool = _rack_draw >= 0 and _rack_draw != id and ev["seat"] == 0
	if tuck:
		fly(_rack_draw, lay[_rack_draw], 0.24 * speed(), 0.0, 0.0, 0.0, Motion.TUCK)
	settle(snap, 0.18, [], [id, _rack_draw])
	_rack_draw = -1
	await wait(0.25 if tuck else 0.23)
	highlight_discard(snap)


func _meld(ev: Dictionary, snap: Dictionary) -> void:
	table.selected = -1
	_rack_draw = -1
	var kong := String(ev["action"]).begins_with("kong")
	if ev["action"] != "kong_added": # announced before the robbing window
		beat.emit("kong" if kong else ev["action"], ev["seat"])
	highlight_discard({"log": []})
	var lay := table.layout(snap)
	var ids: Array = ev["meld"]["tiles"]
	var claimed: int = ev["meld"]["claimed"]
	for i in ids.size():
		var id: int = ids[i]
		# An upgraded pong stays put while its fourth tile drops onto the stack.
		if ev.has("added") and id != ev["added"]:
			fly(id, lay[id], 0.16 * speed())
			continue
		var cap := i == 3
		var lead := id == claimed or ev.has("added")
		var delay := 0.19 if cap else (0.0 if lead else 0.045 * (i + 1))
		var height := 0.62 if lead or cap else 0.29
		fly(id, lay[id], 0.38 * speed(), height, delay * speed(), 0.18, Motion.TOSS)
	_later(0.49 if kong else 0.34, func() -> void:
		AudioManager.play("kong" if kong else "meld")
		SettingsManager.haptic(26 if ev["seat"] == 0 else 10))
	settle(snap, 0.3, [], ids)
	await wait(0.62)


func _finish(ev: Dictionary, snap: Dictionary) -> void:
	var r: Dictionary = ev["result"]
	if r["winner"] < 0:
		beat.emit("draw", -1)
		await wait(1.0)
		return
	var w: int = r["winner"]
	var win: int = r["tile"]
	highlight_discard({"log": []})
	beat.emit("hu", w)
	SettingsManager.haptic(45 if w == 0 else 20)
	AudioManager.play("win" if w == 0 else "kong")
	table.tiles[win].set_instance_shader_parameter("glow", 0.85)
	await wait(0.35)
	var opened := _opened(snap.duplicate(true), r)
	var hand: Array = opened["hands"][w]
	var lay := settle(opened, 0.3, [w], hand)
	# Reveal in a wave, saving the winning tile for the final accent.
	var delay := 0.0
	for id: int in hand:
		if id == win:
			continue
		fly(id, lay[id], 0.36 * speed(), 0.18, delay * speed(), 0.35)
		if not reduced():
			delay += 0.038
	fly(win, lay[win], 0.48 * speed(), 0.51, delay * speed(), 0.25, Motion.TOSS)
	_later(delay + 0.38, func() -> void: AudioManager.play("wall"))
	if reduced() or skipping:
		table.tiles[win].set_instance_shader_parameter("glow", 0.55)
		await wait(0.88)
		return
	# Draw the eye across the open hand before spotlighting the last tile.
	var others := table.tiles.duplicate()
	for id: int in hand:
		others.erase(table.tiles[id])
	for meld: Dictionary in opened["melds"][w]:
		for id: int in meld["tiles"]:
			others.erase(table.tiles[id])
	var impact := delay + 0.38
	var end := impact + 0.63
	var shine := create_tween()
	var light := func(t: float) -> void:
		var dim := 0.78 * smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(end - 0.32, end, t))
		for tile in others:
			tile.set_instance_shader_parameter("dim", dim)
		for i in hand.size() - 1:
			var d := absf(t - (i * 0.038 + 0.30))
			table.tiles[hand[i]].set_instance_shader_parameter("glow", 0.68 * (1.0 - smoothstep(0.0, 0.16, d)))
		var peak := 0.85 + 0.85 * smoothstep(impact - 0.15, impact, t)
		table.tiles[win].set_instance_shader_parameter("glow", lerpf(peak, 0.55, smoothstep(impact, end, t)))
	shine.tween_method(light, 0.0, end, end * speed())
	await _finish_tween(shine)
	_reset_lighting()
	table.tiles[win].set_instance_shader_parameter("glow", 0.55)


func _reset_lighting() -> void:
	for tile in table.tiles:
		tile.set_instance_shader_parameter("dim", 0.0)
