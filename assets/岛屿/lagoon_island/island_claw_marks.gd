extends RefCounted
## Damage timers belong to the encounter. Visible rounds have independent lifetimes.
const DAMAGE := 1.2
const EXPIRE := 4.
const DURATION := 3.
const EPS := .00001
const BURST_DAMAGE := 3.
var pins: Array[Node3D] = []
var parts := {}
var latest := ""
var time := 0.

func live_count() -> int:
	for i in range(pins.size()-1,-1,-1):
		if not is_instance_valid(pins[i]) or pins[i].is_queued_for_deletion():
			pins.remove_at(i)
	var count := 0
	for pin in pins:
		if pin.embedded:
			count += 1
	return count


func burst(run) -> float:
	var count := live_count()
	var flying: Array[Node3D] = []
	for pin in pins:
		if pin.embedded:
			pin.burst(run)
		else:
			flying.append(pin)
	pins.clear()
	clear()
	# A shot still on its way cannot be spent by the preceding burst.
	pins = flying
	for pin in pins:
		strike(pin.part)
	return count*BURST_DAMAGE


func clear() -> void:
	for pin in pins:
		if is_instance_valid(pin):
			pin.queue_free()
	pins.clear()
	parts.clear()
	latest = ""
	time = 0.

func strike(part: String) -> float:
	latest = part
	var mark: Dictionary = parts.get(part,{"level":0,"next":0.,"stop":0.})
	mark.level = mini(3,mark.level+1)
	mark.expires = time+EXPIRE
	if mark.level==3:
		if mark.next==0.:
			mark.next = time+1.
		mark.stop = time+DURATION
	parts[part] = mark
	return 1.+.1*(mark.level-1)

func advance(dt: float) -> int:
	time += dt
	var ticks := 0
	for part in parts.keys():
		var mark: Dictionary = parts[part]
		while mark.next>0. and mark.next<=time+EPS:
			ticks += 1
			mark.next += 1.
			if mark.next>mark.stop+EPS:
				mark.next = 0.
		if time+EPS>=mark.expires:
			parts.erase(part)
	if parts.is_empty():
		latest = ""
	return ticks

