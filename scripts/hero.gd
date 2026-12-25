extends CharacterBody3D
## The playable hero: free 3D movement relative to the camera.

const MeshLib = preload("res://scripts/mesh_lib.gd")
const HeroRig = preload("res://scripts/hero_rig.gd")
const RUN := 6.5
const GRAV := 32.0
const JUMP := 12.5
const TWIRL_JUMP := 14.5

signal died
signal reached_goal
signal hud_changed
signal fired(pos: Vector3, dir: Vector3, shot: String, straight: bool)

var stage: Node3D
var kind := "runner"       # "runner" or "puff"
var enemies: Node3D        # set by the stage so Puff can inhale them
# Puff only
var flaps := 0             # air flaps used since leaving the ground (6 at most)
var puffed := false        # puffed up and floating
var inhaling := false
var mouthful := ""         # the kind of enemy held in the mouth
var _puff: Node3D
var _puff_t := 0.0
# hero kits (Parts.HERO_KITS)
var kit := {}
var air_jumps := 0         # extra jumps left in the air
var dash_t := 0.0          # ground dash in progress
var _dash_dir := Vector3.ZERO
var slash_n := 0           # which stroke of the three-hit combo (1-3), 0 = none yet
var slash_t := 0.0         # time into the current stroke; < 0 when not slashing
var _slash_hit := true
var _combo_t := 0.0
var shoot_t := 0.0         # arm stays aimed for a moment after a shot
var _arc: Node3D
var bat := false           # Noct flying as a bat
var bat_left := 3.0        # seconds of bat flight left until the next landing
var ball := false          # Nova rolled into a ball
var spinning := false      # Nova's spin jump: knocks out what it touches
var bomb_pop := false      # a bomb just threw the ball into the air
var guard_t := 0.0         # can't be hurt for a moment (backdash)
var _back := false         # the dash in progress is a backdash
var _bat_node: Node3D
var _ball_roll := 0.0
var _bat_t := 0.0
var _ball_node: Node3D
const SLASH_LEN := [0.0, 0.3, 0.34, 0.5]
const SLASH_HIT := [0.0, 0.1, 0.1, 0.2]
const SLASH_CLIP := ["", "ual_slash_a", "ual_slash_b", "ual_dash_slash"]
const SLASH_CLIP_HIT := [0.0, 0.2667, 0.2667, 0.3333]
var cam_yaw := 0.0
var power := 0            # 0 small, 1 grown, 2 ember, 3 frost
var charge := 0.0         # how long Fire has been held; past CHARGE_TIME the shot flies straight
const CHARGE_TIME := 0.45
var coins := 0
var keys := {}
var rift_cd := 0.0
var swimming := false     # true while the hero's middle is in water
var holder = null         # set while a claw or a tube is carrying the hero
var climbing := false
var shield_t := 0.0       # seconds of shield left: nothing hurts, enemies are knocked out on touch
var gliding := false
var ladder_cd := 0.0
var twirling := 0.0        # above 0 for the whole time a twirl is in the air
var float_t := 0.0         # how long the twirl still slows the fall
var twirl_air_ready := true
var pounding := false
# classic 3D-platformer moves
var crouching := false     # holding Pound on the ground
var move := ""             # the special jump in progress: "long", "backflip", "sideflip" or "triple"
var jump_chain := 0        # 1 after a jump, 2 after a double jump - the next timed jump goes higher
var _chain_t := 0.0        # the short moment after landing when the next jump in the chain counts
var _skid_t := 0.0         # just after slamming the stick the other way
var _skid_dir := Vector3.ZERO
var _was_floor := true
var _move_t := 0.0         # time since the special jump began (drives the flip)
var pound_stall := 0.0
var invuln := 0.0
var stomp_grace := 0.0
var fire_cd := 0.0
var facing := 0.0
var dead := false
var won := false
var _jump_buf := 0.0
var _coyote := 0.0
var _jump_cut := true
var _spin := 0.0
var _shape: CapsuleShape3D
var _col: CollisionShape3D
var _model: Node3D
var _anim: AnimationPlayer
var _shadow: MeshInstance3D
var _pivot: Node3D
var _snd := {}
var _rig: Node3D

