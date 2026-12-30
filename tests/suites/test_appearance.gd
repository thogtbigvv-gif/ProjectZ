extends TestSuite
## What can be seen of the survivor's state: what he wears and carries, his wounds, and how he
## stands and walks when he is not well. None of it may change what he can do.

const LAYERS: Array[NodePath] = [^"Animator/LegWound", ^"Animator/Boots", ^"Animator/Coat", ^"Animator/Gloves", ^"Animator/Hat", ^"Animator/Bag", ^"Animator/ArmWound", ^"Animator/HeldItem"]
const SLOTS := {ItemDefinition.Slot.BACK: ^"Animator/Bag", ItemDefinition.Slot.HEAD: ^"Animator/Hat", ItemDefinition.Slot.BODY: ^"Animator/Coat", ItemDefinition.Slot.HANDS: ^"Animator/Gloves", ItemDefinition.Slot.FEET: ^"Animator/Boots"}


func _layer(player: Player, path: NodePath) -> OverlaySprite:
	return player.get_node(path) as OverlaySprite


func _wear(player: Player, id: StringName) -> void:
	player.inventory.grid.add(ItemDatabase.make(id))
	check(player.inventory.equip(player.inventory.grid.stacks.back()), "puts on %s" % id)


func _dress_fully(player: Player) -> void:
	for id: StringName in [&"hiking_pack", &"fur_hat", &"winter_deel", &"mittens", &"felt_boots", &"crowbar"]:
		_wear(player, id)


## What the sheet of a layer is called.
func _look(player: Player, path: NodePath) -> String:
	var frames := _layer(player, path).sprite_frames
	return frames.resource_path.get_file().trim_suffix("_frames.tres") if frames != null else ""


func _treat(player: Player, id: StringName) -> void:
	player.inventory.grid.add(ItemDatabase.make(id))
	check(player.item_use.start(player.inventory.grid.stacks.back(), player.inventory.grid), "looks after himself with %s" % id)
	await wait_for(func() -> bool: return not player.item_use.is_busy(), 6.0)


## The action shown once nothing changes any more.
func _settle(player: Player, duration := 0.6) -> StringName:
	await seconds(duration)
	return player.animator.action


# --- drawings ---------------------------------------------------------------------------------------

func test_everything_worn_is_drawn_in_every_movement() -> void:
	var body := add_player().animator.sprite_frames
	var looks: Dictionary[String, ItemDefinition.Slot] = {}
	for id in ItemDatabase.get_all():
		var item := ItemDatabase.get_item(id)
		if item.slot not in SLOTS:
			continue
		var wearable := item.find(WearableProperties) as WearableProperties
		check(wearable != null and not wearable.look.is_empty(), "%s can be worn, but not seen" % id)
		check(wearable.look not in looks, "%s looks like something else" % id)
		looks[wearable.look] = item.slot
	check(looks.size() >= 6, "%d things to wear" % looks.size())
	for wound: String in ["wound_arm", "wound_leg", "bandage", "bandage_soaked"]:
		looks[wound] = ItemDefinition.Slot.NONE
	for look in looks:
		var frames := load(OverlaySprite.FRAMES % ("worn/%s" % look)) as SpriteFrames
		check(frames != null, "no sheet of %s" % look)
		var taken_off: Array = [&"lie", &"to_lie"] if looks[look] == ItemDefinition.Slot.BACK else []
		var wrong: Array[String] = []
		for animation in body.get_animation_names():
			var expected := body.get_frame_count(animation) if animation.rsplit("_", true, 1)[0] not in taken_off else 0
			if (frames.get_frame_count(animation) if frames.has_animation(animation) else 0) != expected:
				wrong.append(animation)
		check(wrong.is_empty(), "%s: %s" % [look, wrong.slice(0, 6)])


func test_every_weapon_that_looks_different_is_different() -> void:
	var looks := {}
	for id: StringName in [&"frying_pan", &"hammer", &"steel_pipe", &"crowbar", &"wooden_plank", &"axe", &"nailed_club", &"spear", &"hatchet"]:
		looks[(ItemDatabase.get_item(id).find(WeaponProperties) as WeaponProperties).look] = id
	check(looks.size() == 9, "nine weapons, nine pictures: %s" % [looks])


# --- what he wears ------------------------------------------------------------------------------------

