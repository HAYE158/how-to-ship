extends Node3D
## Rebuild only on an ownership change. Food colour derives from the saved clock.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Heat := preload("island_heat.gd")
const Crab := preload("res://assets/营地/roasting_crab.gd")
const I := Items.Id
const SPACING := .39
var cook
var art
var pieces: Array[Node3D] = []
var plating: Array[Node3D] = []
var finishes: Array = []
var returns: Array[Node3D] = []
var box: Node3D
var revision := -1
var coals: Array[StandardMaterial3D] = []
var flames := Node3D.new()
var steam := Node3D.new()
var fog := ShaderMaterial.new()


func setup(kitchen, artist) -> void:
	cook = kitchen
	art = artist
	add_child(flames)
	add_child(steam)
	for i in 4:
		var ember := StandardMaterial3D.new()
		ember.emission_enabled = true
		ember.emission = Color("ff4713").lerp(Color("ff9629"),i*.21)
		coals.append(ember)
	fog.shader = preload("food_vapor.gdshader")
	for i in 9:
		var x := (i-4)*.115
		for j in 3:
			var index := i*3+j
			var coal: MeshInstance3D = art.shape(self,Vector3(x,-.048,(j-1)*.163),Vector3(.089,.041,.127+.019*sin(index*2.)),"393538")
			coal.rotation.y = sin(index*9.)*.31
			coal.material_override = coals[(i*3+j*j+i*j)%4]
		var fire := ShaderMaterial.new()
		fire.shader = preload("res://assets/营地/campfire_flame.gdshader")
		fire.set_shader_parameter("variation",i*2.73)
		var tongue := _quad(flames,fire)
		tongue.position = Vector3(x,.048,.18*sin(i*2.1))
		tongue.rotation.y = .7*sin(i*1.2)
		tongue.scale = Vector3(.082,.19+.046*sin(i*1.7),1.)
		_quad(steam,fog)
		_quad(steam,fog)
	animate()


func _quad(parent: Node3D, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.mesh = QuadMesh.new()
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func aim_slot(cam: Camera3D) -> int:
	var eye := to_local(cam.global_position)
	var direction := global_basis.inverse()*(-cam.global_basis.z)
	var hit = Plane(Vector3.UP,0.).intersects_ray(eye,direction)
	return cook.nearest_free(1.+hit.x/SPACING if hit!=null else 1.)


func _model(id: int, height: float, width: float) -> Node3D:
	var pivot: Node3D = art.anchor(self)
	var model: Node3D = art.item(pivot,id,height)
	var child := model.get_child(0) as Node3D
	Items.tint_fish(child,id)
	Items.tint_cooked(child,id)
	if id in [I.GOOD_CRAB,I.ORDINARY_CRAB]:
		Crab.set_doneness(Crab.apply_to(child),1.,0.)
	if id in [I.RABBIT,I.SQUIRREL,I.ROAST_RABBIT,I.ROAST_SQUIRREL]:
		model.rotation.z = 1.32
	elif cook.equipment(id):
		model.rotation.z = PI*.43
		model.rotation.x = -.35
	var bounds := Items.model_bounds(model,pivot)
	var ratio := minf(1.,width/maxf(.001,bounds.get_longest_axis_size()))
	model.scale *= ratio
	model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*ratio
	pivot.position.y = .004
	return pivot


func refresh() -> void:
	if revision==cook.stage_revision:
		return
	revision = cook.stage_revision
	for item in returns:
		item.hide()
		item.queue_free()
	returns.clear()
	for i in mini(3,cook.pending.size()):
		var gear := _model(int(cook.pending[i].id),.25,.32)
		gear.position = Vector3((i-1)*.37,-.29,.37)
		gear.rotation.z = -.53
		returns.append(gear)
	for part in pieces:
		part.hide()
		part.queue_free()
	pieces.clear()
	finishes.clear()
	if box:
		box.hide()
		box.queue_free()
		box = null
	for i in cook.staged_items.size():
		var id: int = cook.staged_items[i]
		var item := _model(id,.22,.33)
		item.position.x = (cook.staged_slots[i]-1)*SPACING
		pieces.append(item)
		item.set_meta("gear",cook.equipment(id))
		var grade: int = cook.stage_heat(i)
		var mats := Heat.style(item,id,grade,cook.is_cooking() and not cook.equipment(id))
		if not mats.is_empty():
			finishes.append([mats,grade])
	if cook.is_ready():
		box = _model(cook.ready_meal_id,.22,.59)
		Heat.style(box,cook.ready_meal_id,cook.batch_heat)
	animate()


func finish(only_gear: bool) -> void:
	# Move just the old meshes to an unpickable animation list.
	plating.assign(pieces)
	pieces.clear()
	finishes.clear()
	if only_gear:
		fog.set_shader_parameter("dark_tint",Vector3(.006,.004,.012))
		fog.set_shader_parameter("light_tint",Vector3(.076,.053,.09))
	elif cook.cooking_meal_id==I.MEAL_ODD:
		fog.set_shader_parameter("dark_tint",Vector3(.16,.033,.29))
		fog.set_shader_parameter("light_tint",Vector3(.72,.26,.98))
	else:
		fog.set_shader_parameter("dark_tint",Vector3(.72,.83,.92))
		fog.set_shader_parameter("light_tint",Vector3(1.,.98,.9))


func animate() -> void:
	var progress: float = cook.cook_ratio()
	var hot := smoothstep(0.,.065,progress)
	for i in coals.size():
		var glow := hot*(.22+.15*i+.12*sin(progress*43.+i*1.8))
		coals[i].albedo_color = Color("393538").lerp(Color("b44021"),glow)
		coals[i].emission_energy_multiplier = glow
	flames.visible = hot>0.
	if flames.visible:
		flames.scale.y = maxf(.01,hot)
		for row in finishes:
			var base: float = [0.,.27,.62,.8,.94][row[1]]
			for mat: ShaderMaterial in row[0]:
				mat.set_shader_parameter("browning",lerpf(base,1.,progress))
		for i in pieces.size():
			if pieces[i].get_meta("gear"):
				pieces[i].rotation.z = sin(progress*240.+i)*.065
				pieces[i].position.y = .009+.016*absf(sin(progress*139.+i))
	steam.visible = cook.serving>0.
	if not steam.visible:
		if box:
			box.scale = Vector3.ONE
		for item in plating:
			item.queue_free()
		plating.clear()
		return
	var phase: float = 1.-cook.serving/cook.SERVE_SECONDS
	for item in plating:
		if item.get_meta("gear"):
			item.position.y = .012+.38*sin(PI*phase)
			item.rotation.z = phase*TAU
			item.scale = Vector3.ONE*maxf(.001,1.-smoothstep(.42,.92,phase))
		else:
			item.scale = Vector3.ONE*maxf(.001,1.-smoothstep(0.,.33,phase))
	if box:
		box.scale = Vector3.ONE*maxf(.001,smoothstep(.16,.51,phase)+.055*sin(PI*smoothstep(.38,.65,phase)))
	steam.global_basis = cook.run.cam.global_basis
	for i in steam.get_child_count():
		var puff := steam.get_child(i) as MeshInstance3D
		var age := clampf((phase-.38*fposmod(i*.381,1.))*1.62,0.,1.)
		var angle := i*2.4
		puff.global_position = to_global(Vector3(.145*cos(angle)+.056*sin(age*6.+angle),.095+(.33+.095*sin(angle))*age,.1*sin(angle)))
		puff.scale = Vector3(.63+.19*sin(angle),1.28,1.)*(.09+.28*age)
		puff.transparency = 1.-.46*sin(PI*age)