func _ready() -> void:
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.3
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.3
	_col = CollisionShape3D.new()
	_col.shape = _shape
	add_child(_col)
	_pivot = Node3D.new()
	add_child(_pivot)
	kit = Parts.HERO_KITS.get(kind, {})
	slash_t = -1.0
	if kind == "puff":
		_puff = MeshLib.prop("puff_hero")
		_pivot.add_child(_puff)
	elif HeroRig.available():
		_rig = HeroRig.new()
		_pivot.add_child(_rig)
		if not _rig.setup():
			_rig.queue_free()
			_rig = null
		elif not kit.is_empty():
			_rig.dress(kit.get("tint"), String(kit.get("gear", "")), kit.get("cape"))
	if kit.get("bat", false):
		_bat_node = MeshLib.prop("bat_form")
		_bat_node.visible = false
		_pivot.add_child(_bat_node)
	if kit.get("ball", false):
		_ball_node = MeshLib.prop("ball_form")
		_ball_node.visible = false
		_pivot.add_child(_ball_node)
	var scn: PackedScene = load("res://assets/character.glb") if _rig == null and _puff == null else null
	if scn != null:
		_model = scn.instantiate()
		_pivot.add_child(_model)
		_model.rotation.y = PI / 2   # model faces +Z; our forward is +X
		_anim = _find_anim(_model)
	_shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.orientation = PlaneMesh.FACE_Y
	_shadow.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.55))
	gr.set_color(1, Color(0, 0, 0, 0))
	g.gradient = gr
	sm.albedo_texture = g
	_shadow.material_override = sm
	_shadow.top_level = true
	add_child(_shadow)
	_apply_size()

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r != null:
			return r
	return null

func sfx(s: String) -> void:
	Sfx.play(s)

func height() -> float:
	return 1.0 if power == 0 else 1.5

func _apply_size() -> void:
	var h := height()
	_shape.height = h
	_col.position.y = h * 0.5
	if _puff != null:
		_puff.scale = Vector3.ONE * h
	if _rig != null:
		_rig.set_size(h * 1.02)
	if _model != null:
		_model.scale = Vector3.ONE * (1.9 if power == 0 else 2.8)
	hud_changed.emit()

func set_power(p: int) -> void:
	power = p
	_apply_size()

func jump_cut_off() -> void:
	_jump_cut = false

func feet() -> Vector3:
	return global_position

func _cell_below() -> Vector3i:
	return stage.cell_of(global_position + Vector3(0, -0.2, 0))

var sliding := false
## True while standing on snow that is steep enough to slide down.
func _snow_slide() -> bool:
	sliding = is_on_floor() and stage.terrain != null and get_floor_normal().y < 0.99 and stage.terrain.snow_at(global_position.x, global_position.z) and global_position.y - stage.terrain.height_at(global_position.x, global_position.z) < 0.5
	return sliding

