extends RefCounted

enum { IDLE, WINDUP, FLIGHT, WAITING, BITE, REELING, MISSED, ON_GROUND }
enum { HIT_NONE, HIT_LAND, HIT_WATER }

const GRAVITY := Vector3(0.0, -9.8, 0.0)

const DURATION_MS := {
	WINDUP: 380,
	WAITING: 1700,
	BITE: 3200,
	REELING: 780,
	MISSED: 620,
}


static func duration(phase: int) -> int:
	return DURATION_MS.get(phase, 0)


static func position_at(origin: Vector3, velocity: Vector3, time: float) -> Vector3:
	return origin + velocity * time + GRAVITY * (0.5 * time * time)
