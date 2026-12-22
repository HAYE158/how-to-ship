extends CanvasLayer
## Post-process the rendered world before the HUD. Never infer an injury from loading or OP edits.
const DURATION := .46
const INTERVAL := .76
var run
var sheet := ColorRect.new()
var copy := BackBufferCopy.new()
var fx := ShaderMaterial.new()
var reduced := false
var gray := 0.
var danger := false
var pulse := 0.
var pulses := 0
var _age := INTERVAL
var _strength := 0.


func setup(host) -> void:
	run = host
	layer = -1
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.shader = preload("damage_feedback.gdshader")
	sheet.material = fx
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	run.island_event.connect(_on_event)
	reset()


func _on_event(kind: StringName, hit: Dictionary) -> void:
	if kind!=&"health_lost" or hit.after>=hit.before:
		return
	if _age>=INTERVAL:
		pulses += 1
		_age = 0.
		_strength = .34+minf(.23,float(hit.before-hit.after)*.015)


func reset() -> void:
	_age = INTERVAL
	_strength = 0.
	tick(0.)


func tick(dt: float) -> void:
	_age += dt
	var hp: float = run.life.health if run.revival<=0. else 100.
	gray = .94*clampf((50.-hp)/50.,0.,1.)
	danger = hp>0. and hp<20.
	pulse = _strength*smoothstep(0.,.055,_age)*(1.-smoothstep(.065,DURATION,_age))
	if reduced:
		pulse *= .22
	visible = run.revival<=0. and (gray>0. or pulse>0.)
	# A second screen reader needs the already distorted colour buffer.
	copy.visible = visible and run.food.haze!=null and run.food.haze.visible
	if visible:
		fx.set_shader_parameter("gray",gray)
		fx.set_shader_parameter("pulse",pulse)