func test_what_he_wears_is_what_is_seen() -> void:
	var player := add_player()
	await seconds(0.1)
	check(LAYERS.all(func(path: NodePath) -> bool: return not _layer(player, path).visible), "nothing on, nothing drawn")
	for id: StringName in [&"rucksack", &"hiking_pack", &"fur_hat", &"hard_hat", &"leather_jacket", &"winter_deel", &"plated_jacket", &"mittens", &"felt_boots"]:
		var path: NodePath = SLOTS[ItemDatabase.get_item(id).slot]
		_wear(player, id)
		check(_layer(player, path).visible and _look(player, path) == id, "at once: %s" % _look(player, path))
	for slot: ItemDefinition.Slot in SLOTS:
		player.inventory.grid.stacks.clear()
		check(player.inventory.unequip(slot), "takes it off")
		check(not _layer(player, SLOTS[slot]).visible, "%s is gone again" % SLOTS[slot])


func test_layers_stay_on_the_body() -> void:
	var player := add_player()
	_dress_fully(player)
	player.health.restore(20.0)
	player.injuries.restore(true, true)
	await seconds(0.1)
	var seen := {}
	var strayed: Array[String] = []
	var watch := func() -> void:
		seen[player.animator.action] = true
		for path in LAYERS:
			var layer := _layer(player, path)
			if layer.visible and (layer.animation != player.animator.animation or layer.frame != player.animator.frame or layer.global_position != player.animator.global_position):
				strayed.append("%s in %s" % [path, player.animator.animation])
			if not layer.visible and path != ^"Animator/HeldItem":
				strayed.append("no %s in %s" % [path, player.animator.animation])
	get_tree().physics_frame.connect(watch)
	for code: Key in [KEY_D, KEY_S, KEY_A, KEY_W]:
		key(code, true)
		await seconds(0.35)
		key(code, false)
		await seconds(0.25)
	player.set_crouching(true)
	key(KEY_D, true)
	await seconds(0.5)
	key(KEY_D, false)
	player.set_crouching(false)
	await seconds(0.3)
	player.try_attack(Vector2.LEFT)
	await seconds(0.9)
	player.try_dodge()
	await seconds(0.6)
	player.receive_hit(5.0, player)
	await seconds(0.8)
	player.receive_hit(500.0, player)
	await seconds(1.0)
	get_tree().physics_frame.disconnect(watch)
	check(strayed.is_empty(), "%d times: %s" % [strayed.size(), strayed.slice(0, 4)])
	for action: StringName in [&"limp", &"crouch_walk", &"swipe", &"hurt", &"death"]:
		check(action in seen, "%s was part of it: %s" % [action, seen.keys()])


## The right hand is behind the body when he looks away to the left.
func test_the_hand_is_on_the_right_side_of_the_coat() -> void:
	var player := add_player()
	_dress_fully(player)
	var held := _layer(player, ^"Animator/HeldItem")
	for facing in Facing.COUNT:
		player.face(Facing.to_ground(facing))
		await seconds(0.05)
		var is_below := held.get_index() < _layer(player, ^"Animator/Coat").get_index()
		check(is_below == (facing in HeldItemSprite.BEHIND), "looking %s it is %s" % [Facing.SUFFIXES[facing], "below" if is_below else "on top"])
	check(player.animator.get_child_count() == LAYERS.size(), "nothing got lost")


func test_nobody_goes_to_bed_with_a_rucksack() -> void:
	var player := add_player()
	_wear(player, &"rucksack")
	_wear(player, &"winter_deel")
	player.animator.pose(&"lie", Facing.SE, 0)
	check(not _layer(player, ^"Animator/Bag").visible and _layer(player, ^"Animator/Coat").visible, "the bag is taken off for it")
	player.animator.pose(&"sit", Facing.SE, 0)
	check(_layer(player, ^"Animator/Bag").visible, "but not to sit down")


# --- wounds ----------------------------------------------------------------------------------------------

func test_wounds_follow_what_happened() -> void:
	var player := add_player()
	await seconds(0.1)
	player.receive_hit(20.0, player)
	check(_look(player, ^"Animator/ArmWound") == "", "a scratch is not seen: %.0f" % player.health.current)
	await seconds(0.8)
	player.receive_hit(30.0, player)
	check(_look(player, ^"Animator/ArmWound") == "wound_arm" and _look(player, ^"Animator/LegWound") == "", "half dead, a torn sleeve: %.0f" % player.health.current)
	await seconds(0.8)
	player.receive_hit(30.0, player)
	check(player.is_limping() and _look(player, ^"Animator/LegWound") == "wound_leg", "and the leg he limps on: %.0f" % player.health.current)
	await seconds(0.8)
	await _treat(player, &"bandage")
	check(_look(player, ^"Animator/ArmWound") == "bandage", "a bandage on it: %s" % _look(player, ^"Animator/ArmWound"))
	check(not player.is_limping() and _look(player, ^"Animator/LegWound") == "", "38 points, no limping, no blood")
	player.receive_hit(1.0, player)
	check(_look(player, ^"Animator/ArmWound") == "bandage_soaked", "hit again it bleeds through")
	await seconds(0.8)
	await _treat(player, &"rag")
	check(_look(player, ^"Animator/ArmWound") == "bandage", "until it is changed")
	player.health.heal(30.0)
	check(_look(player, ^"Animator/ArmWound") == "bandage", "it stays on while he gets better: %.0f" % player.health.current)
	player.health.heal(100.0)
	check(_look(player, ^"Animator/ArmWound") == "" and not _layer(player, ^"Animator/ArmWound").visible, "and comes off when he is well")


