extends TestSuite
## What is said and thought in passing stands at the lower edge, one voice at a time, in two rows
## at most, and never over anything else one needs.

const DEVICES := preload("res://tests/suites/test_touch.gd").DEVICES

var main: Main
var speech: Speech


func before_each() -> void:
	TranslationServer.set_locale("en")
	main = await start_story()
	main.story.is_paused = true
	main.sister.needs.is_paused = true             # nobody says anything of his own accord
	speech = main.speech
	await get_tree().process_frame
	speech.clear()
	main.notices.clear()


func after_each() -> void:
	main = null
	speech = null
	TranslationServer.set_locale("en")
	ScreenArea.override_safe_px = Rect2i()
	get_window().size = Vector2i(1280, 720)
	await super()


func test_one_voice_at_a_time() -> void:
	speech.say(main.sister, "You are back!")
	speech.say(main.player, "I am back.")
	check(speech.get_text_of(main.sister) == "You are back!" and speech.get_text_of(main.player).is_empty(), "first she")
	check(speech.get_shown() == "You are back!" and _get_name() == "Nomin:", "by her name: %s" % _get_name())
	var first := speech.get_area()
	check(first.end.y > get_viewport().get_visible_rect().size.y * 0.7, "at the lower edge: %s" % first)
	var waited := await wait_for(func() -> bool: return not speech.get_text_of(main.player).is_empty(), 6.0)
	check_near(waited, Speech.get_seconds("You are back!"), 0.3, "then he")
	check(speech.get_text_of(main.sister).is_empty() and _get_name() == "Temuulen:", "and only he")
	check_near(speech.get_area().end.y, first.end.y, 1.0, "in the same place")
	await wait_for(func() -> bool: return not speech.get_area().has_area(), 6.0)
	check(speech.get_text_of(main.player).is_empty() and not speech.get_area().has_area(), "then it is quiet: %s" % speech.get_shown())


func test_nobody_repeats_himself() -> void:
	speech.say(main.sister, "Brother!")
	speech.say(main.sister, "Brother!")
	speech.say(main.player, "Here.")
	speech.say(main.player, "Here.")
	check(speech._waiting.size() == 1, "each once: %d wait" % speech._waiting.size())


## What is said in the same breath is a talk and comes to its end. Something else that would come
## much too late is not said at all.
func test_nobody_says_what_has_long_been_over() -> void:
	const LONG := "This is a rather long sentence that takes a while until one has read it to the end."
	for i in 4:
		speech.say(main.sister if i % 2 == 0 else main.player, "%d %s" % [i, LONG])
	check(speech._waiting.size() == 3, "a whole talk is told: %d wait" % speech._waiting.size())
	await get_tree().process_frame
	speech.say(main.player, "By the way.")
	check(speech._waiting.size() == 3, "but nothing else after so much")
	speech.clear()
	speech.say(main.sister, "Look.")
	await get_tree().process_frame
	speech.say(main.player, "I see it.")
	check(speech._waiting.size() == 1, "after one word there is room for another: %s, %d" % [speech.get_shown(), speech._waiting.size()])


func test_a_cry_does_not_wait() -> void:
	speech.say(main.player, "Mother's tea. I would give everything for mother's tea.")
	speech.say(main.player, "And bread.")
	await seconds(0.3)
	speech.say(main.sister, "There is somebody!", true)
	speech.say(main.player, "Behind me!", true)
	check(speech.get_text_of(main.sister) == "There is somebody!", "at once")
	check(speech._waiting.size() == 1 and speech._waiting[0].text == "Behind me!", "he answers, and thinks no longer of tea")
	speech.clear()
	await get_tree().process_frame
	speech.say(main.player, "Mother's tea. I would give everything for mother's tea.")
	await seconds(0.2)
	main.story.is_paused = false
	main.sister.needs.is_paused = false
	put_beside_her()
	main.sister.senses.startled.emit(&"scared_intruder")
	check(not speech.get_text_of(main.sister).is_empty(), "so is it when somebody is in the house: %s" % speech.get_shown())


## The radio of a floor that he has left.
func test_who_is_gone_says_no_more() -> void:
	var radio := Node2D.new()
	main.add_child(radio)
	speech.say(radio, "Hello? Is anybody there?")
	speech.say(main.player, "Yes!")
	check(speech.get_text_of(radio) != "" and _get_name() == "The radio:", "it speaks")
	radio.free()
	check(not speech.get_area().has_area() and speech._now == null and speech._waiting.is_empty(), "nobody answers a radio that is gone")
	speech.say(main.sister, "It is quiet.")
	await get_tree().process_frame
	check(speech.get_text_of(main.sister) == "It is quiet.", "and others can talk")


