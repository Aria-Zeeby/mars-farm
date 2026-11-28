class_name RaidLogic
## Pure raid math (no nodes, no autoload state). Tested by tests/test_raid.gd.

const SPAWN_WINDOW := 20.0   # seconds over which a raid's insects are released

## Lanes a raid uses: raid 1 = lane 0 only, raids 2+ = every lane.
static func lanes_for_raid(raid_number: int, lane_count: int = 2) -> Array:
	if raid_number <= 1:
		return [0]
	var out: Array = []
	for i in lane_count:
		out.append(i)
	return out

## Wave composition: {"skitter": n, "carapace": m}, scaled by strength (round, min 1 for any kind present).
static func wave_for_raid(raid_number: int, strength: float) -> Dictionary:
	var n: int = max(1, raid_number)
	var base_sk: int = 6 + 4 * (n - 1)
	var base_ca: int = n - 1
	return {"skitter": _scale(base_sk, strength), "carapace": _scale(base_ca, strength)}

static func _scale(base: int, strength: float) -> int:
	if base <= 0:
		return 0
	return max(1, int(round(base * strength)))

## Spawn list sorted by time: [{t, kind, lane}]. Kinds interleaved, lanes round-robin, carapaces held back a bit.
static func spawn_schedule(wave: Dictionary, lanes: Array, window: float = SPAWN_WINDOW) -> Array:
	var kinds: Array = []
	var sk: int = int(wave.get("skitter", 0))
	var ca: int = int(wave.get("carapace", 0))
	var total: int = sk + ca
	if total == 0 or lanes.is_empty():
		return []
	# Spread carapaces evenly through the back two thirds of the wave.
	var ca_slots: Dictionary = {}
	for j in ca:
		var slot: int = int(floor(total / 3.0 + (j + 0.5) * (total * 2.0 / 3.0) / ca))
		while ca_slots.has(slot) or slot >= total:
			slot = (slot + 1) % total
		ca_slots[slot] = true
	for i in total:
		kinds.append("carapace" if ca_slots.has(i) else "skitter")
	var out: Array = []
	for i in total:
		var t: float = 0.0 if total == 1 else window * float(i) / float(total - 1)
		out.append({"t": t, "kind": kinds[i], "lane": lanes[i % lanes.size()]})
	return out

## Total length of a polyline.
static func path_length(points: Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		total += a.distance_to(b)
	return total

## Point at distance d along the polyline (clamped to the ends).
static func pos_at(points: Array, d: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var first: Vector2 = points[0]
	if d <= 0.0:
		return first
	var left := d
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var seg := a.distance_to(b)
		if left <= seg and seg > 0.0:
			return a.lerp(b, left / seg)
		left -= seg
	var last: Vector2 = points[points.size() - 1]
	return last

## Unit heading of the segment at distance d.
static func dir_at(points: Array, d: float) -> Vector2:
	if points.size() < 2:
		return Vector2.RIGHT
	var left: float = max(d, 0.0)
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var seg := a.distance_to(b)
		if left <= seg or i == points.size() - 1:
			return (b - a).normalized()
		left -= seg
	return Vector2.RIGHT

## True when point p lies inside a circular sector (origin, unit dir, reach, full arc in degrees).
static func in_arc(p: Vector2, origin: Vector2, dir: Vector2, reach: float, arc_deg: float, pad: float = 0.0) -> bool:
	var v := p - origin
	var dist := v.length()
	if dist > reach + pad:
		return false
	if dist < 0.001 or dir == Vector2.ZERO:
		return true
	return abs(dir.normalized().angle_to(v)) <= deg_to_rad(arc_deg) * 0.5
