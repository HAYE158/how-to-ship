extends Node3D

signal creature_attack(source: String, target_id: int, position: Vector3, damage: int)

const Items := preload("res://scripts/prototype/shore_items.gd")
const SpawnPoint := preload("res://scripts/prototype/wildlife_spawn.gd")
const Habitat := preload("res://scripts/prototype/wildlife_habitat.gd")
const CrabAppearance := preload("res://assets/营地/roasting_crab.gd")
const Item := Items.Id
const TEST_HP := 10
const HIT_LAYER := 1 << 4
const PICKUP_LAYER := 1 << 5
const BODY_LAYER := 1 << 8
const PICKUP_DISTANCE := 2.8
const GROUND_LAYER := 1
const BOAT_LAYER := 1 << 7
const ESCAPE_DEPTH := 0.38

class Site:
	var root: Node3D
	var name: String
	var item: int
	var scale := 1.0
	var small := false
	var boss := false
	var health := 0
	var model: Node3D
	var hurtbox: Area3D
	var brace_body: StaticBody3D
	var brace_shape: CollisionShape3D
	var living_bounds: AABB
	var health_label: Label3D
	var pickup: Area3D
	var pickup_volume: CollisionShape3D
	var loot := PackedInt32Array()
	var token := 0
	var rod := -1
	var respawn_delay_ms: int
	var respawn_at := -1
	var rendered_token := -1
	var rendered_loot := PackedInt32Array()
	var loot_visual: Node3D
	var key_model: Node3D
	var catch_id := 0
	var owner_id := 0
	var hostile := false
	var escape_direction := Vector3.ZERO
	var escape_ready_at := 0
	var expires_at := 0
	var attack_ready_at := 0
	var pose_target := Transform3D.IDENTITY
	var habitat: Habitat
	var home := Vector3.ZERO
	var generation := 0
	var received_generation := -1
	var aggressor := 0
	var stolen_item := Item.EMPTY

var _sites: Array[Site] = []
var _drops: Dictionary[int, Site] = {}
var _catches: Dictionary[int, Site] = {}
var _water_depth: Callable
var _replica := false
var _rng := RandomNumberGenerator.new()
var _camp_points := PackedVector3Array()
var _palms := PackedVector3Array()
var _next_token := 1
var _boss_key_issued := false
var _focused: Site
var _floating_keys: Array[Node3D] = []
var _outline := _highlight_material(Color("#c1f6c8"), 0.025)
var _key_glow := _highlight_material(Color("#ffd25c"), 0.018)


func build(markers: Node3D, water_depth: Callable, camp_points: PackedVector3Array, palm_grove: Node3D) -> void:
	_water_depth = water_depth
	_camp_points = camp_points
	if palm_grove != null:
		for palm in palm_grove.get_children():
			if palm is Node3D:
				_palms.append(palm.global_position)
	var grass := markers.get_node_or_null("Grass") as Habitat
	var beach := markers.get_node_or_null("Beach") as Habitat
	var templates := {}
	for habitat in [grass, beach]:
		if habitat != null:
			habitat.read_outline()
			templates[habitat] = []
	for child in markers.get_children():
		if not child is SpawnPoint:
			continue
		var marker := child as SpawnPoint
		if marker.species in [SpawnPoint.Species.CRAB, SpawnPoint.Species.LOBSTER]:
			continue
		var habitat: Habitat
		if not marker.is_boss_badger():
			if marker.species <= SpawnPoint.Species.BADGER:
				habitat = grass
			elif marker.species >= SpawnPoint.Species.JELLYFISH:
				habitat = beach
		if habitat != null:
			templates[habitat].append(marker)
			if templates[habitat].size() > habitat.capacity:
				continue
		_add_spawn_site(marker, habitat)
	for habitat: Habitat in templates:
		var choices: Array = templates[habitat]
		if not choices.is_empty():
			for index in range(choices.size(), habitat.capacity):
				_add_spawn_site(choices[index % choices.size()], habitat)
	reset()


func _add_spawn_site(marker: SpawnPoint, habitat: Habitat) -> void:
	var site := _new_site(marker)
	site.habitat = habitat
	if habitat != null:
		site.respawn_delay_ms = roundi(habitat.respawn_seconds * 1000.0)
	if marker.is_animal():
		_build_animal(site, marker.model_scene())
		site.hurtbox.set_meta(&"wildlife_site", _sites.size() - 1)


