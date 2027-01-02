class_name SisterCare
extends RefCounted
## What her brother can do for her and with her, and what that means to her. The panel only
## offers it; the rules are here.

const COMFORT_SECONDS := 3.0
const TOGETHER_SECONDS := 6.0
const TUCK_IN_SECONDS := 2.0
const DRAW_SECONDS := 8.0
## Doing the same thing again within this time means much less.
const FRESH_AFTER_HOURS := 5.0
const FULL_ABOVE := 92.0

var sister: Sister
var player: Player
var story: Story


func _init(new_sister: Sister, new_player: Player) -> void:
	sister = new_sister
	player = new_player
	story = Story.find(new_sister)


func talk() -> void:
	sister.mind.hold()
	story.tell(&"talk", "SPEAKER_HER")
	sister.remember_moment(&"talk")


func comfort() -> bool:
	sister.mind.hold()
	return player.begin_task("TASK_COMFORT", COMFORT_SECONDS, func() -> void:
		var was_afraid := sister.needs.fear > 45.0
		var share := _freshness(&"comfort")
		sister.needs.fear = maxf(sister.needs.fear - 30.0 * (1.0 if was_afraid else share) - 6.0, 0.0)
		_cheer(5.0 * share)
		sister.needs.trust((2.5 if was_afraid else 1.0) * share)
		sister.remember_moment(&"comfort")
		player.deeds.add(&"moment", share)
		story.tell(&"comfort" if was_afraid else &"comfort_calm", "SPEAKER_HER"), &"", INF, SisterHold.READY) and sister.hold.begin(&"embrace")


func sit_together() -> bool:
	sister.mind.hold()
	return player.begin_task("TASK_TOGETHER", TOGETHER_SECONDS, func() -> void:
		var share := _freshness(&"together")
		sister.needs.fear = maxf(sister.needs.fear - 18.0 * share, 0.0)
		_cheer(9.0 * share)
		sister.needs.trust(2.0 * share)
		sister.needs.warmth = minf(sister.needs.warmth + 6.0, SisterNeeds.MAXIMUM)
		player.rest.set_value(minf(player.rest.value + 1.5, RestComponent.MAXIMUM))
		sister.remember_moment(&"together")
		player.deeds.add(&"moment", share)
		story.tell(&"together", "SPEAKER_HER"), &"", INF, SisterHold.READY) and sister.hold.begin(&"nestle")


## The tale is told page by page in the panel; it counts when it has been told to the end.
func read_story() -> void:
	sister.mind.hold()
	sister.hold.begin(&"nestle")
	story.tell(&"tale", "TALE_TITLE")


func finish_story() -> void:
	var share := _freshness(&"story")
	sister.needs.fear = maxf(sister.needs.fear - 20.0, 0.0)
	_cheer(12.0 * share)
	sister.needs.trust(3.0 * share)
	sister.needs.energy = maxf(sister.needs.energy - 6.0, 0.0)
	sister.remember_moment(&"story")
	player.deeds.add(&"moment", share)


## Something they can do something with: she has it, or it is in the bag or a cupboard.
func has_thing(id: StringName) -> bool:
	return id in sister.gifts or Stores.around(player).count(id) > 0


func draw_together() -> bool:
	if not has_thing(&"crayons"):
		return false
	sister.mind.hold()
	return player.begin_task("TASK_DRAW", DRAW_SECONDS, func() -> void:
		var share := _freshness(&"draw")
		_cheer(11.0 * share)
		sister.needs.trust(2.5 * share)
		sister.needs.fear = maxf(sister.needs.fear - 10.0 * share, 0.0)
		sister.home.add_drawing()
		sister.remember_moment(&"draw")
		player.deeds.add(&"moment", share)
		story.tell(&"drawn_together", "SPEAKER_HER"), &"", INF, SisterHold.READY) and sister.hold.begin(&"nestle")


## Both on the floor, the bones before them. False if there are none or he has his hands full.
func sit_down_to_play() -> bool:
	if not has_thing(&"shagai") or not player.is_free():
		return false
	sister.mind.hold()
	return sister.hold.begin(&"nestle")


## What a game was worth. Returns what it is that she talks about now.
func finish_race(race: HorseRace) -> StringName:
	var share := _freshness(&"race")
	var has_won := race.get_winner() == HorseRace.Who.HER
	var is_let := has_won and race.is_seen_through()
	_cheer((9.0 + (3.0 if has_won and not is_let else 0.0)) * share)
	sister.needs.trust(2.5 * share)
	sister.needs.fear = maxf(sister.needs.fear - 12.0 * share, 0.0)
	sister.remember_moment(&"race")
	player.deeds.add(&"moment", share)
	story.add(&"shagai_played")
	if has_won:
		story.add(&"shagai_won")
	return &"race_let" if is_let else &"race_won" if has_won else &"race_lost"


## Something she says in a panel of its own, or null if all of it was said just now.
func pick_words(topic: StringName) -> DialogueLine:
	var line := story.book.pick(topic, Facts.of(sister), story.get_minutes())
	if line != null:
		story.book.remember(line, story.get_minutes())
		story.run(line.does)
	return line


