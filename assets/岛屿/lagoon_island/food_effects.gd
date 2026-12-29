extends Node3D
## Burnt food never applies a marine stun. Separate clocks keep both sources intact.
const SECONDS := 6.
const DAMAGE := 2.
var run
var status := {}
var reduced := false
var haze: ColorRect
var skin_flush: ShaderMaterial
var outfit_flush: ShaderMaterial
var previous_overlays := {}


func setup(host) -> void:
	run = host
	run.body.view_changed.connect(_on_view_changed)


func restore(saved: Dictionary) -> void:
	status = saved
	_visuals()


func clear() -> void:
	status.clear()
	_visuals()


func poisoned() -> bool:
	return status.get("remaining",0.)>0.


func nauseous() -> bool:
	return status.get("nausea",0.)>0.


func consume_odd() -> void:
	if poisoned() and not status.get("weak",false):
		return
	if not poisoned():
		status.beat = 1.
	status.remaining = 3.
	status.weak = true


func consume(grade: int) -> void:
	if grade<3:
		return
	if not poisoned():
		status.beat = 1.
	status.erase("weak")
	status.remaining = SECONDS
	if grade==4:
		status.nausea = SECONDS
	run.life.hurt()
	_visuals()


func moonfin(grade: int) -> void:
	if grade in [1,2]:
		run.state.moon_seconds = maxf(run.state.moon_seconds,15. if grade==1 else 20.)


func attack_speed() -> float:
	return 1.2 if run.state.moon_seconds>0. else 1.


func tick(dt: float) -> void:
	if run.state.moon_seconds>0. and not run.busy() and not run.map.voyage.book.visible:
		run.state.moon_seconds = maxf(0.,run.state.moon_seconds-dt)
	if not poisoned():
		return
	if not run.busy() and not run.map.voyage.book.visible:
		status.remaining = maxf(0.,status.remaining-dt)
		status.nausea = maxf(0.,status.get("nausea",0.)-dt)
		status.beat -= dt
		if status.beat<.0001:
			status.beat += 1.
			run.damage(1. if status.get("weak",false) else DAMAGE,Vector3.ZERO,&"food")
		if not poisoned():
			clear()
			return
	_visuals()


func _prepare() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -2
	add_child(layer)
	haze = ColorRect.new()
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var effect := ShaderMaterial.new()
	effect.shader = preload("food_nausea.gdshader")
	haze.material = effect
	layer.add_child(haze)
	haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skin_flush = ShaderMaterial.new()
	skin_flush.shader = preload("food_flush.gdshader")
	outfit_flush = skin_flush.duplicate()
	skin_flush.set_shader_parameter("skin_atlas",true)


func _on_view_changed(_first_person: bool) -> void:
	_visuals()


func _clear_flush() -> void:
	for mesh in previous_overlays:
		if is_instance_valid(mesh) and mesh.material_overlay in [skin_flush,outfit_flush]:
			mesh.material_overlay = previous_overlays[mesh]
	previous_overlays.clear()


func _visuals() -> void:
	if not nauseous():
		if haze:
			haze.hide()
		_clear_flush()
		return
	if not haze:
		_prepare()
	var t: float = SECONDS-status.nausea
	var fade := smoothstep(0.,.38,t)*smoothstep(0.,.6,status.nausea)
	haze.visible = not reduced
	haze.material.set_shader_parameter("strength",fade)
	if run.body.first_person:
		_clear_flush()
		return
	# Overlay only the skinned body and clothing, never held tools or the view arms.
	if previous_overlays.is_empty():
		var avatar: DockhandAvatar = run.body.avatar
		previous_overlays[avatar.body] = avatar.body.material_overlay
		avatar.body.material_overlay = skin_flush
		for mesh: MeshInstance3D in avatar.wardrobe.find_children("*","MeshInstance3D",true,false):
			previous_overlays[mesh] = mesh.material_overlay
			mesh.material_overlay = outfit_flush
	skin_flush.set_shader_parameter("strength",fade)
	outfit_flush.set_shader_parameter("strength",fade)
