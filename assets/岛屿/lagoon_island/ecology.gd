extends Node3D
## Harvest state belongs to this island run. The saved map contains only sockets.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Bar := preload("res://scripts/prototype/shore_hotbar.gd")
const FOOD := [Items.Id.BERRY, Items.Id.COCONUT, Items.Id.TREE_FRUIT]
const HAND_FRUITS := [
	Items.Id.BERRY, Items.Id.COCONUT, Items.Id.TREE_FRUIT,
	Items.Id.ROAST_BERRY, Items.Id.ROAST_COCONUT, Items.Id.ROAST_TREE_FRUIT,
]
const FRUIT_HEIGHT := [.19,.282,.214]
const FAUNA := [Items.Id.RABBIT,Items.Id.SQUIRREL]
const MOUTH := .48
const REACH := 2.85
const Features := preload("island_features.gd")
const HP_MAX := 100.
const SATIETY_FLOOR := 50.
const HUNGER_PER_SEC := .2
const REGEN_HP_PER_SEC := 1.5
const SATIETY_PER_HP := .15
const REGEN_DELAY := 3.

class Site:
	var item: int
	var base: Vector3
	var sockets: Array[Vector3] = []
	var fruits: Array[MeshInstance3D] = []
	var cooldown := 0.
	var loose := false
	var available := true
	var special := false
	var parted := false

class Den:
	var who: Node3D
	var home: Vector3
	var path: PackedVector3Array
	var progress := 0.
	var clock := 0.
	var returning := false
	var rabbit: bool
	var guiding := false

var cam: Camera3D
var rng := RandomNumberGenerator.new()
var sites: Array[Site] = []
var finds: Array[Site] = []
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
var journey
var hurt_clock := REGEN_DELAY
var regen_active := false
var hiding := {}
var player: Node3D
var _panel_styles := {}
var _bite_sfx_played := false
var _eat_cam_dip := 0.0
var _hand_base_scale := Vector3.ONE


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
		var base := _xyz(data.base)
		if int(data.animal) != 0:
			_den(base, int(data.animal)==1)
		if int(data.type)<0 or data.points.is_empty():
			continue
		var site := Site.new()
		site.item = FOOD[int(data.type)]
		site.base = base
		for pt: Array in data.points:
			site.sockets.append(_xyz(pt))
		_grow(site)
		sites.append(site)


func _xyz(pt: Array) -> Vector3:
	return Vector3(pt[0],pt[1],pt[2])


func _fruit(item: int, pos: Vector3) -> MeshInstance3D:
	var fruit := Items.scene_for(item).instantiate() as MeshInstance3D
	add_child(fruit)
	fruit.position = pos
	fruit.set_meta("branch_origin",pos)
	fruit.rotation.y = rng.randf_range(0,TAU)
	fruit.visibility_range_end = 62.
	fruit.visibility_range_end_margin = 6.
	return fruit


func _grow(site: Site) -> void:
	var anchors := site.sockets.duplicate()
	var count := rng.randi_range(1,3)
	if site.item == Items.Id.BERRY:
		count = rng.randi_range(1,3)
		if sites.is_empty() or site == sites[0]:
			# The camp grove always bears fruit, including a cluster above the leaves.
			site.fruits.append(_fruit(site.item,anchors.pop_back()))
			count = 3
	elif site.item == Items.Id.TREE_FRUIT:
		count = rng.randi_range(2,4)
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


# Only the hedge shader parts around the walker. The fruit stays on its
# original socket so the prompt, pickup and pistol target agree.
func _part_branches(site: Site, _dt: float) -> void:
	site.parted = player.position.distance_squared_to(site.base)<1.85*1.85


func _shelter(den: Den,dt: float) -> void:
	var away := (den.home-player.position).slide(Vector3.UP)
	var step := .63*(1.-smoothstep(.34,1.38,away.length()))
	var dest := den.home
	if step>.01:
		var dir := away.normalized() if away.length()>.07 else -cam.basis.z.slide(Vector3.UP).normalized()
		var floor_hit := _ground(den.home+dir*step)
		if floor_hit and absf(floor_hit.position.y-den.home.y)<.24:
			dest = floor_hit.position
		den.who.rotation.y = lerp_angle(den.who.rotation.y,atan2(dir.x,dir.z),1.-exp(-dt*6.))
	den.who.position = den.who.position.lerp(dest+Vector3.UP*(.012*sin(draw_time*3.)),1.-exp(-dt*9.))
	den.who.show()