func _physics_process(dt: float) -> void:
	if dead or won:
		return
	if holder != null:
		invuln = maxf(0.0, invuln - dt)
		twirling = 0.0
		pounding = false
		velocity = Vector3.ZERO
		return
	invuln = maxf(0.0, invuln - dt)
	stomp_grace = maxf(0.0, stomp_grace - dt)
	fire_cd = maxf(0.0, fire_cd - dt)
	rift_cd = maxf(0.0, rift_cd - dt)
	ladder_cd = maxf(0.0, ladder_cd - dt)
	if shield_t > 0.0 and shield_t - dt <= 0.0:
		sfx("shield_end")
		hud_changed.emit()
	shield_t = maxf(0.0, shield_t - dt)
	float_t = maxf(0.0, float_t - dt)
	_jump_buf = maxf(0.0, _jump_buf - dt)
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = 0.1
		twirl_air_ready = true
		twirling = 0.0
		flaps = 0
		puffed = false
		air_jumps = int(kit.get("air_jumps", 0))
		bat = false
		bat_left = 3.0
		if not _was_floor:
			_chain_t = 0.2          # landed: a jump right now carries on the chain
			move = ""
		else:
			_chain_t = maxf(0.0, _chain_t - dt)
			if _chain_t <= 0.0:
				jump_chain = 0
	else:
		_coyote = maxf(0.0, _coyote - dt)
		_move_t += dt
	_was_floor = on_floor
	_skid_t = maxf(0.0, _skid_t - dt)
	var mv := Ctl.get_move()
	if mv.length() > 1.0:
		mv = mv.normalized()
	var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, cam_yaw)
	var below: String = stage.part_at(_cell_below())
	var icy: bool = on_floor and below != "" and Parts.DEFS[below].get("icy", false)
	var hv := Vector3(velocity.x, 0, velocity.z)
	var vy := velocity.y
	var mid: Vector3i = stage.cell_of(global_position + Vector3(0, height() * 0.5, 0))
	var wet: bool = stage.wet(mid)
	if wet != swimming:
		swimming = wet
		sfx("splash")
		if wet:
			pounding = false
			vy = maxf(vy, -6.0)
	crouching = on_floor and Ctl.held["pound"] and not pounding and not swimming
	if on_floor and not crouching and hv.length() > 4.5 and dir.length() > 0.5 and dir.normalized().dot(hv.normalized()) < -0.6:
		_skid_t = 0.25             # stick slammed the other way: a jump now is a side flip
		_skid_dir = dir.normalized()
	dash_t = maxf(0.0, dash_t - dt)
	guard_t = maxf(0.0, guard_t - dt)
	if dash_t <= 0.0:
		_back = false
	ball = crouching and kit.get("ball", false)
	spinning = move == "spin" and not on_floor and not pounding
	if spinning and enemies != null:
		for e in enemies.get_children():
			if e.has_method("hit_by") and e.alive and e.get("kind") != "boss" and (e.global_position + Vector3(0, 0.4, 0)).distance_to(global_position + Vector3(0, height() * 0.5, 0)) < 1.05:
				e.hit_by("blast")
	# bat form: after the second jump, keep Jump held to fly
	if kit.get("bat", false) and not on_floor and air_jumps == 0 and Ctl.held["jump"] and vy < 2.0 and bat_left > 0.0 and not pounding and not swimming:
		if not bat:
			sfx("flap")
		bat = true
	elif bat:
		bat = false
	if bat:
		bat_left -= dt
		hv = hv.move_toward(dir * 7.5, 30.0 * dt)
	elif pounding:
		hv = Vector3.ZERO
		dash_t = 0.0
	elif dash_t > 0.0 and on_floor:
		hv = _dash_dir * 12.0                            # a ground dash holds its speed
		crouching = false
	elif crouching and kit.get("ball", false):
		hv = hv.move_toward(dir * RUN * 0.95, 30.0 * dt)       # the ball keeps rolling
	elif crouching:
		hv = hv.move_toward(Vector3.ZERO, 9.0 * dt)      # slide to a stop
	elif move == "backflip" and not on_floor and dir.length() < 0.2:
		pass                                             # keeps drifting back unless steered
	elif move == "long" and not on_floor:
		hv = hv.move_toward(hv.normalized() * 11.5 + dir * 1.5, 6.0 * dt)     # a long jump keeps its speed
	elif puffed and not on_floor:
		hv = hv.move_toward(dir * RUN * 0.7, 14.0 * dt)       # floating is slower
	elif swimming:
		hv = hv.move_toward(dir * RUN * 0.62, 16.0 * dt)
	elif _snow_slide():
		var n := get_floor_normal()                      # steep snow: you sit down and go, steering a little, like a mountain slide
		hv = hv.move_toward(Vector3(n.x, 0, n.z).normalized() * 13.0 + dir * 4.5, 15.0 * dt)
	elif icy:
		hv = hv.move_toward(dir * RUN, (7.0 if dir.length() > 0.05 else 2.0) * dt)
	else:
		hv = hv.move_toward(dir * RUN, (48.0 if on_floor else 22.0) * dt)
	if dir.length() > 0.05 and not pounding and not crouching and move != "long":
		facing = lerp_angle(facing, atan2(-dir.z, dir.x), minf(1.0, 14.0 * dt))

	# ladders: push the stick to climb, hang when still, Pound lets go, Jump hops off
	var was_climbing := climbing
	climbing = ladder_cd <= 0.0 and not pounding and stage.part_at(stage.cell_of(global_position + Vector3(0, height() * 0.5, 0))) == "ladder"
	if climbing:
		hv = dir * RUN * 0.35
		vy = 4.0 if dir.length() > 0.3 else 0.0
		twirling = 0.0
		twirl_air_ready = true
		_coyote = 0.1
		if Ctl.take("pound"):
			climbing = false
			ladder_cd = 0.5
			vy = -2.0
	elif was_climbing and ladder_cd <= 0.0 and dir.length() > 0.3:
		vy = 7.5          # a little hop off the top rung onto the ledge
		_jump_cut = false
	if Ctl.take("jump"):
		_jump_buf = 0.12
		if climbing:
			climbing = false
			ladder_cd = 0.4
	if _jump_buf > 0.0 and not pounding:
		if swimming:
			# a swim stroke: works anywhere in the water, and is strong enough at the surface to hop out
			vy = 10.5 if not stage.wet(mid + Vector3i.UP) else 6.5
			_jump_cut = false
			_jump_buf = 0.0
			sfx("swim")
		elif _coyote > 0.0:
			var sp := hv.length()
			var fwd := Vector3(cos(facing), 0, -sin(facing))
			_jump_cut = true
			_move_t = 0.0
			var hop := true
			if crouching and sp > 3.0 and kit.get("dash", false):
				# dash: crouch while running, then jump - a fast low burst along the ground
				dash_t = 0.36
				_dash_dir = hv.normalized()
				facing = atan2(-_dash_dir.z, _dash_dir.x)
				hop = false
				sfx("dash")
			elif dash_t > 0.0:
				# jumping out of a dash carries the speed: a long, flat leap
				move = "long"
				hv = _dash_dir * 11.5
				vy = 10.5
				_jump_cut = false
				dash_t = 0.0
			elif crouching and kit.get("ball", false):
				vy = JUMP                  # jumping out of the ball
				jump_chain = 0
			elif crouching and sp <= 3.0 and kit.get("backdash", false):
				# backdash: crouch standing still, then jump - a quick slip backward that can't be hit
				dash_t = 0.24
				_back = true
				_dash_dir = -fwd
				guard_t = 0.3
				hop = false
				sfx("dash")
			elif crouching and sp > 3.0:
				# long jump: crouch while running, then jump - low and far
				move = "long"
				hv = hv.normalized() * 11.5
				facing = atan2(-hv.z, hv.x)
				vy = 9.0
				_jump_cut = false
				jump_chain = 0
			elif crouching:
				# backflip: crouch standing still, then jump - very high, drifting back
				move = "backflip"
				hv = -fwd * 2.5
				vy = 17.0
				_jump_cut = false
				jump_chain = 0
			elif _skid_t > 0.0:
				# side flip: turn hard the other way and jump - high, back the way you turned
				move = "sideflip"
				hv = _skid_dir * 4.5
				facing = atan2(-_skid_dir.z, _skid_dir.x)
				vy = 16.0
				_jump_cut = false
				jump_chain = 0
			elif _chain_t > 0.0 and jump_chain == 2 and sp > 4.0:
				move = "triple"            # third jump of a running chain: the big one, with a flip
				vy = 17.0
				_jump_cut = false
				jump_chain = 0
			elif _chain_t > 0.0 and jump_chain == 1 and sp > 2.5:
				vy = 14.2                  # double jump
				jump_chain = 2
			else:
				vy = JUMP
				jump_chain = 1
			if hop and move == "" and kit.get("spin", false) and sp > 2.0:
				move = "spin"              # a running jump tucks into a spin
			crouching = false
			_skid_t = 0.0
			_jump_buf = 0.0
			if hop:
				_coyote = 0.0
				sfx("twirl" if move in ["backflip", "sideflip", "triple"] else "jump")
		elif kind == "puff" and not is_on_wall_only() and flaps < 6:
			# Puff: every Jump in the air is a flap upward, six before it has to land
			flaps += 1
			puffed = true
			vy = 7.5
			move = ""
			twirling = 0.0
			_jump_cut = false
			_jump_buf = 0.0
			sfx("flap")
		elif air_jumps > 0 and not is_on_wall_only():
			air_jumps -= 1             # a second jump in mid-air
			vy = JUMP * 0.95
			move = ""
			twirling = 0.0
			_jump_cut = true
			_jump_buf = 0.0
			sfx("jump")
		elif is_on_wall_only():
			var n := get_wall_normal()
			n.y = 0
			n = n.normalized()
			hv = n * 7.5
			vy = JUMP
			_jump_cut = false
			facing = atan2(-n.z, n.x)
			_jump_buf = 0.0
			sfx("jump")
	if Ctl.take("twirl") and not pounding:
		if on_floor:
			vy = TWIRL_JUMP
			twirling = 1.0
			float_t = 1.3
			_jump_cut = false
			_coyote = 0.0
			sfx("twirl")
		elif twirl_air_ready:
			twirl_air_ready = false
			twirling = 1.0
			float_t = 0.8
			sfx("twirl")
			vy = maxf(vy, 4.0)
	if Ctl.take("pound") and not on_floor and not pounding:
		puffed = false
		pounding = true
		pound_stall = 0.16
		twirling = 0.0
	var fire_now := Ctl.take("fire")
	if kind == "puff" and power < 2:
		var fwd2 := Vector3(cos(facing), 0, -sin(facing))
		if mouthful != "":
			inhaling = false
			if fire_now and fire_cd <= 0.0:
				# spit what was inhaled back out as a star that knocks out whatever it hits
				fired.emit(global_position + Vector3(0, height() * 0.5, 0) + fwd2 * 0.6, fwd2, "star", true)
				mouthful = ""
				fire_cd = 0.4
				sfx("shot")
				hud_changed.emit()
			elif crouching:
				# crouch with a mouthful to swallow it and take its power
				_gain(mouthful)
				mouthful = ""
		else:
			var was_in := inhaling
			inhaling = Ctl.held["fire"] and not pounding and not climbing
			if inhaling and not was_in:
				sfx("inhale")
			if inhaling and enemies != null:
				var mouth := global_position + Vector3(0, height() * 0.4, 0)
				for e in enemies.get_children():
					if e.get("kind") == "boss" or not e.alive or e.big or e.base != null:
						continue
					var to: Vector3 = e.global_position + Vector3(0, 0.4, 0) - mouth
					var flat := Vector3(to.x, 0, to.z)
					if flat.length() > 4.0 or absf(to.y) > 1.5 or (flat.length() > 0.3 and flat.normalized().dot(fwd2) < 0.55):
						continue
					if to.length() < 1.0:
						mouthful = e.kind
						e.alive = false
						e.defeated.emit(e.kind, e.global_position)
						e.queue_free()
						inhaling = false
						sfx("pickup")
						hud_changed.emit()
						break
					e.global_position -= to.normalized() * 8.0 * dt       # drawn in
	else:
		inhaling = false
	var fire_up := Ctl.take_release("fire")
	var fk := String(kit.get("fire", ""))
	var fwd3 := Vector3(cos(facing), 0, -sin(facing))
	shoot_t = maxf(0.0, shoot_t - dt)
	_combo_t = maxf(0.0, _combo_t - dt)
	if fk == "blaster" and ball:
		# in ball form Fire lays a bomb
		if fire_now and fire_cd <= 0.0:
			var bm = preload("res://scripts/bomb.gd").new()
			bm.stage = stage
			bm.enemies = enemies
			bm.hero = self
			get_parent().add_child(bm)
			bm.global_position = global_position
			fire_cd = 0.5
			sfx("ui_place")
		charge = 0.0
	elif fk == "blaster" and power < 2:
		# arm cannon: every tap is a fast pellet; hold and let go for a big blast
		var muzzle := global_position + Vector3(0, height() * 0.62, 0) + fwd3 * 0.55
		if fire_now and fire_cd <= 0.0:
			fired.emit(muzzle, fwd3, "pellet", true)
			fire_cd = 0.14
			shoot_t = 0.35
			sfx("shot")
		if Ctl.held["fire"]:
			var was2 := charge >= CHARGE_TIME
			charge += dt
			shoot_t = maxf(shoot_t, 0.1)
			if charge >= CHARGE_TIME and not was2:
				sfx("charge")
				hud_changed.emit()
		if fire_up:
			if charge >= CHARGE_TIME:
				fired.emit(muzzle, fwd3, "blast", true)
				shoot_t = 0.4
				sfx("ember_blast")
			charge = 0.0
			hud_changed.emit()
	elif fk == "sword":
		# three-stroke combo; each stroke cuts whatever is in the arc in front
		if fire_now and (slash_t < 0.0 or slash_t >= SLASH_LEN[slash_n] * 0.6):
			slash_n = slash_n % 3 + 1 if _combo_t > 0.0 else 1
			slash_t = 0.0
			_slash_hit = false
			_combo_t = SLASH_LEN[slash_n] + 0.4
			sfx("twirl")
		if slash_t >= 0.0:
			slash_t += dt
			if not _slash_hit and slash_t >= SLASH_HIT[slash_n]:
				_slash_hit = true
				_cut(fwd3, 2.5 if (slash_n == 3 or dash_t > 0.0) else 1.9)
			if slash_t >= SLASH_LEN[slash_n]:
				slash_t = -1.0
	if Ctl.held["fire"] and (power == 2 or power == 3):
		var was := charge >= CHARGE_TIME
		charge += dt
		if charge >= CHARGE_TIME and not was:
			sfx("charge")
			hud_changed.emit()
	if fire_up and not (fk == "blaster" and (power < 2 or ball)):
		if (power == 2 or power == 3) and fire_cd <= 0.0:
			fire_cd = 0.35
			var f := Vector3(cos(facing), 0, -sin(facing))
			fired.emit(global_position + Vector3(0, height() * 0.6, 0) + f * 0.5, f, "ember" if power == 2 else "frost", charge >= CHARGE_TIME)
			if charge >= CHARGE_TIME:
				sfx("ember_blast" if power == 2 else "frost_blast")
			else:
				sfx("shot" if power == 2 else "frost")
		charge = 0.0
		hud_changed.emit()

	var g := 0.0 if climbing else GRAV
	if twirling > 0.0 and float_t > 0.0 and vy < 0.0:
		g *= 0.42
	if vy > 0.0 and _jump_cut and not Ctl.held["jump"]:
		g *= 2.4
	if pounding:
		move = ""
		if pound_stall > 0.0:
			pound_stall -= dt
			vy = 0.0
			g = 0.0
		else:
			vy = -26.0
			g = 0.0
	if bat:
		g = 0.0
		vy = move_toward(vy, -0.7, 30.0 * dt)
	if swimming and not pounding:
		g = 9.0
	if puffed and not pounding:
		g *= 0.3 if vy < 0.0 else 0.6
	vy -= g * dt
	vy = maxf(vy, -3.2 if (swimming or (puffed and not pounding)) else -30.0)
	# glide power: holding Jump in the air turns a fall into a slow glide
	gliding = power == 4 and Ctl.held["jump"] and not on_floor and not pounding and not climbing and vy < -2.5
	if gliding:
		vy = -2.5
	var rising := vy > 0.0
	# conveyor belts carry the hero along
	var belt := Vector3.ZERO
	if on_floor and below == "conveyor":
		belt = Vector3(stage.DIRS[int(stage.grid[_cell_below()].get("r", 0)) % 4]) * 3.0
	# cloud blocks only count when coming down onto them
	collision_mask = 3 if (vy <= 0.01 and not stage.cloud_overlap(global_position, height())) else 1
	velocity = Vector3(hv.x, vy, hv.z) + belt
	move_and_slide()
	velocity -= belt
	if rising:
		var hc: Vector3i = stage.cell_of(global_position + Vector3(0, height() + 0.06, 0))
		if stage.part_at(hc) == "hidden" and global_position.y + height() < hc.y + 0.35:
			stage.reveal_hidden(hc)
			velocity.y = -1.0
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		var tc: Vector3i = stage.cell_of(sc.get_position() - sc.get_normal() * 0.1)
		var tp: String = stage.part_at(tc)
		if tp != "" and Parts.DEFS[tp].get("hurts", false):
			hurt(stage.center(tc))
			break

	if rising and is_on_ceiling():
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if col.get_normal().y < -0.7:
				stage.hit_from_below(stage.cell_of(col.get_position() + Vector3(0, 0.1, 0)), power > 0)
				break
		velocity.y = minf(velocity.y, -1.0)
	if is_on_floor() and stage.part_at(_cell_below()) == "bouncer" and not dead:
		pounding = false
		velocity.y = 17.5 if Ctl.held["jump"] else 11.0
		_jump_cut = false
		twirl_air_ready = true
		_coyote = 0.0
		sfx("boing")
	elif is_on_floor():
		if pounding:
			var c := _cell_below()
			if stage.pound(c, power > 0):
				velocity.y = -20.0     # keep smashing down through bricks
			else:
				pounding = false
				velocity.y = 4.5
				stage.fx.emit("pound", global_position)
				sfx("pound")
		elif not on_floor and vy < -6.0:
			sfx("land")
	_try_doors()
	if global_position.y < -8.0:
		die()
	_animate(dt, hv)