func reset() -> void:
	for token in _drops.keys():
		_remove_drop(token)
	for token in _catches.keys():
		_remove_catch(token)
	_boss_key_issued = false
	for site in _sites:
		_spawn_site(site, Time.get_ticks_msec())


func _spawn_site(site: Site, now: int) -> void:
	site.respawn_at = -1
	site.aggressor = 0
	site.stolen_item = Item.EMPTY
	site.token = 0
	site.loot = PackedInt32Array()
	site.health = TEST_HP if site.hurtbox != null else 0
	if site.habitat != null and not _pick_spawn_point(site):
		site.health = 0
		site.respawn_at = now + 1500
		return
	site.generation += 1
	site.home = site.root.global_position
	site.attack_ready_at = now + 800
	if site.hurtbox == null:
		_spawn_loot(site, PackedInt32Array([site.item]))


func _pick_spawn_point(site: Site) -> bool:
	for attempt in range(50):
		var point := site.habitat.sample(_rng)
		if not site.habitat.contains(point) or _near_camp(point) or _tree_obstructs(point, point, 0.2):
			continue
		var floor := _floor_at(point, GROUND_LAYER, point.y)
		if floor.is_empty() or floor.normal.y < 0.72:
			continue
		point.y = floor.position.y
		if float(_water_depth.call(point)) > -0.14:
			continue
		var occupied := false
		for other in _sites:
			if other != site and (other.health > 0 or other.token > 0) \
					and other.root.global_position.distance_squared_to(point) < 1.8:
				occupied = true
				break
		if not occupied:
			site.root.global_position = point
			site.root.rotation.y = _rng.randf_range(-PI, PI)
			return true
	return false


func damage(index: int, amount: int, attacker := 0) -> bool:
	var site := _sites[index]
	if site.health <= 0 or amount <= 0:
		return false
	if site.item == Item.FOX_MEAT and attacker != 0:
		site.aggressor = attacker
	if site.stolen_item != Item.EMPTY:
		drop_item(site.stolen_item, -1, site.root.global_transform)
		site.stolen_item = Item.EMPTY
		site.attack_ready_at = Time.get_ticks_msec() + 4000
	site.health = maxi(0, site.health - amount)
	if site.health == 0:
		site.aggressor = 0
		var items := PackedInt32Array([site.item])
		if site.boss and not _boss_key_issued:
			items.append(Item.CAMP_KEY)
			_boss_key_issued = true
		_spawn_loot(site, items)
	return true


func damage_catch(id: int, amount: int) -> bool:
	var site: Site = _catches.get(id)
	if site == null or amount <= 0:
		return false
	site.health = maxi(0, site.health - amount)
	if site.health == 0:
		drop_item(site.item, -1, site.root.global_transform)
		_remove_catch(id)
	return true


func spawn_catch(item: int, owner_id: int, hostile: bool, feet: Vector3, landing: Vector3, now: int) -> void:
	var direction := _flat_direction(feet, landing)
	var point := feet + direction * 0.9
	var floor := _floor_at(point, GROUND_LAYER | BOAT_LAYER, feet.y)
	if not floor.is_empty():
		point.y = floor.position.y
	var id := _next_token
	_next_token += 1
	var site := _create_catch(id, item, owner_id, hostile, Transform3D(Basis.IDENTITY, point))
	site.escape_direction = _nearest_water_direction(point, direction)
	site.escape_ready_at = now + 1500
	site.expires_at = now + (45000 if hostile else 28000)
	site.attack_ready_at = now + 1100


func _create_catch(id: int, item: int, owner_id: int, hostile: bool, pose: Transform3D) -> Site:
	var site := Site.new()
	site.root = Node3D.new()
	site.root.name = "Catch%d" % id
	add_child(site.root)
	site.root.global_transform = pose
	site.pose_target = pose
	site.catch_id = id
	site.owner_id = owner_id
	site.hostile = hostile
	site.item = item
	site.name = Items.LABELS[item]
	site.small = true
	site.scale = 0.33 if item == Item.CRAB else 0.62
	site.health = TEST_HP
	_add_pickup_area(site)
	_build_animal(site, Items.scene_for(item))
	Items.tint_fish(site.model.get_child(0) as Node3D, item)
	site.hurtbox.set_meta(&"catch_id", id)
	site.brace_body.collision_layer = 0
	if not hostile:
		site.token = id
		site.loot = PackedInt32Array([item])
		site.pickup.set_meta(&"catch_id", id)
		site.pickup.collision_layer = PICKUP_LAYER
		var box := site.pickup_volume.shape as BoxShape3D
		box.size = site.living_bounds.size + Vector3.ONE * 0.2
		site.pickup.position = site.living_bounds.get_center() + Vector3.UP * 0.065
	# The two areas overlap. Pickups are selected through the shared live hitbox.
	_catches[id] = site
	return site


