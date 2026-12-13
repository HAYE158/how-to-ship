extends Node3D
## Harvest state belongs to this island run. The saved map contains only sockets.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Bar := preload("res://scripts/prototype/shore_hotbar.gd")
const FOOD := [Items.Id.BERRY, Items.Id.COCONUT, Items.Id.TREE_FRUIT]
const FAUNA := [Items.Id.RABBIT,Items.Id.SQUIRREL]
const MOUTH := .48
const REACH := 2.85

class Site:
	var item: int
	var base: Vector3
	var sockets: Array[Vector3] = []
	var fruits: Array[MeshInstance3D] = []
	var cooldown := 0.
	var loose := false

class Den:
	var who: Node3D
	var home: Vector3
	var path: PackedVector3Array
	var progress := 0.
	var clock := 0.
	var returning := false
	var rabbit: bool

var cam: Camera3D
var rng := RandomNumberGenerator.new()
var sites: Array[Site] = []
var dens: Array[Den] = []
var target: Site
var slots: Array[int] = [0,0,0,0]
var selected := -1
var hand: MeshInstance3D
var hunger := 55.
var health := 100.
var eating := -1.
var hud: Control
var flash := 0.
var blocked := 0.
var draw_time := 0.
var walking := false
var player: Node3D


func setup(view: Camera3D, layout: Array, repeatable: bool) -> void:
	cam = view
	if repeatable:
		rng.seed = 120313
	else:
		rng.randomize()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_paint)
	hud.hide()
	for data: Dictionary in layout:
		var site := Site.new()
		site.item = FOOD[int(data.type)]
		site.base = _xyz(data.base)
		for pt: Array in data.points:
			site.sockets.append(_xyz(pt))
		if int(data.animal) != 0:
			_den(site.base, int(data.animal)==1)
		_grow(site)
		sites.append(site)


func _xyz(pt: Array) -> Vector3:
	return Vector3(pt[0],pt[1],pt[2])


func _fruit(item: int, pos: Vector3) -> MeshInstance3D:
	var fruit := Items.scene_for(item).instantiate() as MeshInstance3D
	add_child(fruit)
	fruit.position = pos
	fruit.rotation.y = rng.randf_range(0,TAU)
	fruit.visibility_range_end = 62.
	fruit.visibility_range_end_margin = 6.
	return fruit


func _grow(site: Site) -> void:
	var anchors := site.sockets.duplicate()
	var count := rng.randi_range(1,3)
	if site.item == Items.Id.BERRY:
		count = rng.randi_range(0,4)
		if sites.is_empty() or site == sites[0]:
			# The camp grove always bears fruit, including a cluster above the leaves.
			site.fruits.append(_fruit(site.item,anchors.pop_back()))
			count = 3
		elif not site.fruits and site in sites:
			count = maxi(count,1)
	elif site.item == Items.Id.TREE_FRUIT:
		count = rng.randi_range(3,5)
	for i in mini(anchors.size(),count):
		var pos: Vector3 = anchors.pop_at(rng.randi_range(0,anchors.size()-1))
		site.fruits.append(_fruit(site.item,pos))
	site.cooldown = Items.FOOD[site.item].regrow if site.fruits.is_empty() else 0.


func _den(origin: Vector3, rabbit: bool) -> void:
	var den := Den.new()
	den.rabbit = rabbit
	den.home = origin
	den.clock = rng.randf_range(0.,4.) if not dens.is_empty() else 0.
	den.who = Items.scene_for(FAUNA[0 if rabbit else 1]).instantiate()
	add_child(den.who)
	den.who.position = origin
	den.who.scale = Vector3.ONE*(1.48 if rabbit else .99)
	if rabbit:
		var eyes := StandardMaterial3D.new()
		eyes.albedo_color = Color("352523")
		eyes.roughness = .26
		for part in ["Sculpt/LeftEyeRelief","Sculpt/RightEyeRelief"]:
			var eye := den.who.get_node(part) as MeshInstance3D
			eye.material_override = eyes
			eye.scale *= 1.46
		var nose := StandardMaterial3D.new()
		nose.albedo_color = Color("d78378")
		den.who.get_node("Sculpt/Nose").material_override = nose
	den.who.hide()
	dens.append(den)


func _ground(p: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.21,p-Vector3.UP*1.82)
	if player is CharacterBody3D:
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _path(den: Den) -> void:
	var best := PackedVector3Array()
	var start := .84 if den == dens[0] else rng.randf_range(-PI,PI)
	for i in 14:
		var a := start+i*2.4
		var dir := Vector3(sin(a),0,cos(a))
		den.path = PackedVector3Array([den.home])
		for j in range(1,7):
			var hit := _ground(den.home+dir*(j*.315))
			if hit.is_empty() or hit.collider.name != "Terrain_Body" or absf(den.path[-1].y-hit.position.y)>.24:
				break
			if Vector2(hit.position.x+30.4,hit.position.z+30.4).length()<10.45:
				break
			den.path.append(hit.position)
		if den.path.size()>best.size():
			best = den.path
		if best.size()==7:
			break
	den.path = best
	if den.path.size()<2:
		den.path.clear()