func _animate(dt: float, hv: Vector3) -> void:
	if twirling > 0.0:
		_spin += dt * 26.0
	else:
		_spin = 0.0
	# flips turn the whole body once round its middle while the flip clip plays
	var flip := 0.0
	if not is_on_floor() and move in ["backflip", "sideflip", "triple"]:
		flip = clampf(_move_t / 0.75, 0.0, 1.0) * TAU
	elif spinning:
		flip = fmod(_move_t * 15.0, TAU) + 0.001
	elif ball and Vector3(velocity.x, 0, velocity.z).length() > 0.3:
		_ball_roll = fmod(_ball_roll + Vector3(velocity.x, 0, velocity.z).length() * dt / 0.3, TAU)
	var b := Basis(Vector3.UP, facing + _spin)
	if flip > 0.0:
		if move == "sideflip":
			b = b * Basis(Vector3.RIGHT, flip)
		else:
			b = b * Basis(Vector3.BACK, flip if move == "backflip" else -flip)
	var mid_h := Vector3(0, height() * 0.5, 0)
	_pivot.transform = Transform3D(b, mid_h - b * mid_h)
	_pivot.visible = invuln <= 0.0 or fmod(invuln, 0.16) > 0.08
	if _puff != null:
		_animate_puff(dt, hv)
	if _rig != null:
		var st := ""
		if crouching:
			st = "crouch"
		elif swimming:
			st = "swim"
		elif not is_on_floor() and move == "long":
			st = "long"
		elif not is_on_floor() and move != "" and move != "spin":
			st = "flip"
		elif spinning:
			st = "crouch"
		_rig.visible = not bat and not ball
		_rig.cape_lift = lerpf(_rig.cape_lift, clampf(hv.length() / 9.0 + (0.5 if not is_on_floor() else 0.0), 0.0, 1.0), 1.0 - exp(-8.0 * dt))
		if _bat_node != null:
			_bat_node.visible = bat
			if bat:
				_bat_t += dt
				var fl := sin(_bat_t * 22.0) * 0.7
				_bat_node.get_node("WingL").rotation.x = fl
				_bat_node.get_node("WingR").rotation.x = -fl
				_bat_node.scale = Vector3.ONE * height() * 0.58
		if _ball_node != null:
			_ball_node.visible = ball
			_ball_node.scale = Vector3.ONE * height() * 0.53
			_ball_node.rotation.z = -_ball_roll
		_rig.full = ("ual_crouch_idle" if _back else "ual_slide") if (dash_t > 0.0 or (sliding and is_on_floor())) else ""
		_rig.full_t = 0.35
		if slash_t >= 0.0:
			_rig.overlay = SLASH_CLIP[slash_n]
			_rig.overlay_t = slash_t * SLASH_CLIP_HIT[slash_n] / SLASH_HIT[slash_n]
			_rig.overlay_bones = _rig.UPPER
		elif shoot_t > 0.0:
			_rig.overlay = "ual_pistol_aim"
			_rig.overlay_t = 0.0
			_rig.overlay_bones = _rig.RIGHT_ARM
		else:
			_rig.overlay = ""
		_rig.tick(dt, hv.length(), is_on_floor(), pounding, st, _move_t)
	if kit.get("fire", "") == "sword":
		if _arc == null:
			_arc = MeshLib.prop("slash_arc")
			_pivot.add_child(_arc)
		var showing: bool = slash_t >= SLASH_HIT[slash_n] - 0.05 and slash_t <= SLASH_HIT[slash_n] + 0.12 if slash_t >= 0.0 else false
		_arc.visible = showing
		if showing:
			_arc.scale = Vector3.ONE * (1.25 if slash_n == 3 else 1.0) * height()
			_arc.position = Vector3(0.45, height() * 0.55, 0)
			_arc.rotation = Vector3([0.0, 0.5, -0.5, 1.45][slash_n], 0, 0)
	if _anim != null:
		var want := "idle"
		if not is_on_floor():
			want = "jump"
		elif hv.length() > 0.6:
			want = "walk"
		if _anim.has_animation(want) and _anim.current_animation != want:
			_anim.play(want, 0.12)
		_anim.speed_scale = clampf(hv.length() / 3.0, 0.8, 2.4) if want == "walk" else 1.0
	var fy: float = stage.floor_below(global_position + Vector3(0, 0.3, 0))
	_shadow.visible = fy > -50.0
	_shadow.global_position = Vector3(global_position.x, fy + 0.03, global_position.z)
	var k := clampf(1.0 - (global_position.y - fy) * 0.08, 0.4, 1.0) * (1.0 if power == 0 else 1.4)
	_shadow.scale = Vector3(k, 1, k)