func _remove_catch(id: int) -> void:
	var site := _catches[id]
	if _focused == site:
		_set_focus(null)
	_catches.erase(id)
	site.hurtbox.collision_layer = 0
	site.pickup.collision_layer = 0
	site.root.hide()
	site.root.queue_free()


func catch_snapshot() -> Dictionary:
	var snapshot := {}
	for id in _catches:
		var site := _catches[id]
		snapshot[id] = [site.item, site.owner_id, site.hostile, site.health, site.root.global_transform]
	return snapshot


func apply_catches(snapshot: Dictionary) -> void:
	for id in _catches.keys():
		if not snapshot.has(id):
			_remove_catch(id)
	for id in snapshot:
		var record: Array = snapshot[id]
		var site := _catches[id] if _catches.has(id) else _create_catch(id, record[0], record[1], record[2], record[4])
		site.health = record[3]
		site.health_label.text = "%s  %d / %d HP" % [site.name, site.health, TEST_HP]
		if site.hostile:
			site.health_label.modulate = Color("#ffc18a")


func motion_snapshot() -> Array:
	var catches := {}
	for id in _catches:
		catches[id] = _catches[id].root.global_transform
	var wildlife := {}
	for index in range(_sites.size()):
		var site := _sites[index]
		if site.habitat != null and site.health > 0:
			wildlife[index] = [site.generation, site.root.global_transform]
	return [catches, wildlife]


func apply_motion(state: Array) -> void:
	var catches: Dictionary = state[0]
	for id in catches:
		if _catches.has(id):
			_catches[id].pose_target = catches[id]
	var wildlife: Dictionary = state[1]
	for index in wildlife:
		var site := _sites[index]
		if site.health > 0 and site.received_generation == wildlife[index][0]:
			site.pose_target = wildlife[index][1]


func set_replica(value: bool) -> void:
	_replica = value
	for site in _sites:
		site.received_generation = -1


func tick(now: int, delta: float, players: Dictionary, boat: Node3D) -> bool:
	var changed := false
	for site in _sites:
		if site.respawn_at >= 0 and now >= site.respawn_at:
			_spawn_site(site, now)
			changed = true
		elif site.habitat != null and site.health > 0 and _tick_animal(site, now, delta, players):
			changed = true
	for id in _catches.keys():
		var site := _catches[id]
		if now >= site.expires_at or (not site.hostile and _tick_fleeing_catch(site, delta, now)):
			_remove_catch(id)
			changed = true
		elif site.hostile and _tick_hostile_catch(site, delta, now, players, boat):
			changed = true
	return changed


func _tick_fleeing_catch(site: Site, delta: float, now: int) -> bool:
	var position := site.root.global_position
	if now >= site.escape_ready_at and float(_water_depth.call(position)) > ESCAPE_DEPTH:
		return true
	var speed := 0.85 if site.item == Item.CRAB else 1.15
	var next := position + site.escape_direction * speed * delta
	var floor := _floor_at(next, GROUND_LAYER | BOAT_LAYER, position.y)
	if not floor.is_empty():
		next.y = floor.position.y
		if next.y - position.y > 0.27:
			return false
	elif float(_water_depth.call(next)) != -INF:
		next.y += float(_water_depth.call(next)) - ESCAPE_DEPTH - 0.02
	_orient_and_place(site, next, site.escape_direction, PI * 0.5 if site.item == Item.CRAB else 0.0)
	return now >= site.escape_ready_at and float(_water_depth.call(next)) > ESCAPE_DEPTH