## A sheet takes a moment to load. That moment may not be the one of the blow.
func test_a_blow_does_not_wait_for_its_picture() -> void:
	for look: String in ["wound_arm", "wound_leg", "bandage", "bandage_soaked"]:
		check(InjurySprite.SHEETS.has(load(OverlaySprite.FRAMES % ("worn/%s" % look))), "%s is there from the start" % look)


func test_only_blows_leave_wounds() -> void:
	var player := add_player()
	await seconds(0.1)
	player.health.take_damage(80.0)                     # as hunger and cold do it
	check(player.is_limping(), "hardly alive")
	check(_look(player, ^"Animator/ArmWound") == "" and _look(player, ^"Animator/LegWound") == "", "but nobody bit him")
	player.inventory.grid.add(ItemDatabase.make(&"painkillers"))
	player.item_use.start(player.inventory.grid.stacks.back(), player.inventory.grid)
	await wait_for(func() -> bool: return not player.item_use.is_busy(), 4.0)
	check(_look(player, ^"Animator/ArmWound") == "", "a pill is no bandage")
	player.inventory.grid.add(ItemDatabase.make(&"bandage"))
	player.item_use.start(player.inventory.grid.stacks.back(), player.inventory.grid)
	await seconds(0.3)
	player.item_use.cancel()
	check(_look(player, ^"Animator/ArmWound") == "", "nor is one that was not finished")


func test_wounds_are_saved() -> void:
	for state: Array in [[true, false, "wound_arm"], [false, true, "bandage"], [true, true, "bandage_soaked"], [false, false, ""]]:
		var player := add_player()
		player.health.restore(40.0)
		player.injuries.restore(state[0], state[1])
		_wear(player, &"rucksack")
		var data: Dictionary = JSON.parse_string(JSON.stringify(player.save_state()))
		player.free()
		var other := add_player()
		other.load_state(data)
		check(_look(other, ^"Animator/ArmWound") == state[2], "%s, not %s" % [state[2], _look(other, ^"Animator/ArmWound")])
		check(_look(other, ^"Animator/Bag") == "rucksack", "the bag as well")
		for name_of_key: String in ["wound_open", "wound_dressed"]:
			data.erase(name_of_key)
		other.load_state(data)                          # from before 0.6.6
		check(_look(other, ^"Animator/ArmWound") == "wound_arm", "an old save only knows how much is left")
		data.health = 90.0
		other.load_state(data)
		check(_look(other, ^"Animator/ArmWound") == "", "and that this is enough")
		other.free()


# --- bearing ------------------------------------------------------------------------------------------------

func test_he_stands_as_he_feels() -> void:
	var player := add_player()
	check(await _settle(player) == &"idle", "well: %s" % player.animator.action)
	player.rest.set_value(30.0)
	check(await _settle(player) == &"weary", "short of sleep: %s" % player.animator.action)
	player.health.restore(20.0)
	check(await _settle(player) == &"nurse", "badly hurt: %s" % player.animator.action)
	player.stamina.regen_per_second = 0.0
	player.stamina.restore(0.0, true)
	check(await _settle(player) == &"winded", "out of breath comes first: %s" % player.animator.action)
	player.stamina.restore(100.0, false)
	player.health.restore(100.0)
	player.rest.set_value(100.0)
	check(await _settle(player) == &"idle", "and well again: %s" % player.animator.action)
	player.body_temperature.set_value(BodyTemperatureComponent.NORMAL - 2.6)
	check(await _settle(player) == &"shiver", "cold: %s" % player.animator.action)
	player.rest.set_value(30.0)
	check(await _settle(player) == &"shiver", "which is worse than being tired: %s" % player.animator.action)


## Somebody who only stands there looks around from time to time, and not when there is something to do.
func test_he_looks_around() -> void:
	var player := add_player()
	await seconds(0.2)
	var animation := player.animation
	animation._until_glance = 0.5
	var seen: Array[StringName] = []
	for _i in 280:
		await get_tree().physics_frame
		if seen.is_empty() or seen.back() != player.animator.action:
			seen.append(player.animator.action)
	check(seen == [&"idle", &"glance", &"idle"], "once: %s" % [seen])
	check(animation._until_glance >= PlayerAnimation.GLANCE_EVERY.x, "and not again soon")
	animation._until_glance = 0.1
	await seconds(0.4)
	check(player.animator.action == &"glance", "another time: %s" % player.animator.action)
	key(KEY_D, true)
	await seconds(0.3)
	check(player.animator.action != &"glance", "and off he goes")
	key(KEY_D, false)


