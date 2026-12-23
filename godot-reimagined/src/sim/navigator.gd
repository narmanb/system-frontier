class_name Navigator
extends RefCounted
## The in-flight autopilot. It flies the same ship with the same controls as the pilot
## (fuel, turn rate and inertia included). The automated playtests use it as their pilot.

var fights := true                 ## engage hostiles that come close
var skill := 1.0                   ## 0..1: how eagerly it folds, dodges and uses darts
var _foe: Craft = null
var _think := 0.0
var _breathe := 0.0                ## holding fire to cool the gun


func drive(sim: SectorSim, inp: PilotInput, dt: float) -> void:
	inp.clear()
	var p := sim.player
	if p.dead or sim.leaving > 0.0:
		return
	_think -= dt
	_breathe -= dt
	var goal := sim.mission.target()
	var quarry: Craft = goal.get("ship", null)
	if _think <= 0.0:
		_think = 0.25
		_foe = _pick_foe(sim, quarry)
	if _foe and _foe.dead:
		_foe = null
	if int(sim.wallet["warrant"]) >= 20 and _police_near(sim):
		_brake(sim, inp)                            # submit to the inspection
		return
	var racing := sim.kind == "race" and not sim.gate_open
	if _foe and fights and not racing:
		_fight(sim, inp, _foe, goal)
	elif not goal.is_empty():
		_go(sim, inp, goal, racing)
	else:
		_brake(sim, inp)
	_dodge(sim, inp)
	_clear_rocks(sim, inp)
	if racing and p.fold_cd <= 0.0 and p.fuel > 40.0 and not goal.is_empty():
		var d := sim.to(p.pos, goal["pos"])
		if d.length() > 380.0 and absf(angle_difference(p.a, d.angle())) < 0.16 and absf(angle_difference(p.vel.angle(), d.angle())) < 0.3:
			inp.fold = true
			inp.aim = d.angle()


func _police_near(sim: SectorSim) -> bool:
	for s in sim.ships:
		if s.team == "Registry" and not s.dead and sim.dist(s.pos, sim.player.pos) < 620.0:
			return true
	return false


func _pick_foe(sim: SectorSim, quarry: Craft) -> Craft:
	var p := sim.player
	if quarry and not quarry.dead and quarry.team != p.team:
		return quarry
	var best: Craft = null
	var low := 460.0
	for s in sim.ships:
		if s.dead or not PilotAI.is_hostile(sim, s) or s.mind == "flee" or s.team == "Registry":
			continue
		var d := sim.dist(p.pos, s.pos) * (0.7 if s == _foe else 1.0) * (1.8 if s.mind == "clip" else 1.0)
		if d < low:
			low = d
			best = s
	return best


func _brake(sim: SectorSim, inp: PilotInput) -> void:
	var p := sim.player
	if p.vel.length() > 14.0:
		inp.aim = (-p.vel).angle()
		if absf(angle_difference(p.a, inp.aim)) < 0.4:
			inp.thrust = clampf(p.vel.length() / 60.0, 0.15, 1.0)


## Flies to a point and, when asked, stops on it: turns over in time to counter-thrust.
func _go(sim: SectorSim, inp: PilotInput, goal: Dictionary, through: bool) -> void:
	var p := sim.player
	var d := sim.to(p.pos, goal["pos"])
	var far := d.length()
	var hold := bool(goal.get("hold", false))
	if hold and far < float(goal["r"]) * 0.6 and p.vel.length() < 22.0:
		return
	if hold and far < float(goal["r"]):
		_brake(sim, inp)
		return
	var v := p.vel
	if through:
		# line the next ring up while passing this one
		var next: Vector2 = goal.get("next", goal["pos"])
		var on := sim.to(goal["pos"], next).normalized()
		var bend := absf(angle_difference(d.angle(), on.angle())) / PI
		var speed := minf(p.max_speed, lerpf(p.max_speed, 170.0, minf(1.0, bend * 1.5)) + far * 0.9)
		var want := (d + on * 40.0).normalized() * speed - v
		inp.aim = want.angle()
		inp.thrust = 1.0 if want.length() > 25.0 and absf(angle_difference(p.a, inp.aim)) < 0.8 else 0.0
		return
	var stop := v.length_squared() / (2.0 * maxf(1.0, p.accel)) + v.length() * PI / p.turn * 0.8 + (10.0 if hold else 0.0)
	if hold and far < stop and v.length() > 25.0:
		inp.aim = (-v).angle()
		inp.thrust = 1.0 if absf(angle_difference(p.a, inp.aim)) < 0.5 else 0.0
		return
	var pace := minf(p.max_speed, maxf(60.0, far * (0.6 if hold else 1.6)))
	var dv := d / maxf(1.0, far) * pace - v
	inp.aim = dv.angle()
	if dv.length() > 18.0 and absf(angle_difference(p.a, inp.aim)) < 0.7:
		inp.thrust = clampf(dv.length() / 90.0, 0.2, 1.0)