## Everything there is, in both languages, on a PC and on every phone.
func test_every_word_can_be_read() -> void:
	var keys: Array[String] = []
	for topic: Array in DialogueBook.get_topics().values():
		for line: DialogueLine in topic:
			for text in line.texts:
				if text not in keys:
					keys.append(text)
	check(keys.size() > 300, "%d texts" % keys.size())
	var screens: Array[Array] = [[Vector2i(1280, 720), Rect2i(), false]]
	for device: Array in DEVICES.values():
		screens.append([device[0], device[1], true])
	for locale: String in ["en", "mn"]:
		TranslationServer.set_locale(locale)
		for screen in screens:
			ScreenArea.override_safe_px = screen[1]
			get_window().size = screen[0]
			main.set_touch_mode(screen[2])
			await get_tree().process_frame
			await get_tree().process_frame
			var limits := ScreenArea.get_safe_rect(get_viewport()).grow(0.5)
			var bad: Array[String] = []
			var most := 0
			for key in keys:
				speech.clear()
				var who: Node2D = main.sister if key.begins_with("HER_") else main.player
				speech.say(who, tr(key))
				most = maxi(most, speech._now.parts.size())
				var said := ""
				for i in speech._now.parts.size():
					speech._part = i
					speech._show_part()
					said += speech.get_shown() + " "
					var place := speech.get_area()
					var rows := speech._text.get_line_count()
					if rows > Speech.MOST_ROWS or not limits.encloses(place) or _get_buttons().any(func(other: Rect2) -> bool: return other.intersects(place)):
						bad.append("%s %d: %d rows, %s" % [key, i, rows, place])
				if said.replace(" ", "") != tr(key).replace(" ", ""):
					bad.append("%s: not all of it: %s" % [key, said])
			check(bad.is_empty(), "%s %s: %s" % [locale, screen[0], bad.slice(0, 4)])
			check(most <= 4, "%s %s: nothing is torn into more than %d parts" % [locale, screen[0], most])
	speech.clear()


## The words, below the messages, above the keys that are explained at the beginning.
func test_everything_has_its_place() -> void:
	const LONG := "This is a rather long sentence that takes a while until one has read it to the end, and longer."
	for touch_mode: bool in [false, true]:
		main.set_touch_mode(touch_mode)
		var hint := main.hud.get_node(^"%Hint") as Control
		for with_hint: bool in [false, true]:
			if with_hint and touch_mode:
				continue
			hint.visible = with_hint
			hint.modulate.a = 1.0
			main.notices.clear()
			speech.clear()
			await get_tree().process_frame
			speech.say(main.player, LONG)
			for i in 4:
				main.notices.show_toast("Message %d" % i)
			await seconds(0.2)
			var words := speech.get_area()
			var messages := main.notices.get_area()
			check(words.has_area() and messages.has_area(), "both are there")
			check(messages.end.y <= words.position.y, "touch %s: messages %s above the words %s" % [touch_mode, messages, words])
			check(main.notices.get_node(^"%Toasts").get_child_count() == Notices.MOST_BESIDE_WORDS, "not too many")
			check(not with_hint or words.end.y <= hint.get_global_rect().position.y, "above the keys")
			hint.visible = false
			await get_tree().process_frame
			check_near(speech.get_area().end.y, words.end.y, 0.5, "it does not jump while one reads")
	main.set_touch_mode(false)


## A panel that needs the place gets it. Afterwards he says it, if it is still worth a word.
func test_what_waits_for_a_panel() -> void:
	main.set_touch_mode(true)
	put_beside_her()
	await get_tree().process_frame
	speech.say(main.sister, "I have drawn something for you!")
	await seconds(0.3)
	check(speech.get_area().has_area(), "one reads it")
	main.inventory_screen.open()
	await seconds(0.3)
	check(not speech.get_area().has_area(), "not over the bag")
	main.inventory_screen.close()
	await seconds(0.3)
	check(speech.get_area().has_area() and speech.get_shown().begins_with("I have drawn"), "from the beginning, when it is closed")
	main.inventory_screen.open()
	await seconds(Speech.PATIENCE + 0.5)
	main.inventory_screen.close()
	await seconds(0.3)
	check(not speech.get_area().has_area() and speech._now == null, "later nobody remembers it")
	main.sister_panel.open(main.sister)
	main.sister.needs.satiety = 10.0
	speech.say(main.sister, "I am hungry.")
	await seconds(0.3)
	var words := speech.get_area()
	check(not words.has_area() or not words.intersects(main.sister_panel.get_area()), "nor over a panel: %s, %s" % [words, main.sister_panel.get_area()])


# --- helpers -----------------------------------------------------------------------------------------

func put_beside_her() -> void:
	main.player.global_position = PathFollower.nearest_walkable(main.player, main.sister.global_position + Iso.to_screen(Vector2(0.8, 0.0)))


func _get_name() -> String:
	return speech._name.text


func _get_buttons() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if main.touch_controls.visible:
		for button: Control in main.touch_controls.get_node(^"Safe").get_children():
			if button is TouchActionButton:
				result.append(button.get_global_rect())
	return result
