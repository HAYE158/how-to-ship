extends Node3D

const Items := preload("res://scripts/prototype/shore_items.gd")
const SpawnPoint := preload("res://scripts/prototype/wildlife_spawn.gd")
const CrabAppearance := preload("res://assets/营地/roasting_crab.gd")
const Item := Items.Id
const TEST_HP := 10
const HIT_LAYER := 1 << 4
const PICKUP_LAYER := 1 << 5
const BODY_LAYER := 1 << 8
const PICKUP_DISTANCE := 2.8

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

var _sites: Array[Site] = []
var _drops: Dictionary[int, Site] = {}
var _next_token := 1
var _boss_key_issued := false
var _focused: Site
var _floating_keys: Array[Node3D] = []
var _outline := _highlight_material(Color("#c1f6c8"), 0.025)
var _key_glow := _highlight_material(Color("#ffd25c"), 0.018)


func build(markers: Node3D) -> void:
	for child in markers.get_children():
		if not child is SpawnPoint:
			continue
		var marker := child as SpawnPoint
		var site := _new_site(marker)
		if marker.is_animal():
			_build_animal(site, marker.model_scene())
	reset()


func reset() -> void:
	for token in _drops.keys():
		_remove_drop(token)
	_boss_key_issued = false
	for site in _sites:
		site.respawn_at = -1
		site.health = TEST_HP if site.hurtbox != null else 0
		site.token = 0
		site.loot = PackedInt32Array()
		if site.hurtbox == null:
			_spawn_loot(site, PackedInt32Array([site.item]))


func damage(index: int, amount: int) -> bool:
	var site := _sites[index]
	if site.health <= 0 or amount <= 0:
		return false
	site.health = maxi(0, site.health - amount)
	if site.health == 0:
		var items := PackedInt32Array([site.item])
		if site.boss and not _boss_key_issued:
			items.append(Item.CAMP_KEY)
			_boss_key_issued = true
		_spawn_loot(site, items)
	return true


func tick(now: int) -> bool:
	var changed := false
	for site in _sites:
		if site.respawn_at >= 0 and now >= site.respawn_at:
			site.respawn_at = -1
			site.health = TEST_HP
			changed = true
	return changed


func snapshot() -> Array:
	var state := []
	for site in _sites:
		state.append([site.health, site.token, site.loot])
	return state


func apply_snapshot(state: Array) -> void:
	for index in range(_sites.size()):
		var site := _sites[index]
		var record: Array = state[index]
		site.health = record[0]
		site.token = record[1]
		site.loot = record[2]
		if site.hurtbox != null:
			if site.health > 0 and site.hurtbox.collision_layer == 0:
				_set_body_bounds(site, site.living_bounds)
			elif site.health <= 0 and (not site.small or site.token == 0):
				site.brace_body.collision_layer = 0
			site.hurtbox.collision_layer = HIT_LAYER if site.health > 0 else 0
			site.model.visible = site.health > 0
			site.health_label.visible = site.health > 0
			site.health_label.text = "%s  %d / %d HP" % [site.name, site.health, TEST_HP]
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
			if area.has_meta(&"drop_token"):
				site = _drops.get(area.get_meta(&"drop_token"))
			elif area.has_meta(&"loot_site"):
				site = _sites[area.get_meta(&"loot_site")]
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
	if _drops.has(token):
		_remove_drop(token)
		return
	var site := _find_loot(token)
	if site == null:
		return
	site.token = 0
	site.loot = PackedInt32Array()
	if site.hurtbox != null:
		site.respawn_at = now + site.respawn_delay_ms


func pickup_prompt(token: int) -> String:
	var site := _find_loot(token)
	if site == null:
		return ""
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
	site.hurtbox.set_meta(&"wildlife_site", _sites.size() - 1)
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
	site.root.name = marker.name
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
	if site != null and site.loot_visual != null:
		for mesh: MeshInstance3D in site.loot_visual.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = _outline


func _clear_outline(site: Site) -> void:
	if site.loot_visual == null:
		return
	for mesh: MeshInstance3D in site.loot_visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _key_glow if site.key_model != null and site.key_model.is_ancestor_of(mesh) else null


func _process(delta: float) -> void:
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
