extends SceneTree
## godot --headless --path . --script res://tests/shore_ecology_check.gd

const Items := preload("res://scripts/prototype/shore_items.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Melee := preload("res://scripts/prototype/melee_attack.gd")
const Item := Items.Id
const SHORE := Vector3(34.5, 1.18, 0.4)
var _coast: Node3D
var _player: Player
var _angler
var _wildlife
var _failures := 0
var _boat_attacks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = world.get_node("Prototype")
	_player = world.get_node("Player")
	var temp := OS.get_environment("TEMP")
	if temp.is_empty():
		temp = "user://"
	var profile := temp.path_join("ship_ecology_%d.cfg" % OS.get_process_id())
	_coast._game_id_path = profile
	root.add_child(world)
	current_scene = world
	await _pause(0.3)
	_coast._hud.game_id_submitted.emit("T28验收")
	DirAccess.remove_absolute(profile)
	_angler = _coast._anglers[1]
	_wildlife = _coast._wildlife
	_wildlife.creature_attack.connect(_record_attack)
	_check(not _coast._hud.player_panel._shop.visible, "new island one has no shop bait")
	await _wild_animals()
	await _fish_round_trip()
	print("T28 SINGLEPLAYER: ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures > 0))

func _wild_animals() -> void:
	var homes := {}
	var grass := 0
	var beach := 0
	for site in _wildlife._sites:
		_check(site.item not in [Item.CRAB, Item.LOBSTER], "land roster does not include crab or lobster")
		if site.habitat != null:
			homes[site.item] = site.home
			_check(site.habitat.contains(site.home), "wildlife starts inside its polygon")
			if site.habitat.name == &"Grass":
				grass += 1
			else:
				beach += 1
	var shell = _site(Item.SCALLOP_SHELL)
	_check(grass == 5 and beach == 3 and shell.health == 0 and shell.hurtbox == null and shell.token > 0,
			"habitat capacity and shell pickup-only behavior")
	var shell_token: int = shell.token
	_wildlife.claim(shell_token, Time.get_ticks_msec())
	_check(shell.respawn_at > 0 and shell.token == 0, "shell pickup uses region respawn interval")
	_wildlife.tick(shell.respawn_at, 0.0, {}, _coast._canoe)
	_check(shell.token != 0 and shell.token != shell_token and shell.habitat.contains(shell.home),
			"shell respawns once at a valid random point")
	_wildlife.reset()
	_coast._publish()
	var changed := 0
	for site in _wildlife._sites:
		if site.habitat != null:
			changed += int(site.home.distance_to(homes[site.item]) > 0.2)
	_check(changed >= 5, "room reset re-rolls wildlife locations")
	var jelly = _site(Item.JELLYFISH)
	var jelly_start: Vector3 = jelly.root.global_position
	await _pause(0.85)
	_check(jelly_start.distance_to(jelly.root.global_position) > 0.12 and jelly.habitat.contains(jelly.root.global_position),
			"jellyfish drifts slowly inside its beach zone")

	for item in [Item.RABBIT, Item.SQUIRREL]:
		var prey = _site(item)
		prey.root.global_position = Vector3(10.0, 2.9, 5.0)
		var start: Vector3 = prey.root.global_position
		_player.place_on_foot(start - Vector3(1.4, 0, 0))
		await _pause(0.52)
		_check(prey.root.global_position.x > start.x + 0.55, "small animal flees a nearby player")

	var rabbit = _site(Item.RABBIT)
	rabbit.root.global_position = Vector3(10, 2.9, 5)
	var trunk := Vector3(10.8, 2.9, 5)
	var palms: PackedVector3Array = _wildlife._palms.duplicate()
	_wildlife._palms.append(trunk)
	_player.place_on_foot(Vector3(8.6, 2.9, 5))
	await _pause(0.8)
	_check(absf(rabbit.root.global_position.z - trunk.z) > 0.3
			and rabbit.root.global_position.distance_to(trunk) > 0.38, "rabbit steers around a trunk")
	_wildlife._palms = palms

	var fox = _site(Item.FOX_MEAT)
	fox.root.global_position = Vector3(11, 2.9, 2.0)
	var start: Vector3 = fox.root.global_position
	_player.place_on_foot(start + Vector3(1.9, 0.0, 0.0))
	await _pause(0.52)
	_check(fox.aggressor == 0 and fox.root.global_position.is_equal_approx(start), "fox starts neutral")
	_wildlife.damage(_wildlife._sites.find(fox), 1, 1)
	await _pause(0.65)
	_check(fox.aggressor == 1 and fox.root.global_position.x > start.x + 0.6, "nonlethal strike triggers sustained chase")
	_player.place_on_foot(_coast._props.targets[&"camp"].global_position + Vector3.UP * 0.1)
	await _pause(0.24)
	_check(fox.aggressor == 0 and not _wildlife._near_camp(fox.root.global_position), "fox disengages at camp/outside grass")

	var raccoon = _site(Item.RACCOON_MEAT)
	raccoon.root.global_position = Vector3(12.4, 2.9, -7.5)
	raccoon.attack_ready_at = 0
	var food_position: Vector3 = raccoon.root.global_position + Vector3(0.4, 0, 0)
	var token: int = _wildlife.drop_item(Item.RABBIT, -1, Transform3D(Basis.IDENTITY, food_position))
	await _pause(0.2)
	_check(raccoon.stolen_item == Item.RABBIT and not _wildlife._drops.has(token), "raccoon steals the same ground food")
	_wildlife.damage(_wildlife._sites.find(raccoon), 1, 1)
	_check(raccoon.stolen_item == Item.EMPTY and _drops_for(Item.RABBIT).size() == 1,
			"interrupting the raccoon puts exactly one food back")
	var badger = _site(Item.BADGER_MEAT)
	badger.home = Vector3(4.0, 2.9, -3.2)
	badger.root.global_position = badger.home
	badger.attack_ready_at = 0
	var health: int = _angler.health
	_player.place_on_foot(badger.home + Vector3(0.6, 0, 0))
	await _pause(0.25)
	_check(_angler.health < health, "ordinary badger responds inside its territory")

func _fish_round_trip() -> void:
	_player.place_on_foot(_coast._props.interaction_point(&"rack") + Vector3(1.4, -1.0, 0.0))
	await _pause(0.25)
	_coast._send_action(&"rack")
	_check(_angler.items.has(Item.ROD), "angler picks up the actual rod")
	_coast._fishing_rng.seed = 42
	_player.place_on_foot(SHORE)
	var crab: int = await _cast()
	if crab == 0:
		return
	var crab_site = _wildlife._catches[crab]
	_check(crab_site.item == Item.CRAB and crab_site.health == 10 and not _angler.items.has(Item.CRAB),
			"no-bait reel creates a 10 HP crab in the world")
	await _pause(0.15)
	var facing: Vector3 = -crab_site.root.global_basis.z
	_check(absf(facing.dot(crab_site.escape_direction)) < 0.1, "crab travels sideways")
	var offset: Vector3 = crab_site.pickup.global_position - _player.camera.global_position
	_player.camera_rig.rotation.y = atan2(-offset.x, -offset.z)
	_player.pitch_pivot.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	_key(KEY_E)
	_check(_angler.items.count(Item.CRAB) == 1, "aiming and pressing E picks up the live crab")
	_coast._send_action(&"loot", crab)
	_check(_angler.items.count(Item.CRAB) == 1, "one ordinary pickup succeeds once")
	_coast._fishing_rng.seed = 20261203
	var lobster := await _cast()
	if lobster == 0:
		return
	var lobster_site = _wildlife._catches[lobster]
	_check(lobster_site.item == Item.LOBSTER and not _angler.items.has(Item.LOBSTER), "no-bait cast can also produce lobster")
	await _pause(0.1)
	facing = -lobster_site.root.global_basis.z
	_check(facing.dot(lobster_site.escape_direction) > 0.95, "lobster flees facing its direction of motion")
	await _until("lobster travels into the water and escapes before its lifetime ends",
			func(): return not _wildlife._catches.has(lobster), 13000)

	_coast._give_item(_angler, Item.RABBIT)
	_coast._send_action(&"select", _angler.items.find(Item.RABBIT))
	_key(KEY_F)
	_check(_angler.bait.items[0] == Item.RABBIT, "F puts rabbit into bait row")
	_key(KEY_B)
	_check(_coast._hud.player_panel.visible and not paused, "B shows equipped bait without pausing")
	_key(KEY_B)
	_coast._send_action(&"select", _angler.items.find(Item.ROD))
	var fish := await _cast()
	if fish == 0:
		return
	var shallow = _wildlife._catches[fish]
	_check(Items.fish_tier(shallow.item) > 0 and not shallow.hostile and _angler.bait.active == -1,
			"rabbit bait is consumed and guarantees a non-hostile shallow fish")
	var bait_fish: int = shallow.item
	_coast._send_action(&"loot", fish)
	_coast._send_action(&"select", _angler.items.find(bait_fish))
	_key(KEY_F)
	_check(_angler.bait.items[0] == bait_fish, "caught fish can be stowed as the next bait")
	_coast._send_action(&"select", _angler.items.find(Item.ROD))
	var canoe = _coast._canoe
	_player.place_on_foot(canoe.to_global(Vector3(0.2, 0.3, -0.9)))
	var deep := await _cast()
	if deep == 0:
		return
	var hostile = _wildlife._catches[deep]
	var whole_fish: int = hostile.item
	_check(hostile.hostile and hostile.health == 10 and Items.fish_tier(whole_fish) >= Items.fish_tier(bait_fish)
			and _wildlife._find_loot(deep) == null, "deep fish keeps the tier guarantee and refuses live pickup")
	await _until("deep fish attacks the canoe", func(): return _boat_attacks > 0)
	# On land the same fish can bite a player, who can finish it with the normal melee entry point.
	var fish_floor = _wildlife._floor_at(Vector3(34.9, 1.1, 0.3), 1, 1.1)
	var feet_floor = _wildlife._floor_at(Vector3(34.2, 1.18, 0.3), 1, 1.18)
	hostile.root.global_position = fish_floor.position + Vector3.UP * 0.04
	_player.place_on_foot(feet_floor.position + Vector3.UP * 0.03)
	hostile.attack_ready_at = 0
	var health: int = _angler.health
	await _until("deep fish bites the player and changes health", func(): return _angler.health < health)
	_coast._give_item(_angler, Item.FIELD_KNIFE)
	_coast._send_action(&"select", _angler.items.find(Item.FIELD_KNIFE))
	await _pause(0.56)
	var aim := Melee.aim_at(_player.global_position, hostile.hurtbox.global_position)
	_check(_player.can_melee_attack(), "the equipped knife is ready to strike")
	_coast._start_melee(1, _angler, aim)
	await _until("real weapon strike removes hostile fish", func(): return not _wildlife._catches.has(deep))
	var drops := _drops_for(whole_fish)
	_check(drops.size() == 1, "killed fish drops one whole fish")
	if drops.size() == 1:
		_coast._send_action(&"loot", drops[0])
		_check(_angler.items.count(whole_fish) == 1, "whole deep fish is picked up")
	await _check_ordinary_kill()
	_player.place_on_foot(_coast._props.targets[&"camp"].global_position + Vector3.UP * 0.1)
	await _pause(0.15)
	_coast._send_action(&"camp")
	_check(_coast._roast_started >= 0, "returned to camp and started cooking the caught crab")

func _check_ordinary_kill() -> void:
	var feet := _player.global_position
	_wildlife.spawn_catch(Item.FISH_SILVER, 1, false, feet, feet + Vector3.RIGHT, Time.get_ticks_msec())
	_coast._publish()
	var token: int = _wildlife._catches.keys()[0]
	await _pause(0.52)
	var site = _wildlife._catches[token]
	var spot: Vector3 = site.root.global_position + site.escape_direction * 0.92
	var ground = _wildlife._floor_at(spot, 1, spot.y)
	_player.place_on_foot(ground.position + Vector3.UP * 0.03)
	await physics_frame
	_coast._start_melee(1, _angler, Melee.aim_at(_player.global_position, site.hurtbox.global_position))
	await _until("normal catch can also be killed with a weapon", func(): return not _wildlife._catches.has(token))
	var drops := _drops_for(Item.FISH_SILVER)
	_check(drops.size() == 1, "ordinary catch death creates one whole-item drop")
	if drops.size() == 1:
		_coast._send_action(&"loot", drops[0])
		_check(_angler.items.count(Item.FISH_SILVER) == 1, "dead ordinary fish is picked up once")

func _cast() -> int:
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = 0.0
	await _pause(0.22)
	_coast._send_action(&"fish")
	if not await _until("actual cast reaches bite", func(): return _angler.fishing == Fishing.BITE):
		return 0
	_coast._send_action(&"fish")
	if not await _until("reel finishes", func(): return _angler.fishing == Fishing.IDLE):
		return 0
	for token in _wildlife._catches:
		return token
	_check(false, "reel spawns a catch")
	return 0

func _record_attack(_source: String, target_id: int, _position: Vector3, _damage: int) -> void:
	if target_id == 0:
		_boat_attacks += 1

func _site(item: int):
	for site in _wildlife._sites:
		if site.item == item and not site.boss:
			return site
	return null

func _drops_for(item: int) -> Array[int]:
	var result: Array[int] = []
	for token in _wildlife._drops:
		if _wildlife._drops[token].item == item:
			result.append(token)
	return result

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout

func _until(label: String, condition: Callable, timeout_ms := 5700) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	var passed: bool = condition.call()
	_check(passed, label)
	return passed

func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	_failures += int(not passed)
