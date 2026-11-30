extends RefCounted

enum { EMPTY, HEATING, GOOD, ORDINARY }

const READY_MS := 30000
const GOOD_UNTIL_MS := 50000


static func stage(elapsed_ms: int) -> int:
	if elapsed_ms < 0:
		return EMPTY
	if elapsed_ms < READY_MS:
		return HEATING
	return GOOD if elapsed_ms <= GOOD_UNTIL_MS else ORDINARY
