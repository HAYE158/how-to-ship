extends RefCounted
## Boss counters belong to the duel. Each living animal or landed catch owns one group.
const Marks := preload("island_claw_marks.gd")
const RoundFX := preload("island_claw_round.gd")
var targets := {}

func clear() -> void:
	for entry in targets.values():
		entry.marks.clear()
	targets.clear()


func strike(run,meta: Dictionary,model: Node3D,point: Vector3,index: int,fish := {}) -> float:
	var id := model.get_instance_id()
	if not targets.has(id):
		targets[id] = {"model":model,"index":index,"fish":fish,"marks":Marks.new()}
	var marks: Marks = targets[id].marks
	meta.surface = RoundFX.creature(model,run.cam,point,"全身")
	meta.marks = marks
	return marks.strike("全身")


func _alive(run,entry: Dictionary) -> bool:
	if not is_instance_valid(entry.model) or not entry.model.is_visible_in_tree() or entry.model.is_queued_for_deletion():
		return false
	if entry.index<0:
		return entry.fish.hp>0 and run.angling.creatures.has(entry.fish)
	if entry.index>=run.fauna._sites.size():
		return false
	var site = run.fauna._sites[entry.index]
	return site.model==entry.model and site.health>0


func advance(run,dt: float,burst := false) -> void:
	for id in targets.keys():
		var entry: Dictionary = targets[id]
		var marks: Marks = entry.marks
		if burst and marks.live_count()==0:
			continue
		if _alive(run,entry):
			var amount := roundi(marks.burst(run)) if burst else roundi(marks.advance(dt)*Marks.DAMAGE)
			if amount>0:
				if entry.index<0:
					run.angling.damage_catch(entry.fish,amount)
				else:
					run.fauna.damage(entry.index,amount,1)
		if marks.parts.is_empty() or not _alive(run,entry):
			marks.clear()
			targets.erase(id)


func count(run) -> int:
	var n: int = run.duel.marks.live_count() if run.duel._targetable() else 0
	for entry in targets.values():
		if _alive(run,entry):
			n += entry.marks.live_count()
	return n


func detonate(run) -> bool:
	if run.tide_ready>0. or count(run)==0:
		return false
	run.tide_ready = 8.
	var duel = run.duel
	if duel._targetable() and duel.marks.live_count()>0:
		var damage: float = duel.marks.burst(run)
		if damage>0.:
			duel._apply_power(duel.actor.global_position+Vector3.UP,damage,false)
	advance(run,0.,true)
	run.sound.play_at("pop_tide",run.body.global_position,-3.,9.)
	run.effects.shake(run.cam.position,.024)
	return true
