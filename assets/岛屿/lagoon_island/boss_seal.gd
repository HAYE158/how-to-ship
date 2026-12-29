extends Node3D
## Rising beads and airborne rings show the landing positions without ground decals.
const RADII := [3.,7.,11.]
const SEA_RADII := [3.,7.,11.,15.,19.]
var radii := RADII
var at_sea := false
const HALF := .8
const BODY := .35
const HEIGHT := 6.8
const COUNT := 72
const NOTICE := "潮压 · 减速 60%　站进两环之间"
const WATER := preload("boss_seal.gdshader")
var centre: Vector3
var top: float
var bands: Array[MeshInstance3D] = []
var beads := MultiMesh.new()
var sources := PackedVector3Array()
var pearl := ShaderMaterial.new()
var tint := ShaderMaterial.new()
var shine := ShaderMaterial.new()
var screen := CanvasLayer.new()
var water: ShaderMaterial


static func touches(distance: float, rings := RADII) -> bool:
	for radius: float in rings:
		if absf(distance-radius)<=HALF+BODY+.00001:
			return true
	return false


func hits(director, foot: Vector3) -> bool:
	if not touches((foot-centre).slide(Vector3.UP).length(),radii):
		return false
	var floor_at: Vector3 = centre if at_sea else director.cues.ground(foot,top)
	return absf(foot.y-floor_at.y)<=2.1 and director.in_disc(centre,radii.back()+HALF+BODY+.001,foot)


func setup(fx, at: Vector3, ceiling: float, water_fight := false) -> void:
	at_sea = water_fight
	radii = SEA_RADII if at_sea else RADII
	centre = at
	top = ceiling
	water = fx._material(WATER)
	water.set_shader_parameter("base_y",at.y)
	water.set_shader_parameter("offshore",at_sea)
	var bubble := SphereMesh.new()
	bubble.radial_segments = 10
	bubble.rings = 8
	beads.transform_format = MultiMesh.TRANSFORM_3D
	beads.use_custom_data = true
	beads.mesh = bubble
	beads.instance_count = COUNT*radii.size()
	for radius: float in radii:
		var ribbon: MeshInstance3D = fx.seal_band(at,radius,HALF,top,water,at_sea)
		ribbon.reparent(self)
		bands.append(ribbon)
		for j in COUNT:
			var a := TAU*(j+.32+.22*sin(j*7.31+radius))/COUNT+radius
			var axis := Vector3(cos(a),0,sin(a))
			var seed_at := at+axis*(radius+.62*sin(j*4.3))
			sources.append(seed_at if at_sea else fx.ground(seed_at,top))
			var i := sources.size()-1
			var travel := at+axis*radius-sources[i]
			beads.set_instance_transform(i,Transform3D(Basis.IDENTITY,sources[i]))
			beads.set_instance_custom_data(i,Color(travel.x,travel.y,travel.z,fposmod(i*.618,1.)))
	var spray := MultiMeshInstance3D.new()
	spray.extra_cull_margin = HEIGHT+2.
	spray.multimesh = beads
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pearl.shader = preload("seal_beads.gdshader")
	pearl.set_shader_parameter("centre",centre)
	spray.material_override = pearl
	add_child(spray)
	screen.layer = -2
	add_child(screen)
	var wash := ColorRect.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.shader = preload("seal_light.gdshader")
	tint.set_shader_parameter("reduced",fx.run.feedback.reduced)
	wash.material = tint
	var light := ColorRect.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(light)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shine.shader = preload("seal_glow.gdshader")
	light.material = shine
	animate(0.)


static func lift(t: float) -> float:
	var rise := smoothstep(.16,.69,t)
	var fall := pow(clampf((t-.858)/.142,0.,1.),2.6)
	return rise*(1.-fall)


func animate(t: float, after := 0.) -> void:
	var height := lift(t)
	water.set_shader_parameter("level",height*HEIGHT)
	water.set_shader_parameter("phase",t)
	water.set_shader_parameter("after",after)
	tint.set_shader_parameter("phase",t)
	tint.set_shader_parameter("after",after)
	shine.set_shader_parameter("phase",t)
	shine.set_shader_parameter("after",after)
	for node in bands:
		node.visible = (height*HEIGHT>.35 if at_sea else t>.26) and after<1.
	pearl.set_shader_parameter("phase",t)
	pearl.set_shader_parameter("level",height*HEIGHT)
	beads.visible_instance_count = 0 if t<.13 or t>=.83 else -1


func dismiss() -> void:
	screen.hide()
	hide()
