extends Node3D
## Burnt food never applies a marine stun. Separate clocks keep both sources intact.
const SECONDS := 6.
const DAMAGE := 2.
var run
var status := {}
var reduced := false
var haze: ColorRect
var vapor: Node3D
var head := -1


func setup(host) -> void:
	run = host
	head = run.body.avatar.skeleton.find_bone("head")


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


func tick(dt: float) -> void:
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
	vapor = Node3D.new()
	add_child(vapor)
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	var fog := ShaderMaterial.new()
	fog.shader = preload("food_vapor.gdshader")
	for i in 9:
		var ball := MeshInstance3D.new()
		vapor.add_child(ball)
		ball.mesh = puff
		ball.material_override = fog
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 5:
		var line: MeshInstance3D = run.art.shape(vapor,Vector3.ZERO,Vector3.ONE,"251c31",1)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _visuals() -> void:
	if not haze:
		if not nauseous():
			return
		_prepare()
	haze.visible = nauseous() and not reduced
	vapor.visible = nauseous() and not run.body.first_person and run.body.avatar.visible
	if not nauseous():
		return
	var t: float = SECONDS-status.nausea
	var fade := smoothstep(0.,.38,t)*smoothstep(0.,.6,status.nausea)
	haze.material.set_shader_parameter("strength",fade)
	if not vapor.visible:
		return
	var rig: Skeleton3D = run.body.avatar.skeleton
	var base: Vector3 = rig.to_global(rig.get_bone_global_pose(head).origin) if head>=0 else run.body.global_position+Vector3.UP*1.52
	vapor.global_position = base+Vector3.UP*.61
	vapor.rotation.y = run.cam.rotation.y
	for i in 9:
		var ball := vapor.get_child(i) as Node3D
		var age := fposmod(t*.87+i*.37,1.)
		var phase := i*2.4+t*.85
		ball.position = Vector3(.24*sin(phase),.21*age,.11*cos(phase))
		ball.scale = Vector3(1.18,.95,1.)*(.23+.23*sin(PI*age))
		ball.transparency = 1.-.89*fade*sin(PI*age)
	for i in 5:
		var line := vapor.get_child(i+9) as Node3D
		var length := .125+.044*sin(i*2.7+t*4.)
		line.position = Vector3((i-2)*.08,-length*.48-.03,.095)
		line.scale = Vector3(.013,length,.013)
		line.transparency = 1.-fade