func _animals(delta: float) -> void:
	for den in dens:
		if den.home.distance_squared_to(cam.position)>2704.:
			den.who.hide()
			continue
		if den.path.is_empty():
			_path(den)
			if den.path.is_empty():
				continue
		var danger := walking and den.home.distance_squared_to(player.position)<12.25
		den.clock -= delta
		if danger or (den.progress>=1. and den.clock<=0.):
			den.returning = true
		if den.returning and den.progress<=0.:
			den.clock = rng.randf_range(2.2,5.)
			den.returning = false
			den.who.hide()
			continue
		if den.progress<=0. and den.clock>0.:
			den.who.hide()
			continue
		var dest := 0. if den.returning else 1.
		den.progress = move_toward(den.progress,dest,delta*(1.64 if den.returning else .63))
		if den.progress==1. and den.clock<=0.:
			den.clock = rng.randf_range(5.,9.)
		var steps := den.path.size()-1
		var progress := den.progress*steps
		var j := mini(floori(progress),steps-1)
		var tangent := den.path[j+1]-den.path[j]
		var hop := absf(sin(den.progress*PI*(4 if den.rabbit else 7)))
		den.who.visible = den.progress>.21
		den.who.position = den.path[j].lerp(den.path[j+1],progress-j)
		den.who.position.y += hop*(.164 if den.rabbit else .077)
		var facing := atan2(-tangent.x,-tangent.z)+(PI if den.returning else 0.)
		den.who.rotation.y = lerp_angle(den.who.rotation.y,facing+.18*sin(den.clock*3.),minf(delta*14.,1.))
		den.who.rotation.x = -.18*hop+.035*sin(den.clock*4.1)


func set_walker(body: Node3D) -> void:
	player = body
	walking = body != null
	hud.visible = walking
	eating = -1.
	target = null
	if hand:
		hand.visible = walking
	if walking:
		_aim()
		hud.queue_redraw()


func _aim() -> void:
	target = null
	var score := -INF
	for site in sites:
		if site.fruits.is_empty():
			continue
		var to := site.base-player.position
		if absf(to.y)>1.44:
			continue
		to.y = 0.
		var reach := REACH if not site.loose else 2.1
		if to.length()>reach:
			continue
		var dot := to.normalized().dot(-cam.basis.z.slide(Vector3.UP).normalized())
		if dot<.46 and to.length()>.73:
			continue
		var priority := dot-.14*to.length()+(.38 if site.loose else 0.)
		if priority>score:
			score = priority
			target = site


func collect() -> bool:
	_aim()
	if target==null or eating>=0.:
		return false
	var slot := slots.find(0)
	if slot<0:
		blocked = .46
		return false
	slots[slot] = target.item
	var removed: MeshInstance3D = target.fruits.pop_back()
	removed.queue_free()
	if target.fruits.is_empty():
		if target.loose:
			sites.erase(target)
		else:
			target.cooldown = Items.FOOD[target.item].regrow
	if selected<0 or slots[selected]==0 or selected==slot:
		equip(slot)
	flash = .45
	_aim()
	return true


func equip(index: int) -> void:
	eating = -1.
	if hand:
		hand.queue_free()
		hand = null
	selected = index
	if index<0 or slots[index]==0:
		return
	hand = Items.scene_for(slots[index]).instantiate()
	cam.add_child(hand)
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.position = Vector3(.39,-.45,-.72)
	hand.scale = Vector3.ONE*(.53 if slots[index]==Items.Id.COCONUT else .66)
	hand.rotation_degrees = Vector3(-8,7,-17)


func drop() -> bool:
	if hand==null or eating>=0.:
		return false
	var dir := -cam.basis.z.slide(Vector3.UP).normalized()
	var hit := _ground(player.position+dir*1.46)
	if hit.is_empty() or hit.normal.y<.76 or hit.position.y<.1 or absf(hit.position.y-player.position.y)>1.:
		return false
	var site := Site.new()
	site.base = hit.position
	site.item = slots[selected]
	site.loose = true
	var h: float = [.19,.282,.214][FOOD.find(site.item)]
	site.fruits.append(_fruit(site.item,site.base+Vector3.UP*h))
	sites.append(site)
	slots[selected] = 0
	equip(-1)
	_aim()
	return true


func eat() -> void:
	if hand!=null and eating<0.:
		eating = 0.