## Takes the power an enemy carries (Puff swallowing, Veil's sword): a power-up, or a spell of shield.
func _gain(enemy_kind: String) -> void:
	var gain = Parts.SWALLOW.get(enemy_kind, 1)
	if gain is String:
		shield_t = 8.0
		sfx("shield_get")
	else:
		set_power(maxi(power, int(gain)) if int(gain) == 1 else int(gain))
		sfx("grow")
	hud_changed.emit()

## A sword stroke lands: everything alive in the arc in front is cut down (a boss takes a hit).
func _cut(fwd: Vector3, reach: float) -> void:
	if enemies == null:
		return
	var from := global_position + Vector3(0, height() * 0.5, 0)
	for e in enemies.get_children():
		if not e.has_method("hit_by") or not e.alive:
			continue
		var to: Vector3 = e.global_position + Vector3(0, 0.4, 0) - from
		var flat := Vector3(to.x, 0, to.z)
		var r: float = reach + (1.0 if e.get("kind") == "boss" else 0.0)
		if flat.length() > r or absf(to.y) > 2.0:
			continue
		if flat.length() > 1.0 and flat.normalized().dot(fwd) < 0.15:
			continue
		var ek := String(e.get("kind"))
		e.hit_by("star")
		stage.fx.emit("spark", e.global_position + Vector3(0, 0.5, 0))
		if kit.get("souls", false) and not e.alive and Parts.SWALLOW.has(ek):
			_gain(ek)              # the fallen enemy's soul

