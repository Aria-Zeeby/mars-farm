extends Node2D
## Player plasma bolts. OWNED BY Hive. A packed-array projectile manager added to the player's parent.
## Bolts stop on walls (physics layer 1) and on anything in group "damageable_swarm" (hit_at > 0).

const RADIUS := 9.0
const LIFE := 0.9
const C_BOLT := Color(0.45, 1.0, 0.92)

var owner_body: CollisionObject2D
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _dmg := PackedInt32Array()
var _pops: Array = []   # [{pos, t}]

func _ready() -> void:
	z_index = 3

func spawn(p: Vector2, v: Vector2, damage: int) -> void:
	_pos.append(p)
	_vel.append(v)
	_life.append(LIFE)
	_dmg.append(damage)

func count() -> int:
	return _pos.size()

func _physics_process(delta: float) -> void:
	var space := get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 1
	q.collide_with_areas = false
	if owner_body and is_instance_valid(owner_body):
		q.exclude = [owner_body.get_rid()]
	var swarm := get_tree().get_nodes_in_group("damageable_swarm")
	var i := _pos.size() - 1
	while i >= 0:
		var p: Vector2 = _pos[i] + _vel[i] * delta
		_pos[i] = p
		_life[i] = _life[i] - delta
		var dead := _life[i] <= 0.0
		if not dead:
			q.position = p
			if space.intersect_point(q, 1).size() > 0:
				dead = true
		if not dead:
			var hits := 0
			for n in swarm:
				if n.has_method("hit_at"):
					hits += int(n.hit_at(p, RADIUS, _dmg[i]))
				if hits > 0:
					break
			if hits > 0:
				dead = true
				Sfx.play("hit")
				Fx.burst(p, C_BOLT, 6)
				Fx.shake(1.5)
		if dead:
			_pops.append({"pos": p, "t": 0.15})
			_pos.remove_at(i)
			_vel.remove_at(i)
			_life.remove_at(i)
			_dmg.remove_at(i)
		i -= 1
	for pop in _pops:
		pop["t"] = float(pop["t"]) - delta
	_pops = _pops.filter(func(pp): return float(pp["t"]) > 0.0)
	queue_redraw()

func _draw() -> void:
	for i in _pos.size():
		var p: Vector2 = _pos[i]
		var d: Vector2 = _vel[i].normalized()
		draw_line(p - d * 26.0, p, Color(C_BOLT, 0.25), 7.0)
		draw_line(p - d * 14.0, p, Color(C_BOLT, 0.6), 4.0)
		draw_circle(p, 7.0, Color(C_BOLT, 0.35))
		draw_circle(p, 4.0, Color(0.9, 1.0, 1.0))
	for pop in _pops:
		var k: float = float(pop["t"]) / 0.15
		draw_arc(pop["pos"], 6.0 + (1.0 - k) * 12.0, 0, TAU, 14, Color(C_BOLT, k), 2.0)