func _tick_hostile_catch(site: Site, delta: float, now: int, players: Dictionary, boat: Node3D) -> bool:
	var position := site.root.global_position
	var target_id := _nearest_player(position, players, 20.0)
	if target_id == 0:
		return false
	var record: Array = players[target_id]
	var target: Vector3 = record[0]
	var boat_distance := _flat_distance_squared(position, boat.global_position)
	if (record[1] and boat_distance < 25.0) or boat_distance < _flat_distance_squared(position, target) * 0.7:
		target = boat.global_position
		target_id = 0
	var reach := 1.6 if target_id == 0 else 0.8
	var direction := _flat_direction(position, target)
	if _flat_distance_squared(position, target) <= reach * reach and absf(position.y - target.y) < 1.85:
		if now >= site.attack_ready_at:
			site.attack_ready_at = now + 1250
			creature_attack.emit(site.name, target_id, target, 2)
			return true
		return false
	var next := position + direction * delta * 2.2
	var floor := _floor_at(next, GROUND_LAYER, position.y)
	var depth: float = _water_depth.call(next)
	if not floor.is_empty() and (depth == -INF or floor.position.y > next.y + depth - 0.14):
		if floor.position.y - position.y > 0.4:
			return false
		next.y = floor.position.y
	elif depth != -INF:
		next.y += depth + 0.05
	_orient_and_place(site, next, direction)
	return false


func _tick_animal(site: Site, now: int, delta: float, players: Dictionary) -> bool:
	var position := site.root.global_position
	match site.item:
		Item.RABBIT, Item.SQUIRREL:
			var intruder := _nearest_player(position, players, 4.8)
			if intruder != 0:
				var threat: Vector3 = players[intruder][0]
				var away := _flat_direction(threat, position)
				_step_land(site, away, 2.65 if site.item == Item.RABBIT else 2.35, delta)
		Item.FOX_MEAT:
			if site.aggressor == 0:
				return false
			var record: Array = players.get(site.aggressor, [])
			if record.is_empty() or not site.habitat.contains(record[0]) or _near_camp(record[0]):
				site.aggressor = 0
				return true
			return _hunt(site, site.aggressor, record[0], 2.45, 1, now, delta)
		Item.RACCOON_MEAT:
			return _tick_raccoon(site, now, delta)
		Item.BADGER_MEAT:
			var intruder := _nearest_player(site.home, players, 4.2)
			if intruder != 0:
				var target: Vector3 = players[intruder][0]
				if site.habitat.contains(target) and not _near_camp(target):
					return _hunt(site, intruder, target, 1.65, 2, now, delta)
			if _flat_distance_squared(position, site.home) > 0.19:
				_step_land(site, _flat_direction(position, site.home), 1.05, delta)
		Item.JELLYFISH:
			var clock := now * 0.00042 + site.home.z
			var drift := site.home + Vector3(cos(clock) * 1.35, 0, sin(clock) * 1.35)
			if _flat_distance_squared(position, drift) > 0.04:
				_step_land(site, _flat_direction(position, drift), 0.45, delta)
	return false


func _hunt(site: Site, target_id: int, target: Vector3, speed: float, damage_value: int,
		now: int, delta: float) -> bool:
	var position := site.root.global_position
	if _flat_distance_squared(position, target) < 0.92 and absf(target.y - position.y) < 0.9:
		if now >= site.attack_ready_at and _move_path_clear(position, target, 0.08):
			site.attack_ready_at = now + 1300
			creature_attack.emit(site.name, target_id, target, damage_value)
			return true
	else:
		_step_land(site, _flat_direction(position, target), speed, delta)
	return false


func _tick_raccoon(site: Site, now: int, delta: float) -> bool:
	var position := site.root.global_position
	if site.stolen_item != Item.EMPTY:
		if _flat_distance_squared(position, site.home) > 0.30:
			_step_land(site, _flat_direction(position, site.home), 2.0, delta)
		return false
	if now < site.attack_ready_at:
		return false
	var target: Site
	var nearest := 36.0
	for drop: Site in _drops.values():
		var point := drop.root.global_position
		var distance := position.distance_squared_to(point)
		if distance < nearest and _edible_drop(drop.item) and site.habitat.contains(point) and not _near_camp(point):
			target = drop
			nearest = distance
	if target == null:
		return false
	var goal := target.root.global_position
	if nearest <= 0.55 and _move_path_clear(position, goal, 0.08):
		site.stolen_item = target.item
		_remove_drop(target.token)
		return true
	_step_land(site, _flat_direction(position, goal), 1.8, delta)
	return false


static func _edible_drop(item: int) -> bool:
	return Items.is_natural_bait(item) or item in [
		Item.GOOD_CRAB, Item.ORDINARY_CRAB, Item.FOX_MEAT, Item.RACCOON_MEAT, Item.BADGER_MEAT,
	]