## Puff has no skeleton, so it is moved as a soft body: squash and stretch, pattering feet, flapping arms.
func _animate_puff(dt: float, hv: Vector3) -> void:
	_puff_t += dt * (4.0 + hv.length() * 2.2)
	var body: Node3D = _puff.get_node("Body")
	var fat := 1.0
	if puffed:
		fat = 1.28
	elif mouthful != "":
		fat = 1.18
	var tall_k := 1.0
	if crouching:
		tall_k = 0.7
	elif not is_on_floor():
		tall_k = 1.0 + clampf(velocity.y * 0.018, -0.12, 0.2)
	elif hv.length() > 0.5:
		tall_k = 1.0 + sin(_puff_t * 2.0) * 0.04
	var want := Vector3(fat / sqrt(tall_k), tall_k * (fat if puffed else 1.0), fat / sqrt(tall_k))
	body.scale = body.scale.lerp(want, 1.0 - exp(-14.0 * dt))
	body.get_node("Mouth").visible = inhaling or mouthful != ""
	var step := sin(_puff_t) if (is_on_floor() and hv.length() > 0.5) else 0.0
	_puff.get_node("FootL").position.x = 0.06 + step * 0.16
	_puff.get_node("FootR").position.x = 0.06 - step * 0.16
	_puff.get_node("FootL").position.y = 0.08 + maxf(0.0, step) * 0.08
	_puff.get_node("FootR").position.y = 0.08 + maxf(0.0, -step) * 0.08
	var flap := sin(_puff_t * 3.0) * 0.5 if puffed else 0.0
	body.get_node("ArmL").position.y = 0.46 + flap * 0.14
	body.get_node("ArmR").position.y = 0.46 + flap * 0.14

