extends Node3D

const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id
const FOX := preload("res://assets/动物/fox.tscn")
const RACCOON := preload("res://assets/动物/raccoon.tscn")
const BADGER := preload("res://assets/动物/honey_badger.tscn")
const TEST_HP := 10
const HIT_LAYER := 1 << 4
const PICKUP_LAYER := 1 << 5
const PICKUP_DISTANCE := 2.8
const RESPAWN_MS := 8000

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
	var health_label: Label3D
	var pickup: Area3D
	var pickup_volume: CollisionShape3D
	var loot := PackedInt32Array()
	var token := 0
	var respawn_at := -1
	var rendered_token := -1
	var rendered_loot := PackedInt32Array()
	var loot_visual: Node3D
	var key_model: Node3D

var _sites: Array[Site] = []
var _next_token := 1
var _boss_key_issued := false
var _focused: Site
var _floating_keys: Array[Node3D] = []
var _outline := _highlight_material(Color("#c1f6c8"), 0.025)
var _key_glow := _highlight_material(Color("#ffd25c"), 0.018)


func build(space: PhysicsDirectSpaceState3D) -> void:
	_animal(space, "野兔", Vector2(15.7, 1.6), Item.RABBIT)
	_animal(space, "松鼠", Vector2(14.4, -3.1), Item.SQUIRREL)
	_animal(space, "狐狸", Vector2(13.8, 4.6), Item.FOX_MEAT, FOX)
	_animal(space, "浣熊", Vector2(12.1, -4.7), Item.RACCOON_MEAT, RACCOON)
	_animal(space, "普通蜜獾", Vector2(9.8, 5.3), Item.BADGER_MEAT, BADGER)
	_animal(space, "Boss 蜜獾", Vector2(9.8, -0.5), Item.BADGER_MEAT, BADGER, 1.35, true)
	_animal(space, "野生螃蟹", Vector2(27.8, -9.1), Item.CRAB, null, 0.25)
	_animal(space, "龙虾", Vector2(26.0, -11.0), Item.LOBSTER)
	_animal(space, "海胆", Vector2(28.3, -11.2), Item.SEA_URCHIN, null, 1.26)
	_animal(space, "海蜇", Vector2(27.0, -12.5), Item.JELLYFISH)
	_new_site(space, "贝壳", Vector2(29.9, -8.5), Item.SCALLOP_SHELL)
	_new_site(space, "海螺", Vector2(30.3, -11.0), Item.CONCH)
	_sign(space, Vector2(17.2, 4.6), "内陆试猎区 · Boss 蜜獾")
	_sign(space, Vector2(30.1, -6.8), "潮滩试猎区 · 贝壳可直接拾取")
	reset()


func reset() -> void:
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
			site.hurtbox.collision_layer = HIT_LAYER if site.health > 0 else 0
			site.model.visible = site.health > 0
			site.health_label.visible = site.health > 0
			site.health_label.text = "%s  %d / %d HP" % [site.name, site.health, TEST_HP]
		if site.token != site.rendered_token or site.loot != site.rendered_loot:
			_render_loot(site)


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
	var site := _find_loot(token)
	if site == null:
		return
	site.token = 0
	site.loot = PackedInt32Array()
	if site.hurtbox != null:
		site.respawn_at = now + RESPAWN_MS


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


func _animal(space: PhysicsDirectSpaceState3D, title: String, location: Vector2, item: int,
		scene: PackedScene = null, size := 1.0, boss := false) -> void:
	var site := _new_site(space, title, location, item)
	site.small = scene == null
	site.boss = boss
	site.scale = size
	site.model = Node3D.new()
	site.root.add_child(site.model)
	var yaw := 1.57 if scene != null else 0.60
	var bounds := _add_model(site.model, scene if scene != null else Items.PICKUP_SCENES[item], size, Vector3(0, yaw, 0))
	var padding := Vector3(0.12, 0.12, 0.12) if site.small else Vector3(0.07, 0.11, 0.07)
	site.hurtbox = _area(site.root, bounds, padding, HIT_LAYER)
	site.hurtbox.set_meta(&"wildlife_site", _sites.size() - 1)
	site.health_label = _label(site.root, "", bounds.end.y + 0.21, Color("#ffcf86") if boss else Color("#eef5d8"))


func _new_site(space: PhysicsDirectSpaceState3D, title: String, location: Vector2, item: int) -> Site:
	var site := Site.new()
	site.name = title
	site.item = item
	site.root = _ground_node(space, location)
	site.root.name = Items.KEYS[item]
	var box := AABB(Vector3(-0.16, 0, -0.16), Vector3(0.32, 0.22, 0.32))
	site.pickup = _area(site.root, box, Vector3.ZERO, 0)
	site.pickup_volume = site.pickup.get_child(0)
	site.pickup.set_meta(&"loot_site", _sites.size())
	_sites.append(site)
	return site


func _spawn_loot(site: Site, loot: PackedInt32Array) -> void:
	site.token = _next_token
	_next_token += 1
	site.loot = loot


func _find_loot(token: int) -> Site:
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
	var tilt := Vector3(0.0, 0.60, 1.21) if site.small else Vector3.ZERO
	var bounds := _add_model(site.loot_visual, Items.PICKUP_SCENES[site.item], site.scale if site.small else 1.0, tilt)
	if site.loot.has(Item.CAMP_KEY):
		site.key_model = Node3D.new()
		site.key_model.name = "FloatingKey"
		site.loot_visual.add_child(site.key_model)
		_add_model(site.key_model, Items.PICKUP_SCENES[Item.CAMP_KEY], 1.24, Vector3(PI / 2.0, 0, 0))
		site.key_model.position.y = 0.71
		_floating_keys.append(site.key_model)
		_label(site.loot_visual, "营地钥匙", 1.20, Color("#ffdd6f"))
		bounds = bounds.merge(AABB(Vector3(-0.22, 0.10, -0.22), Vector3(0.44, 1.02, 0.44)))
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


func _add_model(parent: Node3D, scene: PackedScene, size: float, angles: Vector3) -> AABB:
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	model.rotation = angles
	model.scale *= size
	var to_parent := parent.global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = to_parent * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	model.position.y -= bounds.position.y
	bounds.position.y = 0.0
	return bounds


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


func _ground_node(space: PhysicsDirectSpaceState3D, location: Vector2) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var point := Vector3(location.x, 0, location.y)
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 20, point - Vector3.UP * 20, 1)
	root.global_position = space.intersect_ray(ray).get("position", point)
	return root


func _sign(space: PhysicsDirectSpaceState3D, location: Vector2, message: String) -> void:
	var root := _ground_node(space, location)
	_label(root, message, 1.43, Color("#ffe6ad")).font_size = 48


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