func _animals(delta: float) -> void:
	for den in dens:
		if den.guiding or (journey and den.who.get_meta("pulled",0.)>journey.elapsed):
			continue
		if hiding.has(den):
			hiding[den] -= delta
			if hiding[den]>0.:
				den.who.hide()
				continue
			hiding.erase(den)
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
			if journey:
				_shelter(den,delta)
			else:
				den.who.hide()
			continue
		if den.progress<=0. and den.clock>0.:
			if journey:
				_shelter(den,delta)
			else:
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
		den.who.visible = journey!=null or den.progress>.21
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
	for site: Site in sites+finds:
		if site.fruits.is_empty() or not site.available:
			continue
		var to := site.base-player.position
		if absf(to.y)>1.44:
			continue
		to.y = 0.
		var reach := 2.1 if site.loose or site.special else REACH
		if to.length()>reach:
			continue
		var dot := to.normalized().dot(-cam.basis.z.slide(Vector3.UP).normalized())
		if dot<.46 and to.length()>.73:
			continue
		var priority := dot-.14*to.length()+(.38 if site.loose else (.28 if site.special else 0.))
		if priority>score:
			score = priority
			target = site


func collect(site: Site = null, picked: MeshInstance3D = null) -> bool:
	if site!=null:
		target = site
	else:
		_aim()
	if target==null or eating>=0.:
		return false
	if not target.available or target.fruits.is_empty():
		return false
	var removed: MeshInstance3D = picked if picked!=null else target.fruits.back()
	if not is_instance_valid(removed) or removed.is_queued_for_deletion() or not target.fruits.has(removed):
		return false
	if journey and target.special:
		if not journey.bag.insert_item(target.item):
			return false
		_mark_collected(target)
		journey.bag.sync()
		flash = .45
	elif not receive(target.item):
		return false
	target.fruits.erase(removed)
	removed.queue_free()
	if target.fruits.is_empty():
		if target.loose:
			sites.erase(target)
		elif not target.special:
			target.cooldown = Items.FOOD[target.item].regrow
	_aim()
	return true


func _mark_collected(site: Site) -> void:
	var trails = journey.map.trails
	if site == trails.shell:
		journey.state.shell_day = trails.day
	elif site == trails.cache:
		journey.state.cache_day = trails.day


func knock_fruit(site: Site, fruit: MeshInstance3D) -> Vector3:
	if site == null or fruit == null or not is_instance_valid(fruit) or not site.fruits.has(fruit):
		return Vector3.INF
	var pos := fruit.global_position
	site.fruits.erase(fruit)
	if journey and site.special:
		_mark_collected(site)
	fruit.queue_free()
	if site.fruits.is_empty():
		if site.loose:
			sites.erase(site)
		elif not site.special:
			site.cooldown = Items.FOOD[site.item].regrow
	_aim()
	return pos


func receive(item: int) -> bool:
	if journey:
		if not journey.bag.receive(item):
			return false
		flash = .45
		return true
	var slot := slots.find(0)
	if slot<0:
		blocked = .46
		return false
	slots[slot] = item
	if selected<0 or slots[selected]==0 or selected==slot:
		equip(slot)
	flash = .45
	return true


func _in_hand() -> int:
	if journey:
		return journey.bag.held()
	return slots[selected] if selected>=0 else 0


func cancel_eating() -> void:
	eating = -1.
	_bite_sfx_played = false
	_clear_eat_cam_dip()
	if player != null and player.has_method("set_eat_progress"):
		player.set_eat_progress(-1.0)
	if hand:
		hand.rotation.x = 0.