func _fight(sim: SectorSim, inp: PilotInput, foe: Craft, goal: Dictionary) -> void:
	var p := sim.player
	var d := sim.to(p.pos, foe.pos)
	var far := d.length()
	var lead := d + (foe.vel - p.vel) * (far / 500.0)
	inp.aim = lead.angle() + sin(sim.t * 2.3) * 0.16 * (1.0 - skill)
	inp.assist = deg_to_rad(9.0)
	var off := absf(angle_difference(p.a, inp.aim))
	if far > 330.0:
		var want := d.normalized() * minf(360.0, p.max_speed * 0.8) - p.vel
		if want.dot(p.facing()) > 20.0:
			inp.thrust = 1.0
	elif far < 130.0 and p.vel.dot(d) > 0.0:
		inp.aim = (d.orthogonal() * (1.0 if foe.id % 2 == 0 else -1.0)).angle()      # do not ram
		inp.thrust = 1.0
		return
	elif p.vel.length() < 70.0:
		inp.thrust = 0.6
	if p.heat > 86.0:
		_breathe = 0.9
	if far < 460.0 and off < 0.30 + atan2(foe.r, far) and _breathe <= 0.0:
		inp.fire = true
	if far < 420.0 and off < 0.6 and int(sim.wallet["missiles"]) > (2 if foe.boss == "" else 0) and foe.max_hull > 45.0 and not foe.shielded and sim.rng.randf() < 0.03 * skill:
		inp.dart = true
	if goal.is_empty():
		return


## Burns sideways when the present course ends in a rock.
func _clear_rocks(sim: SectorSim, inp: PilotInput) -> void:
	var p := sim.player
	var sp := p.vel.length()
	if sp < 60.0:
		return
	var way := p.vel / sp
	for h in sim.hazards:
		if h.kind == "cloud":
			continue
		var d := sim.to(p.pos, h.pos)
		var ahead := d.dot(way)
		var miss := way.cross(d)
		if ahead > 0.0 and ahead < 60.0 + sp * 0.9 and absf(miss) < h.r + p.r + 16.0:
			inp.aim = (way.orthogonal() * (-1.0 if miss > 0.0 else 1.0) - way * 0.35).angle()
			inp.thrust = 1.0 if absf(angle_difference(p.a, inp.aim)) < 0.8 else 0.0
			return


## Sidesteps shots, rays and bodies that are about to connect.
func _dodge(sim: SectorSim, inp: PilotInput) -> void:
	var p := sim.player
	if p.fold_cd > 0.0 or p.fuel < 24.0 or skill < 0.5:
		return
	var danger := 0.0
	for b in sim.shots:
		if b.team == p.team or b.from_player:
			continue
		var d := sim.to(b.pos, p.pos)
		if d.length() < 95.0 and b.vel.dot(d) > 0.0:
			var miss := absf(d.cross(b.vel.normalized()))
			if miss < p.r + 8.0:
				danger += b.damage
	for bm in sim.beams:
		if bm.team != p.team and sim._on_ray(p.pos, bm) < 34.0:
			danger += 12.0
	if danger >= 11.0:
		inp.fold = true
		var side := p.vel.orthogonal() if p.vel.length() > 30.0 else p.facing().orthogonal()
		inp.aim = (side + p.vel * 0.4).angle()
