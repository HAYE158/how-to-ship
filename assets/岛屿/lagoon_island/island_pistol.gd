extends RefCounted
## The first island keeps the unlocked tide charm independent of the two free fittings.
const Defs := preload("res://scripts/prototype/firearm_defs.gd")
const Mods := preload("res://scripts/prototype/weapon_upgrade_defs.gd")
const IDS := ["charm","plain","trigger","extended"]
const NAMES := {"plain":"原装手枪","trigger":"轻扳机","extended":"扩容弹匣","charm":"破甲钳 · 蟹骨"}
const ICONS := {
	"plain":preload("res://assets/UI/item_icons/pistol.png"),
	"trigger":preload("res://assets/UI/item_icons/trigger_pistol.png"),
	"extended":preload("res://assets/UI/item_icons/extended_pistol.png"),
	"charm":preload("res://assets/UI/item_icons/crab_pistol.png"),
}
const BODIES := {
	"plain":preload("res://assets/道具/heavy_pistol_body.res"),
	"trigger":preload("trigger_pistol_body.res"),
	"extended":preload("extended_pistol_body.res"),
	"charm":preload("crab_pistol_body.res"),
}
const SLIDE := preload("res://assets/道具/heavy_pistol_slide.res")
const CRAB_SLIDE := preload("crab_pistol_slide.res")

static func fit(model: Node3D, id: String) -> void:
	model.get_node("Body").mesh = BODIES[id]
	model.get_node("Slide").mesh = CRAB_SLIDE if id=="charm" else SLIDE

static func configuration(id: String) -> Defs.FirearmDef:
	var mod: Mods.WeaponModDef
	if id=="extended":
		mod = Mods.sample_mod_defs()[&"extended_mag"]
	elif id=="trigger":
		mod = Mods.WeaponModDef.new()
		mod.mod_id = &"island_trigger"
		mod.weapon_ids = [&"pistol"]
		mod.stat_deltas = {"fire_rate_mult":0.20}
		mod.drawback_deltas = {"base_damage_mult":-0.12}
	return Defs.resolve_effective(&"pistol",mod)

