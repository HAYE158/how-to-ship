extends RefCounted
## Batch switches for Work Order 07. Each switch arrives with its own batch.
## VITALS_REGEN (§07): satiety above SATIETY_FLOOR slowly buys back health.
const VITALS_REGEN := true
## FAUNA_CONTACT (§08): an animal that is hunting the player also hurts on touch.
const FAUNA_CONTACT := true
## COOKING_V2 (§06): holding E at the campfire roasts the one roastable ingredient in the hand.
const COOKING_V2 := true
## HUT_LANDING_V2 (§03): deep sub-bass cabin thud ("hut_land") + non-particle rolling dust spheres.
const HUT_LANDING_V2 := true
## MAP_TELEPORT (§05): player-initiated teleport via map / H / X / F3 / landmark shortcuts.
## Debug builds may opt out too. Release exports are always view-only outside OP.
const MAP_TELEPORT := true


static func map_teleport_allowed(debug_build: bool) -> bool:
	return MAP_TELEPORT and debug_build
