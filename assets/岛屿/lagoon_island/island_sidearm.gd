extends RefCounted
## Scene adapter. The prototype supplies the view, timing, HUD and short-lived FX.
const ShoreHUD := preload("res://scripts/prototype/shore_hud.gd")
const Defs := preload("res://scripts/prototype/firearm_defs.gd")
const Rules := preload("res://scripts/prototype/firearm_rules.gd")
const ShotFX := preload("res://scripts/prototype/shore_shot_fx.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
var crosshair := ShoreHUD.FirearmCrosshair.new()
var config := Defs.base_def(&"pistol")
var state := Rules.ShotState.new()
var rng := RandomNumberGenerator.new()
var run

func setup(host) -> void:
	run = host
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.hide()
	host.hud.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func update(dt: float) -> void:
	var active: bool = run.bag.held()==Items.Id.PISTOL and run.skiff.mode!=2 and not run.busy() and not run.map.voyage.book.visible
	if not active:
		if crosshair.visible:
			crosshair.hide()
			crosshair.hit_timer = 0.
			state.reset()
		return
	var player: Player = run.body
	var speed := player.velocity.slide(Vector3.UP).length()
	Rules.step_state(state,config,speed,player.is_on_floor() or run.skiff.mode==1,dt,run.elapsed)
	var spread := Rules.current_spread_deg(state,config)
	var px: float = tan(deg_to_rad(spread))*run.hud.size.y*.5/tan(deg_to_rad(run.cam.fov*.5))
	var settled: bool = state.settled_flash_until>run.elapsed
	if not crosshair.visible or not is_equal_approx(crosshair.spread_px,px) or crosshair.settled!=settled:
		crosshair.spread_px = px
		crosshair.settled = settled
		crosshair.show()
		crosshair.queue_redraw()


func play(contact: Vector3) -> void:
	var actor: Player = run.body
	var start := actor.firearm_muzzle_world_position()
	var eye: Vector3 = run.cam.global_position
	var end: Vector3 = eye-run.cam.global_basis.z*config.effective_range
	if contact.is_finite():
		end = contact
		crosshair.hit_timer = .15
		crosshair.queue_redraw()
	else:
		var scenery: Dictionary = run.ray(eye,end)
		end = scenery.get("position",end)
	var cue := Rules.apply_shot(state,config,run.elapsed,rng)
	actor.play_firearm_recoil(cue.pitch_kick_deg,cue.yaw_kick_deg)
	ShotFX.play(run,start,end,false)
	run.sound.play_at("pop",start,-4.,7.)
	run.island_event.emit(&"shot",{"contact":contact.is_finite(),"end":end})