func tuck_in() -> bool:
	return player.begin_task("TASK_TUCK_IN", TUCK_IN_SECONDS, func() -> void:
		var share := _freshness(&"tuck_in")
		sister.needs.warmth = minf(sister.needs.warmth + 12.0 * share, SisterNeeds.MAXIMUM)
		sister.needs.fear = maxf(sister.needs.fear - 25.0, 0.0)
		sister.needs.trust(1.5 * share)
		sister.remember_moment(&"tuck_in")
		player.deeds.add(&"moment", share)
		player.noticed.emit("NOTICE_TUCKED_IN"), &"", INF, SisterHold.READY)


## Food, medicine and presents that are there, in the bag or in the cupboards.
func get_presents() -> Array[ItemStack]:
	return Stores.around(player).find_all(_is_for_her, func(item: ItemDefinition) -> float:
		if item.find(GiftProperties) != null:
			return 300.0
		var use := item.find(ConsumableProperties) as ConsumableProperties
		return 200.0 + use.warmth if use.satiety > 0.0 else use.satiety)


func give(item: ItemDefinition) -> bool:
	var gift := item.find(GiftProperties) as GiftProperties
	var food := item.find(ConsumableProperties) as ConsumableProperties
	if gift == null and food.satiety > 0.0 and sister.needs.satiety > FULL_ABOVE:
		sister.mind.hold()
		story.tell(&"fed_full", "SPEAKER_HER")
		return false
	if not Stores.around(player).take(item.id):
		return false
	if gift != null:
		_give_present(item, gift)
	elif food.satiety > 0.0:
		_feed(item, food)
	else:
		sister.needs.illness = maxf(sister.needs.illness - 45.0 * Home.get_care_factor(sister), 0.0)
		sister.needs.health = minf(sister.needs.health + food.health * 0.6 * player.skills.get_factor(&"healing") * Home.get_care_factor(sister), SisterNeeds.MAXIMUM)
		sister.remember_moment(&"medicine")
		player.deeds.add(&"heal")
		story.remark(&"medicine")
	sister.needs.refresh()
	return true


func ask(id: StringName) -> bool:
	var needs := sister.needs
	var is_unwilling := id not in [&"warm_up", &"nap"] and (needs.satiety < 25.0 or needs.energy < 12.0 or needs.joy < 12.0)
	story.remark(&"ask_no" if is_unwilling else &"ask_yes")
	if is_unwilling:
		sister.mind.release()
		return false
	sister.mind.begin(id)
	if sister.get_hours_since(&"asked") > 1.0:
		needs.trust(0.5)
	sister.remember_moment(&"asked")
	return true


## The more he looks after her, the better he knows what makes her glad.
func _cheer(amount: float) -> void:
	sister.needs.cheer(amount * player.skills.get_factor(&"joy"))


## 1 if it has been a while, less if it was only just now.
func _freshness(moment: StringName) -> float:
	return clampf(sister.get_hours_since(moment) / FRESH_AFTER_HOURS, 0.15, 1.0)


func _feed(item: ItemDefinition, food: ConsumableProperties) -> void:
	sister.needs.eat(food)
	if not food.leaves.is_empty():
		var rest := ItemDatabase.make(food.leaves)
		if not Stores.around(player).put(rest):
			player.item_use.left_over.emit(rest)
	var is_hot := food.warmth > 0.0
	_cheer(6.0 if is_hot else 3.0)
	if sister.get_hours_since(&"fed") > 3.0:
		sister.needs.trust(1.5)
	sister.remember_moment(&"fed")
	story.add(&"fed")
	player.deeds.add(&"feed")
	Sounds.play(food.use_sound, sister.global_position, sister, 0.0)
	sister.mind.begin(&"eat", 8.0)
	sister.mind.meal = null                     # this one is already in her stomach
	sister.ate.emit(item, true)
	story.remark(&"fed_warm" if is_hot else &"fed")


func _give_present(item: ItemDefinition, gift: GiftProperties) -> void:
	var is_new := item.id not in sister.gifts
	if is_new:
		sister.gifts.append(item.id)
	_cheer(gift.joy * (1.0 if is_new else 0.35))
	sister.needs.trust(4.0 if is_new else 1.0)
	sister.remember_moment(&"gift")
	story.add(&"gifts")
	if is_new:
		player.deeds.add(&"gift")
	story.remark(&"gift")
	if Facts.of(sister).get_value("days.birthday") in [0, 1]:
		story.set_flag(&"birthday_gift")
		sister.needs.trust(6.0)
	sister.mind.begin({&"draw": &"draw", &"read": &"read"}.get(gift.activity, &"play"))


func _is_for_her(item: ItemDefinition) -> bool:
	if item.find(GiftProperties) != null:
		return true
	var use := item.find(ConsumableProperties) as ConsumableProperties
	if use == null:
		return false
	return use.satiety > 0.0 or (item.category == ItemDefinition.Category.MEDICAL and sister.needs.illness > 10.0 or sister.needs.health < 70.0) and use.health > 0.0