func equip(index: int) -> void:
	cancel_eating()
	if hand:
		hand.queue_free()
		hand = null
	selected = index
	var id := _in_hand()
	if not id or (journey and (id not in HAND_FRUITS or journey.skiff.mode==2 or journey.revival>0.)):
		return
	hand = Items.scene_for(id).instantiate()
	Items.tint_cooked(hand, id)
	if journey:
		journey.bag.Heat.style(hand,id,journey.bag.held_heat())
	cam.add_child(hand)
	if hand is GeometryInstance3D:
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.position = Vector3(.39,-.45,-.72)
	_hand_base_scale = Vector3.ONE*(.53 if id in [Items.Id.COCONUT, Items.Id.ROAST_COCONUT] else .66)
	hand.scale = _hand_base_scale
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
	var at := FOOD.find(site.item)
	var h: float = FRUIT_HEIGHT[at] if at>=0 and at<FRUIT_HEIGHT.size() else .19
	site.fruits.append(_fruit(site.item,site.base+Vector3.UP*h))
	sites.append(site)
	slots[selected] = 0
	equip(-1)
	_aim()
	return true


func _clear_eat_cam_dip() -> void:
	if _eat_cam_dip != 0.0 and cam != null:
		cam.v_offset -= _eat_cam_dip
		_eat_cam_dip = 0.0


func eat() -> void:
	if eating >= 0. or (journey != null and (journey.revival > 0. or journey.vehicles.boosting)):
		return
	var id := _in_hand()
	if Items.is_edible(id) and (journey != null or hand != null):
		eating = 0.
		_bite_sfx_played = false
		if hand == null and player != null and player.has_method("set_eat_progress"):
			player.set_eat_progress(0.0)


func _feed(delta: float) -> void:
	if hand != null:
		var rest := Vector3(.39,-.251,-.72)
		rest.y += sin(draw_time*3.)*.008
		if eating<0.:
			hand.position = hand.position.lerp(rest,1.-exp(-delta*12.))
			hand.scale = _hand_base_scale
			return
		eating += delta
		var ratio := clampf(eating / MOUTH, 0.0, 1.0)
		if journey and not player.first_person:
			player.set_eat_progress(ratio)
		var f := smoothstep(0., 0.55, ratio)
		var chew := smoothstep(0.32, 0.45, ratio) * (1.0 - smoothstep(0.92, 1.0, ratio))
		var bob := sin((ratio - 0.32) * TAU * 2.6) * 0.022 * chew
		hand.position = rest.lerp(Vector3(0,-.106 + bob,-.128),f)
		hand.position.y += sin(PI*f)*.124
		hand.rotation.x = -f*.72
		hand.scale = _hand_base_scale * (1.0 - 0.18 * smoothstep(0.55, 1.0, ratio))
	else:
		if eating < 0.:
			return
		eating += delta
		var ratio := clampf(eating / MOUTH, 0.0, 1.0)
		if player != null and player.has_method("set_eat_progress"):
			player.set_eat_progress(ratio)
	var eat_u := clampf(eating / MOUTH, 0.0, 1.0)
	var nod_env := smoothstep(0.28, 0.44, eat_u) * (1.0 - smoothstep(0.86, 1.0, eat_u))
	var next_dip := -0.022 * maxf(0.0, sin((eat_u - 0.28) * TAU * 2.2)) * nod_env
	if cam != null:
		cam.v_offset += next_dip - _eat_cam_dip
		_eat_cam_dip = next_dip
	if not _bite_sfx_played and eat_u >= 0.42:
		_bite_sfx_played = true
		if journey != null and journey.sound != null and cam != null:
			journey.sound.play_at("bite", cam.global_position - cam.global_basis.z * 0.35, -3.5, 4.0)
	if eating>=MOUTH:
		var id := _in_hand()
		eating = -1.
		_bite_sfx_played = false
		_clear_eat_cam_dip()
		if player != null and player.has_method("set_eat_progress"):
			player.set_eat_progress(-1.0)
		if not Items.is_edible(id):
			return
		var stats: Dictionary = Items.FOOD[id]
		hunger = minf(100.,hunger+float(stats.satiety))
		health = minf(100.,health+float(stats.health))
		if journey:
			if id==Items.Id.MEAL_ODD:
				journey.food.consume_odd()
			else:
				if id==Items.Id.ROAST_MOONFIN:
					journey.food.moonfin(journey.bag.held_heat())
				journey.food.consume(journey.bag.held_heat())
			journey.bag.take()
			# The food and its immediate effects belong to the same snapshot.
			journey.capture_live_state()
			journey.state.commit()
			journey.tone(540, .14)
		else:
			slots[selected] = 0
			equip(-1)
		flash = .54


func hurt() -> void:
	## Callers deal the damage themselves; this only restarts the regen delay.
	hurt_clock = 0.