## A key door opens when the hero walks into it holding the key of its suit.
func _try_doors() -> void:
	if keys.is_empty():
		return
	for off: Vector3 in [Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0, 0.5, -0.5), Vector3(0, -0.2, 0), Vector3(0, height() + 0.2, 0)]:
		var c: Vector3i = stage.cell_of(global_position + off)
		if stage.part_at(c) != "door":
			continue
		var suit: String = stage.grid[c].get("c", "heart")
		if int(keys.get(suit, 0)) > 0:
			keys[suit] -= 1
			if keys[suit] <= 0:
				keys.erase(suit)
			stage.open_door(c)
			sfx("door")
			hud_changed.emit()
			return

func add_key(suit: String) -> void:
	keys[suit] = int(keys.get(suit, 0)) + 1
	sfx("pickup")
	hud_changed.emit()

func bounce(strong := false) -> void:
	velocity.y = 13.5 if (strong or Ctl.held["jump"]) else 9.5
	_jump_cut = false
	pounding = false
	stomp_grace = 0.25
	twirl_air_ready = true

func hurt(from: Vector3) -> void:
	if invuln > 0.0 or dead or won or shield_t > 0.0 or guard_t > 0.0 or spinning:
		return
	holder = null
	bat = false
	if power == 0:
		die()
		return
	set_power(1 if power >= 2 else 0)
	sfx("hurt")
	invuln = 1.6
	var away := global_position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	velocity = away * 6.0 + Vector3(0, 7.0, 0)
	pounding = false

func die() -> void:
	if dead:
		return
	dead = true
	sfx("fail")
	_pivot.visible = false
	_shadow.visible = false
	died.emit()

func add_coin() -> void:
	coins += 1
	sfx("coin")
	hud_changed.emit()

func win() -> void:
	if won:
		return
	won = true
	sfx("clear")
	velocity = Vector3.ZERO
	reached_goal.emit()
