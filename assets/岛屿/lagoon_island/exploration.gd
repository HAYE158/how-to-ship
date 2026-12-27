extends Node3D
## Local environmental clues. All state belongs to this instance of LagoonIsland.
const Ecology := preload("ecology.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const DAY := 1200.0
const SUNSET := DAY * .5
const BRANCH_START := 245.
const TIDE_SECONDS := 55.0
const SHELL := Vector3(-122.72,-.49,-11.64)
const HOLLOW := Vector3(77.48,1.92,31.99)
const DRIPS := [Vector3(-26.88,10.079,-32.15),Vector3(-28.53,10.079,-34.27),Vector3(-30.35,10.079,-35.56)]
const GUIDE_ROUTE := [Vector2(64.23,32.15),Vector2(66.52,32.58),Vector2(69.6,33.54),
		Vector2(73.2,33.69),Vector2(75.58,33.79),Vector2(77.32,32.11)]
var ecology: Ecology
var sea: ShaderMaterial
var tide := 0.
var time := 0.
var day := -1
var shell := Ecology.Site.new()
var cache := Ecology.Site.new()
var guide: Ecology.Den
var carried: MeshInstance3D
var track := Curve3D.new()
var distance := 0.
var retreat := false
var rest := 1.5
var gate: StaticBody3D
var vines: Array[Node3D] = []
var opened := false
var spread := 0.
var rings: Array[ShaderMaterial] = []
var beads: Array[MeshInstance3D] = []
var sound: Array[AudioStreamPlayer3D] = []
var pulse := 0.
var sheen: OmniLight3D


func setup(life: Ecology, island: Node3D, ocean: ShaderMaterial, photo: bool) -> void:
	ecology = life
	sea = ocean
	time = TIDE_SECONDS*.5 if photo else 0.
	shell.special = true
	shell.base = SHELL
	shell.item = Items.Id.TIDE_OPAL
	cache.special = true
	cache.base = HOLLOW
	ecology.finds.append(shell)
	ecology.finds.append(cache)
	sheen = _light(SHELL+Vector3.UP*.75,"b3ffec",2.,2.2)
	_light(HOLLOW+Vector3(-.45,.36,.3),"ffce72",.82,1.94)
	for den in ecology.dens:
		if not den.rabbit and den.home.distance_to(Vector3(64.23,1.53,32.15))<.32:
			guide = den
			guide.guiding = true
			break
	assert(guide!=null)
	_setup_echoes(island)
	_update_day()
	_update_tide()


func _light(pos: Vector3, tint: String, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = Color(tint)
	lamp.light_energy = energy
	lamp.omni_range = reach
	add_child(lamp)
	return lamp


func restore_clock(state) -> void:
	time = state.world_time
	day = -1
	_update_day()
	for site in [shell, cache]:
		if (state.shell_day if site==shell else state.cache_day)==day:
			for item in site.fruits:
				item.queue_free()
			site.fruits.clear()
	_update_tide()


func _update_day() -> void:
	var current := floori(time/DAY)
	if day==current:
		return
	day = current
	# Uncollected stock is replaced rather than added to. A collected shell
	# stays gone for the rest of the day, including subsequent low tides.
	if shell.fruits.is_empty():
		var opal := ecology._fruit(shell.item,SHELL+Vector3.UP*.291)
		opal.rotation = Vector3(-.89,-.49,0)
		opal.scale = Vector3.ONE*1.39
		shell.fruits.append(opal)
	for item in cache.fruits:
		item.queue_free()
	cache.fruits.clear()
	cache.item = [Items.Id.TREE_FRUIT,Items.Id.BERRY,Items.Id.COCONUT][day%3]
	var fruit := ecology._fruit(cache.item,HOLLOW+Vector3.UP*(.25 if day%3==2 else .18))
	cache.fruits.append(fruit)
	if carried:
		carried.queue_free()
	carried = Items.scene_for(cache.item).instantiate()
	guide.who.add_child(carried)
	carried.position = Vector3(0,.255,-.294)
	carried.scale = Vector3.ONE*(.29 if day%3==2 else .44)
	ecology.target = null


func _update_tide() -> void:
	tide = .45+.59*cos(time*TAU/TIDE_SECONDS)
	sea.set_shader_parameter("arch_tide",tide)
	shell.available = tide<=.16
	sheen.light_energy = (.37+.19*sin(time*3.7)) if shell.available and shell.fruits else 0.


func _setup_echoes(island: Node3D) -> void:
	gate = StaticBody3D.new()
	gate.name = "NorthBriar"
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.76,4.91,.51)
	collider.shape = box
	gate.add_child(collider)
	gate.position = Vector3(-30.22,12.93,-47)
	add_child(gate)
	for key in ["BriarL","BriarR"]:
		vines.append(island.get_node(key))
	_light(Vector3(-30.32,11.96,-38.7),"a6dbd4",2.25,6.6)
	_light(Vector3(-29.85,12.61,-45.3),"ffc576",4.8,7.7)
	_light(Vector3(-30.52,13.29,-50.4),"b9e9ff",3.4,5.75)
	for i in DRIPS.size():
		var mark := MeshInstance3D.new()
		var patch := PlaneMesh.new()
		patch.size = Vector2.ONE*(1.86+i*.24)
		mark.mesh = patch
		mark.position = DRIPS[i]
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ripple := ShaderMaterial.new()
		ripple.shader = preload("echo.gdshader")
		ripple.render_priority = 3
		ripple.set_shader_parameter("age",1.)
		mark.material_override = ripple
		rings.append(ripple)
		add_child(mark)
		var drop := MeshInstance3D.new()
		var lens := SphereMesh.new()
		lens.radius = .045
		lens.height = .145
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color("abebff")
		glass.emission_enabled = true
		glass.emission = Color("8df6eb")
		lens.material = glass
		drop.mesh = lens
		drop.hide()
		add_child(drop)
		beads.append(drop)
		var tap := AudioStreamPlayer3D.new()
		tap.stream = _drip(i)
		tap.position = DRIPS[i]
		tap.max_distance = 16.
		tap.unit_size = 2.4
		tap.volume_db = -6.+1.6*i
		tap.attenuation_filter_cutoff_hz = 7600.
		add_child(tap)
		sound.append(tap)


func _drip(index: int) -> AudioStreamWAV:
	# Rising bubble resonance, with shorter reflections deeper in the fissure.
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 24000
	var pcm := PackedByteArray()
	pcm.resize(2*stream.mix_rate)
	var delay := .19-index*.04
	var pitch := 515.+index*118.
	for i in stream.mix_rate:
		var t := float(i)/stream.mix_rate
		var value := 0.
		for j in 4:
			var s := t-j*delay
			if s<0. or s>.26:
				continue
			var tone := sin(TAU*(pitch*s+820.*s*s))+.22*sin(TAU*2.33*pitch*s)
			value += tone*minf(1.,s*440.)*exp(-s*24.)*pow(.49,j)
		pcm.encode_s16(i*2,roundi(20900.*value))
	stream.data = pcm
	return stream


func _echo(delta: float) -> void:
	if ecology.cam.position.distance_squared_to(DRIPS[1])<400.:
		for i in rings.size():
			var a := fposmod(pulse-.7*i,3.7)
			var age := fposmod(a+delta,3.7)
			if age<a and DisplayServer.get_name()!="headless":
				sound[i].play()
			rings[i].set_shader_parameter("age",minf(1.,age/1.54))
			beads[i].visible = age>2.86
			if beads[i].visible:
				beads[i].position = DRIPS[i]+Vector3.UP*(3.46-4.9*pow(age-2.86,2))
		pulse = fmod(pulse+delta,3.7)
	if ecology.walking and not opened:
		var p := ecology.player.position
		if p.z>=-46.98 and p.z< -43.6 and absf(p.x+30)<2.08 and absf(p.y-11.)<1.6:
			opened = true
	if opened and spread<1.:
		spread = minf(1.,spread+delta/1.32)
		var offset := smoothstep(0.,1.,spread)*2.54
		vines[0].position.x = -30.22-offset
		vines[1].position.x = -30.22+offset
		if spread>.66:
			gate.collision_layer = 0


func _build_track() -> void:
	for i in range(GUIDE_ROUTE.size()-1):
		var a: Vector2 = GUIDE_ROUTE[i]
		var b: Vector2 = GUIDE_ROUTE[i+1]
		var pieces := ceili(a.distance_to(b)/.28)
		for j in range(pieces):
			var p := a.lerp(b,float(j)/pieces)
			var hit := ecology._ground(Vector3(p.x,1.78,p.y))
			if not hit.is_empty():
				track.add_point(hit.position)
	track.add_point(HOLLOW+Vector3(-.1,-.04,.045))


func _guide(delta: float) -> void:
	if track.point_count==0:
		_build_track()
	if ecology.cam.position.distance_squared_to(guide.home)>900.:
		guide.who.hide()
		distance = 0.
		retreat = false
		rest = 1.5
		return
	if rest>0.:
		rest -= delta
		guide.who.hide()
		return
	var length := track.get_baked_length()
	var foot := track.sample_baked(distance)
	if ecology.walking and ecology.player.position.distance_squared_to(foot)<5.29:
		retreat = true
	var speed := 4.65 if retreat else 2.3+.48*sin(distance*2.)
	var next := clampf(distance+(-1. if retreat else 1.)*speed*delta,0.,length)
	var step := track.sample_baked(next)-foot
	if step.length_squared()>.000001:
		var yaw := atan2(-step.x,-step.z)
		guide.who.rotation.y = lerp_angle(guide.who.rotation.y,yaw,clampf(18.*delta,0.,1.))
	distance = next
	var hop := absf(sin(distance*PI/.64))
	guide.who.position = track.sample_baked(distance)+Vector3.UP*hop*.093
	guide.who.rotation.x = -.13*sin(distance*TAU/.64)
	guide.who.visible = distance>.46
	carried.visible = not retreat
	if distance>=length or (retreat and distance<=.01):
		rest = 5. if retreat else 13.
		guide.who.hide()
		distance = 0.
		retreat = false


func _physics_process(delta: float) -> void:
	time += delta
	_update_day()
	_update_tide()
	_echo(delta)
	_guide(delta)