func test_he_gets_into_it_and_out_of_it() -> void:
	var player := add_player()
	player.stamina.regen_per_second = 0.0
	await seconds(0.2)
	player.stamina.restore(0.0, true)
	var seen: Array[StringName] = []
	for _i in 40:
		await get_tree().physics_frame
		if seen.is_empty() or seen.back() != player.animator.action:
			seen.append(player.animator.action)
	check(seen == [&"to_winded", &"winded"] or seen == [&"idle", &"to_winded", &"winded"], "bends down: %s" % [seen])
	key(KEY_D, true)
	await seconds(0.15)
	check(player.animator.action not in [&"winded", &"to_winded"], "and walks off without delay: %s" % player.animator.action)
	await seconds(0.3)
	check(player.animator.action == &"walk", "upright: %s" % player.animator.action)
	key(KEY_D, false)
	await seconds(0.6)
	check(player.animator.action == &"winded", "stops for breath again: %s" % player.animator.action)
	player.stamina.restore(100.0, false)
	player.health.restore(20.0)
	seen.clear()
	for _i in 50:
		await get_tree().physics_frame
		if seen.is_empty() or seen.back() != player.animator.action:
			seen.append(player.animator.action)
	check(seen == [&"to_winded", &"idle", &"to_nurse", &"nurse"], "straightens up in between: %s" % [seen])


func test_other_things_come_first() -> void:
	var player := add_player()
	player.stamina.regen_per_second = 0.0
	player.health.restore(20.0)
	await seconds(0.4)
	player.set_crouching(true)
	check(await _settle(player) == &"crouch_idle", "crouching: %s" % player.animator.action)
	player.set_crouching(false)
	check(await _settle(player) == &"nurse", "upright again: %s" % player.animator.action)
	player.try_attack(Vector2.RIGHT)
	await seconds(0.9)
	check(player.animator.action == &"guard", "hands up after a blow: %s" % player.animator.action)
	await seconds(player.config.guard_time)
	check(player.animator.action == &"nurse", "then lowered: %s" % player.animator.action)
	await seconds(0.2)
	player.inventory.grid.add(ItemDatabase.make(&"canned_beef"))
	player.item_use.start(player.inventory.grid.stacks.back(), player.inventory.grid)
	check(await _settle(player) == &"eat", "eats like everybody: %s" % player.animator.action)


## Limping is a drawing: the speed was there before, and the steps still cover the ground.
func test_limping_is_seen_and_changes_nothing() -> void:
	var player := add_player()
	var strides: Dictionary = player.animator.sprite_frames.get_meta(&"strides")
	player.health.restore(20.0)
	key(KEY_D, true)
	await seconds(0.8)
	check(player.animator.action == &"limp", "limps: %s" % player.animator.action)
	check_near(player.ground_velocity.length(), player.config.walk_speed * lerpf(player.config.limp_speed, 1.0, 20.0 / 30.0), 0.02, "as fast as ever")
	var phase := player.animation.phase
	var from := player.global_position
	for _i in 10:
		await get_tree().physics_frame
	check_near(fposmod(player.animation.phase - phase, 1.0) * float(strides[&"limp"]), Iso.distance(from, player.global_position), 0.03, "no foot slides")
	player.health.restore(60.0)
	await seconds(0.2)
	check(player.animator.action == &"walk", "and walks again: %s" % player.animator.action)
	key(KEY_D, false)


## The cloud comes out of the mouth, wherever that is.
func test_breath_comes_from_the_mouth() -> void:
	var player := add_player()
	var breath := player.get_node(^"Breath") as Breath
	var heights := {}
	for action: StringName in [&"idle", &"winded", &"crouch_idle", &"run", &"sit"]:
		player.animator.pose(action, Facing.E, 0)
		heights[action] = breath.get_mouth()
	check_near(heights[&"idle"].y, -41.0, 2.5, "standing")
	check(heights[&"winded"].y > heights[&"idle"].y + 4.0 and heights[&"winded"].x > heights[&"idle"].x + 6.0, "gasping: %s" % [heights])
	check(heights[&"crouch_idle"].y > heights[&"idle"].y + 8.0, "crouching")
	check(heights[&"sit"].y > heights[&"idle"].y + 8.0, "sitting")
	player.animator.pose(&"winded", Facing.W, 0)
	check(breath.get_mouth().x < -6.0, "and to the other side")