func _step_land(site: Site, toward: Vector3, speed: float, delta: float) -> void:
	var position := site.root.global_position
	var margin := 0.12 if site.small else 0.25
	for turn: float in [0.0, 0.62, -0.62, 1.22, -1.22, 2.05, -2.05]:
		var direction := toward.rotated(Vector3.UP, turn)
		var lookahead := position + direction * maxf(0.25, speed * delta)
		if not site.habitat.contains(lookahead) or _near_camp(lookahead) \
				or not _move_path_clear(position, lookahead, margin):
			continue
		var next := position + direction * speed * delta
		var floor := _floor_at(next, GROUND_LAYER, position.y)
		if floor.is_empty() or floor.normal.y < 0.65 or absf(floor.position.y - position.y) > 0.22:
			continue
		next.y = floor.position.y
		if float(_water_depth.call(next)) > -0.08:
			continue
		_orient_and_place(site, next, direction)
		return


func _move_path_clear(from: Vector3, to: Vector3, margin: float) -> bool:
	if _tree_obstructs(from, to, margin):
		return false
	var lift := Vector3.UP * 0.19
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from + lift, to + lift, GROUND_LAYER)).is_empty()


func _tree_obstructs(from: Vector3, to: Vector3, margin: float) -> bool:
	var start := Vector2(from.x, from.z)
	var end := Vector2(to.x, to.z)
	var width := 0.26 + margin
	for palm in _palms:
		var center := Vector2(palm.x, palm.z)
		var closest := start if start == end else Geometry2D.get_closest_point_to_segment(center, start, end)
		if center.distance_squared_to(closest) < width * width:
			return true
	return false


func _near_camp(point: Vector3) -> bool:
	for camp in _camp_points:
		if _flat_distance_squared(point, camp) < 16.0:
			return true
	return false


func _nearest_water_direction(origin: Vector3, preferred: Vector3) -> Vector3:
	for distance: float in [1.0, 2.0, 3.0, 4.5, 6.0, 9.0, 13.0, 18.0]:
		for index: int in [0, 1, -1, 2, -2, 3, -3, 4]:
			var direction := preferred.rotated(Vector3.UP, index * PI / 4.0)
			var sample := origin + direction * distance
			var floor := _floor_at(sample, GROUND_LAYER | BOAT_LAYER, origin.y)
			if not floor.is_empty():
				sample.y = floor.position.y
			var depth: float = _water_depth.call(sample)
			if depth != -INF and (floor.is_empty() or depth > ESCAPE_DEPTH):
				return direction
	return preferred


func _floor_at(point: Vector3, layers: int, around_y: float) -> Dictionary:
	var top := Vector3(point.x, around_y + 3.0, point.z)
	var bottom := Vector3(point.x, around_y - 6.0, point.z)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, bottom, layers))


func _nearest_player(position: Vector3, players: Dictionary, radius: float) -> int:
	var nearest := 0
	var best := radius * radius
	for id in players:
		var target: Vector3 = players[id][0]
		var distance := position.distance_squared_to(target)
		if distance < best:
			best = distance
			nearest = id
	return nearest


func _orient_and_place(site: Site, position: Vector3, direction: Vector3, turn := 0.0) -> void:
	site.root.global_position = position
	if direction.length_squared() > 0.01:
		site.root.rotation.y = atan2(-direction.x, -direction.z) + turn


static func _flat_direction(from: Vector3, to: Vector3) -> Vector3:
	var offset := to - from
	offset.y = 0.0
	return offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD


static func _flat_distance_squared(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length_squared()


func snapshot() -> Array:
	var state := []
	for site in _sites:
		state.append([site.health, site.token, site.loot, site.generation, site.root.global_transform,
				site.aggressor, site.stolen_item])
	return state


func apply_snapshot(state: Array) -> void:
	for index in range(_sites.size()):
		var site := _sites[index]
		var record: Array = state[index]
		var died: bool = site.health > 0 and int(record[0]) == 0
		site.health = record[0]
		site.token = record[1]
		site.loot = record[2]
		if _replica and (site.received_generation != record[3] or died):
			site.received_generation = record[3]
			site.root.global_transform = record[4]
			site.pose_target = record[4]
		site.aggressor = record[5]
		site.stolen_item = record[6]
		if site.hurtbox != null:
			if site.health > 0 and site.hurtbox.collision_layer == 0:
				_set_body_bounds(site, site.living_bounds)
			elif site.health <= 0 and (not site.small or site.token == 0):
				site.brace_body.collision_layer = 0
			site.hurtbox.collision_layer = HIT_LAYER if site.health > 0 else 0
			site.model.visible = site.health > 0
			site.health_label.visible = site.health > 0
			site.health_label.text = "%s  %d / %d HP" % [site.name, site.health, TEST_HP]
			if site.aggressor != 0:
				site.health_label.text += " · 追击"
			if site.stolen_item != Item.EMPTY:
				site.health_label.text += " · 叼着" + Items.LABELS[site.stolen_item]
		if site.token != site.rendered_token or site.loot != site.rendered_loot:
			_render_loot(site)


func drop_item(item: int, rod: int, pose: Transform3D) -> int:
	var token := _next_token
	_next_token += 1
	_make_drop(token, item, rod, pose)
	return token


func drop_snapshot() -> Dictionary:
	var state := {}
	for token in _drops:
		var site := _drops[token]
		state[token] = [site.item, site.rod, site.root.global_transform]
	return state


func apply_drops(state: Dictionary) -> void:
	for token in _drops.keys():
		if not state.has(token):
			_remove_drop(token)
	for token in state:
		var record: Array = state[token]
		if not _drops.has(token):
			_make_drop(token, record[0], record[1], record[2])


func dropped_rod(token: int) -> int:
	var site: Site = _drops.get(token)
	return site.rod if site != null else -1


func dropped_rod_mask() -> int:
	var mask := 0
	for site in _drops.values():
		if site.rod >= 0:
			mask |= 1 << site.rod
	return mask


func dropped_weapon_mask() -> int:
	var mask := 0
	for site in _drops.values():
		if Items.MELEE_SCENES.has(Items.KEYS[site.item]):
			mask |= 1 << site.item
	return mask


func focus(camera: Camera3D, feet: Vector3, actor: RID) -> int:
	var space := get_world_3d().direct_space_state
	var distance := camera.global_position.distance_to(feet) + PICKUP_DISTANCE
	var end := camera.global_position - camera.global_basis.z * distance
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, end, 1 | HIT_LAYER | PICKUP_LAYER, [actor])
	ray.collide_with_areas = true
	var hit := space.intersect_ray(ray)
	var site: Site
	if not hit.is_empty() and hit["collider"] is Area3D:
		var area: Area3D = hit["collider"]
		if area.collision_layer == PICKUP_LAYER and feet.distance_to(area.global_position) <= PICKUP_DISTANCE:
			if area.has_meta(&"catch_id"):
				site = _catches.get(area.get_meta(&"catch_id"))
			elif area.has_meta(&"drop_token"):
				site = _drops.get(area.get_meta(&"drop_token"))
			elif area.has_meta(&"loot_site"):
				site = _sites[area.get_meta(&"loot_site")]
		elif area.has_meta(&"catch_id") and feet.distance_to(area.global_position) <= PICKUP_DISTANCE:
			var candidate: Site = _catches.get(area.get_meta(&"catch_id"))
			if candidate != null and not candidate.hostile:
				site = candidate
	_set_focus(site)
	return site.token if site != null else 0


func clear_focus() -> void:
	_set_focus(null)


func loot_in_reach(token: int, feet: Vector3, actor: RID) -> PackedInt32Array:
	var site := _find_loot(token)
	if site == null or feet.distance_to(site.pickup.global_position) > PICKUP_DISTANCE:
		return PackedInt32Array()
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 1.35, site.pickup.global_position, 1, [actor])
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return PackedInt32Array()
	return site.loot


func claim(token: int, now: int) -> void:
	if _catches.has(token) and not _catches[token].hostile:
		_remove_catch(token)
		return
	if _drops.has(token):
		_remove_drop(token)
		return
	var site := _find_loot(token)
	if site == null:
		return
	site.token = 0
	site.loot = PackedInt32Array()
	if site.hurtbox != null or site.habitat != null:
		site.respawn_at = now + site.respawn_delay_ms


func pickup_prompt(token: int) -> String:
	var site := _find_loot(token)
	if site == null:
		return ""
	if site.catch_id != 0:
		return "[E] 拾取活%s" % site.name
	if site.small:
		return "[E] 拾取整只%s" % site.name
	return "[E] 拾取%s" % describe(site.loot)