func _feed(delta: float) -> void:
	if hand==null:
		return
	var rest := Vector3(.39,-.251,-.72)
	rest.y += sin(draw_time*3.)*.008
	if eating<0.:
		hand.position = hand.position.lerp(rest,1.-exp(-delta*12.))
		return
	eating += delta
	var f := smoothstep(0.,MOUTH,eating)
	hand.position = rest.lerp(Vector3(0,-.106,-.128),f)
	hand.position.y += sin(PI*f)*.124
	hand.rotation.x = -f*.72
	if eating>=MOUTH:
		var stats: Dictionary = Items.FOOD[slots[selected]]
		hunger = minf(100.,hunger+stats.satiety)
		health = minf(100.,health+stats.health)
		slots[selected] = 0
		flash = .54
		equip(-1)


func action(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key>=KEY_1 and key<KEY_1+slots.size():
			equip(key-KEY_1 if key-KEY_1!=selected else -1)
			return true
		if key==KEY_E:
			collect()
			return true
		if key==KEY_Q:
			drop()
			return true
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				eat()
				return true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var direction := -1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1
				equip(posmod(selected+direction,slots.size()) if selected>=0 else 0)
				return true
	return false


func _physics_process(delta: float) -> void:
	_animals(delta)
	for site in sites:
		if site.cooldown>0.:
			site.cooldown -= delta
			if site.cooldown<=0.:
				_grow(site)
	if not walking:
		return
	draw_time += delta
	flash = maxf(0.,flash-delta)
	blocked = maxf(0.,blocked-delta)
	hunger = maxf(0.,hunger-.2*delta)
	_feed(delta)
	_aim()
	hud.queue_redraw()


func _panel(rect: Rect2, fill: Color, border: Color, width: int, radius: int) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.set_corner_radius_all(radius)
	panel.border_color = border
	panel.set_border_width_all(width)
	panel.shadow_color = Color("10232659")
	panel.shadow_size = 6
	panel.shadow_offset = Vector2(0,3)
	hud.draw_style_box(panel,rect)


func _paint() -> void:
	var center := hud.size*.5
	var base := Vector2(center.x,hud.size.y-78)
	var accent := Color("ffe9a1")
	var cream := Color("fff8df")
	var pine := Color("103331e8")
	var font := ThemeDB.fallback_font
	for i in slots.size():
		var picked := i==selected
		var p := base+Vector2((i-(slots.size()-1)*.5)*82.,-7 if picked else 0)
		if blocked>0.:
			p.x += 6.*blocked*sin(blocked*56.)
		var rim := accent if picked else Color("acd8cfa3")
		_panel(Rect2(p-Vector2(37,37),Vector2(74,74)),Color("27584eee") if picked else pine,
				Color("fc9276") if blocked>0. else rim,3 if picked else 1,18)
		if slots[i]!=0:
			hud.draw_texture_rect(Bar.ICONS[slots[i]],Rect2(p-Vector2(25,25),Vector2(54,54)),false)
		hud.draw_string(font,p+Vector2(-26,-14),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,cream)
		if picked:
			hud.draw_circle(p+Vector2(0,31),2.8,accent)
	# Satiety meter and fruit silhouette occupy the same baseline as the cards.
	var top := base+Vector2(-152,-72)
	_panel(Rect2(top-Vector2(9,15),Vector2(322,30)),pine,Color("86bfb071"),1,15)
	var tint := Color("f7b34e").lerp(cream,flash)
	hud.draw_circle(top+Vector2(10,2),6,tint)
	hud.draw_line(top+Vector2(10,-3),top+Vector2(15,-8),Color("b1e38c"),3,true)
	hud.draw_line(top+Vector2(28,0),top+Vector2(256,0),Color("092526"),8,true)
	hud.draw_line(top+Vector2(28,0),top+Vector2(28+2.28*hunger,0),tint,6,true)
	hud.draw_string(font,top+Vector2(265,5),str(ceili(hunger)),HORIZONTAL_ALIGNMENT_CENTER,37,16,cream)
	if target:
		var at := center+Vector2(0,44)
		_panel(Rect2(at-Vector2(40,19),Vector2(80,38)),pine,accent,1,19)
		hud.draw_texture_rect(Bar.ICONS[target.item],Rect2(at-Vector2(34,15),Vector2(30,30)),false)
		hud.draw_string(font,at+Vector2(-2,6),"+"+str(Items.FOOD[target.item].satiety),HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
		hud.draw_arc(center,8,0,TAU,24,cream,2,true)
	hud.draw_circle(center,3.3,Color("133c396d"))
	hud.draw_circle(center,2.1,cream)
	if eating>=0.:
		hud.draw_arc(center,13,-PI/2,TAU*eating/MOUTH-PI/2,36,accent,3,true)