func restart_regen() -> void:
	## A loaded save or a fresh preset is not an injury, but regen still waits one delay.
	hurt_clock = 0.


func _resting() -> bool:
	return journey!=null and journey.rest>=0


func _vitals(delta: float) -> void:
	regen_active = false
	if not Features.VITALS_REGEN or journey==null or _resting() or journey.revival>0.:
		return
	if health<=0. or health>=HP_MAX or hurt_clock<REGEN_DELAY:
		return
	var budget := hunger-SATIETY_FLOOR
	if budget<=0.:
		return
	var gain := minf(REGEN_HP_PER_SEC*delta,minf(HP_MAX-health,budget/SATIETY_PER_HP))
	if gain<=0.:
		return
	health += gain
	hunger = maxf(SATIETY_FLOOR,hunger-gain*SATIETY_PER_HP)
	regen_active = true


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
		if journey and walking and not site.loose and site.item==Items.Id.BERRY:
			_part_branches(site,delta)
		if site.cooldown>0.:
			site.cooldown -= delta
			if site.cooldown<=0.:
				_grow(site)
	hurt_clock += delta
	if not walking:
		return
	draw_time += delta
	flash = maxf(0.,flash-delta)
	blocked = maxf(0.,blocked-delta)
	if not _resting():
		hunger = maxf(0.,hunger-HUNGER_PER_SEC*delta)
	_feed(delta)
	_vitals(delta)
	_aim()
	hud.queue_redraw()


func _panel(rect: Rect2, fill: Color, border: Color, width: int, radius: int) -> void:
	var fill_key := fill.to_rgba32()
	var border_key := border.to_rgba32()
	var style_key := (width << 8) | clampi(radius, 0, 255)
	var by_border: Dictionary = _panel_styles.get(fill_key, {})
	if by_border.is_empty():
		_panel_styles[fill_key] = by_border
	var by_meta: Dictionary = by_border.get(border_key, {})
	if by_meta.is_empty():
		by_border[border_key] = by_meta
	var panel: StyleBoxFlat = by_meta.get(style_key)
	if panel == null:
		panel = StyleBoxFlat.new()
		panel.bg_color = fill
		panel.set_corner_radius_all(radius)
		panel.border_color = border
		panel.set_border_width_all(width)
		panel.shadow_color = Color("10232659")
		panel.shadow_size = 6
		panel.shadow_offset = Vector2(0,3)
		by_meta[style_key] = panel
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
			var id := slots[i]
			var icon: Texture2D = Bar.FISH_ICON if Items.fish_tier(id)>0 else (Bar.BAIT_ICON if Items.is_shop_bait(id) else Bar.ICONS.get(id))
			if journey and id == Items.Id.PISTOL:
				icon = journey.bag.pistol_icon()
			var grade: int = journey.bag.heat_at(i) if journey else 0
			if icon:
				var color: Color = journey.bag.Heat.TINT[grade] if grade else Items.fish_tint(id)
				hud.draw_texture_rect(icon,Rect2(p-Vector2(25,25),Vector2(54,54)),false,color)
			if grade:
				for step in 4:
					hud.draw_circle(p+Vector2(-15.+step*10.,22.),3.5,Color("ffbb57") if step<grade else Color("112224"))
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
	if target and not journey:
		var at := center+Vector2(0,160 if journey and target.parted else 44)
		_panel(Rect2(at-Vector2(40,19),Vector2(80,38)),pine,accent,1,19)
		hud.draw_texture_rect(Bar.ICONS[target.item],Rect2(at-Vector2(34,15),Vector2(30,30)),false)
		var amount := "+"+str(Items.FOOD[target.item].satiety) if target.item in FOOD else "×1"
		hud.draw_string(font,at+Vector2(-2,6),amount,HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
		hud.draw_arc(center,8,0,TAU,24,cream,2,true)
	if not journey or (_in_hand()!=Items.Id.PISTOL and not journey.busy() and not journey.map.voyage.book.visible):
		hud.draw_circle(center,3.3,Color("133c396d"))
		hud.draw_circle(center,2.1,cream)
	if eating>=0.:
		hud.draw_arc(center,13,-PI/2,TAU*eating/MOUTH-PI/2,36,accent,3,true)