static func describe(items: PackedInt32Array) -> String:
	var names := PackedStringArray()
	for item in items:
		names.append(Items.LABELS[item])
	return "、".join(names)


func _build_animal(site: Site, scene: PackedScene) -> void:
	site.model = Node3D.new()
	site.root.add_child(site.model)
	var bounds := SpawnPoint.add_grounded_model(site.model, scene, site.scale)
	site.living_bounds = bounds
	site.brace_body = StaticBody3D.new()
	site.brace_body.name = "WildlifeBody"
	site.brace_body.collision_mask = 0
	site.brace_shape = CollisionShape3D.new()
	site.brace_shape.shape = BoxShape3D.new()
	site.brace_body.add_child(site.brace_shape)
	site.root.add_child(site.brace_body)
	_set_body_bounds(site, bounds)
	var padding := Vector3(0.12, 0.12, 0.12) if site.small else Vector3(0.07, 0.11, 0.07)
	site.hurtbox = _area(site.root, bounds, padding, HIT_LAYER)
	site.health_label = _label(site.root, "", bounds.end.y + 0.21,
			Color("#ffcf86") if site.boss else Color("#eef5d8"))


func _set_body_bounds(site: Site, bounds: AABB) -> void:
	var box := site.brace_shape.shape as BoxShape3D
	var size := (bounds.size * Vector3(0.82, 0.9, 0.82)).max(Vector3.ONE * 0.04)
	if not site.small:
		# 大型动物用躯干作支撑，尾巴不占一整块碰撞体。
		var torso_length := minf(size.x, size.z) * 1.6
		size.x = minf(size.x, torso_length)
		size.z = minf(size.z, torso_length)
	box.size = size
	site.brace_shape.position = bounds.get_center()
	site.brace_body.collision_layer = BODY_LAYER


func _new_site(marker: SpawnPoint) -> Site:
	var site := Site.new()
	site.name = marker.display_name()
	site.item = marker.loot_item()
	site.small = marker.leaves_corpse()
	site.boss = marker.is_boss_badger()
	site.scale = marker.model_scale
	site.respawn_delay_ms = roundi(marker.respawn_seconds * 1000.0)
	site.root = Node3D.new()
	site.root.name = marker.name if not has_node(NodePath(marker.name)) else "%s_%d" % [marker.name, _sites.size()]
	add_child(site.root)
	site.root.global_transform = marker.global_transform
	_add_pickup_area(site)
	site.pickup.set_meta(&"loot_site", _sites.size())
	_sites.append(site)
	return site


func _add_pickup_area(site: Site) -> void:
	var box := AABB(Vector3(-0.16, 0, -0.16), Vector3(0.32, 0.22, 0.32))
	site.pickup = _area(site.root, box, Vector3.ZERO, 0)
	site.pickup_volume = site.pickup.get_child(0)


func _make_drop(token: int, item: int, rod: int, pose: Transform3D) -> void:
	var site := Site.new()
	site.item = item
	site.rod = rod
	site.token = token
	site.loot = PackedInt32Array([item])
	site.root = Node3D.new()
	site.root.name = "DroppedItem%d" % token
	add_child(site.root)
	site.root.global_transform = pose
	_add_pickup_area(site)
	site.pickup.set_meta(&"drop_token", token)
	_drops[token] = site
	_render_loot(site)


func _remove_drop(token: int) -> void:
	var site := _drops[token]
	if _focused == site:
		_focused = null
	_drops.erase(token)
	_floating_keys.erase(site.key_model)
	site.pickup.collision_layer = 0
	site.root.hide()
	site.root.queue_free()


func _spawn_loot(site: Site, loot: PackedInt32Array) -> void:
	site.token = _next_token
	_next_token += 1
	site.loot = loot


func _find_loot(token: int) -> Site:
	if _drops.has(token):
		return _drops[token]
	if _catches.has(token) and not _catches[token].hostile:
		return _catches[token]
	if token > 0:
		for site in _sites:
			if site.token == token:
				return site
	return null


func _render_loot(site: Site) -> void:
	if _focused == site:
		_clear_outline(site)
		_focused = null
	if is_instance_valid(site.loot_visual):
		site.loot_visual.hide()
		site.loot_visual.queue_free()
	_floating_keys.erase(site.key_model)
	site.key_model = null
	site.loot_visual = null
	site.rendered_token = site.token
	site.rendered_loot = site.loot
	site.pickup.collision_layer = PICKUP_LAYER if site.token > 0 else 0
	if site.token <= 0:
		return
	site.loot_visual = Node3D.new()
	site.root.add_child(site.loot_visual)
	var tilt := Vector3(0.0, 0.0, 1.21) if site.small else Vector3.ZERO
	var size := site.scale if site.small or site.hurtbox == null else 1.0
	if site.item == Item.ROD or Items.MELEE_SCENES.has(Items.KEYS[site.item]):
		tilt = Vector3(PI / 2.0, 0, 0)
	if site.item in [Item.CRAB, Item.GOOD_CRAB, Item.ORDINARY_CRAB]:
		size = 0.25
	var bounds := AABB()
	if site.item != Item.CAMP_KEY:
		bounds = SpawnPoint.add_grounded_model(site.loot_visual, Items.scene_for(site.item), size, tilt)
		Items.tint_fish(site.loot_visual.get_child(0) as Node3D, site.item)
	if site.small and site.brace_body != null:
		_set_body_bounds(site, bounds)
	if site.item == Item.GOOD_CRAB or site.item == Item.ORDINARY_CRAB:
		var charred := 1.0 if site.item == Item.ORDINARY_CRAB else 0.0
		CrabAppearance.set_doneness(CrabAppearance.apply_to(site.loot_visual), 1.0, charred)
	if site.loot.has(Item.CAMP_KEY):
		site.key_model = Node3D.new()
		site.key_model.name = "FloatingKey"
		site.loot_visual.add_child(site.key_model)
		SpawnPoint.add_grounded_model(site.key_model, Items.PICKUP_SCENES[Item.CAMP_KEY], 1.24, Vector3(PI / 2.0, 0, 0))
		site.key_model.position.y = 0.71
		_floating_keys.append(site.key_model)
		_label(site.loot_visual, "营地钥匙", 1.20, Color("#ffdd6f"))
		var key_bounds := AABB(Vector3(-0.22, 0.10, -0.22), Vector3(0.44, 1.02, 0.44))
		bounds = key_bounds if site.item == Item.CAMP_KEY else bounds.merge(key_bounds)
		_clear_outline(site)
	var box := site.pickup_volume.shape as BoxShape3D
	box.size = bounds.size + Vector3(0.18, 0.19, 0.18)
	site.pickup.position = bounds.get_center() + Vector3.UP * 0.045


func _set_focus(site: Site) -> void:
	if _focused == site:
		return
	if _focused != null:
		_clear_outline(_focused)
	_focused = site
	if site != null:
		var visual := site.model if site.catch_id != 0 else site.loot_visual
		if visual == null:
			return
		for mesh: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = _outline


func _clear_outline(site: Site) -> void:
	var visual := site.model if site.catch_id != 0 else site.loot_visual
	if visual == null:
		return
	for mesh: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _key_glow if site.key_model != null and site.key_model.is_ancestor_of(mesh) else null


func _process(delta: float) -> void:
	if _replica:
		for site in _sites:
			if site.habitat != null and site.health > 0:
				site.root.global_transform = site.root.global_transform.interpolate_with(site.pose_target,
						1.0 - exp(-16.0 * delta))
	for site in _catches.values():
		if _replica:
			site.root.global_transform = site.root.global_transform.interpolate_with(site.pose_target, 1.0 - exp(-16.0 * delta))
		var clock := Time.get_ticks_msec() * 0.011
		site.model.rotation.z = sin(clock) * (0.35 if Items.fish_tier(site.item) > 0 else 0.08)
	for key in _floating_keys:
		key.rotate_y(delta * 2.0)
		key.position.y = 0.71 + 0.078 * sin(key.rotation.y * 1.5)


func _area(parent: Node3D, bounds: AABB, padding: Vector3, layer: int) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = layer
	area.collision_mask = 0
	area.monitoring = false
	area.position = bounds.get_center()
	var box := BoxShape3D.new()
	box.size = bounds.size + padding
	var shape := CollisionShape3D.new()
	shape.shape = box
	area.add_child(shape)
	parent.add_child(area)
	return area


func _label(parent: Node3D, value: String, height: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 37
	label.outline_size = 9
	label.modulate = color
	label.pixel_size = 0.003
	parent.add_child(label)
	return label


func _highlight_material(color: Color, width: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	material.grow = true
	material.grow_amount = width
	material.albedo_color = color
	return material
