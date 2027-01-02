extends WinterSuite
## The whole of chapter 2, lived through day by day by people who have prepared differently well. It is
## what the week is worth: who has done much has room for mistakes, who has done half of it gets
## through with work, and who has done nothing and does nothing does not.


func test_who_has_prepared_well() -> void:
	var main := await _begin(&"good")
	var life := await _live_through(main)
	check(life.verdict >= Readiness.GOOD_FROM, "he was ready: %.2f" % life.verdict)
	check(life.is_over and life.outcome == &"good", "over, and both are well: %s" % life)
	check(life.coldest > 12.0 and life.her > 90.0, "she was never cold: %.0f° %.0f" % [life.coldest, life.her])
	check(life.wood > 5, "and there is wood left: %d" % life.wood)
	check(main.story.chapter == LongNight.CHAPTER_THAW and not main.sister.home.get_front_door().is_snowed, "the door opens")


func test_who_has_prepared_a_little() -> void:
	var main := await _begin(&"modest")
	var life := await _live_through(main)
	check(life.is_over and life.outcome != &"hard", "over: %s" % life)
	check(life.wood <= 8 and life.food <= 2, "with almost nothing left: %d %d" % [life.wood, life.food])
	check(life.told.size() >= 9, "and there was much to decide: %s" % [life.told])


func test_who_has_only_begun_but_fights_for_it() -> void:
	var main := await _begin(&"careless")
	var life := await _live_through(main)
	check(life.is_over, "it can be done: %s" % life)
	check(life.outcome == &"hard" and life.coldest < 8.0, "but it was close: %s" % life)
	check(life.told.count(&"trial_fence") >= 2, "he burned the fence")


func test_who_has_not_prepared_and_lets_it_happen() -> void:
	var main := await _begin(&"poor")
	var life := await _live_through(main, false)
	check(life.verdict < Readiness.FAIR_FROM, "he was not ready: %.2f" % life.verdict)
	check(not life.is_over, "nobody lives through it like that: %s" % life)
	check(main.season.get_days_held() > 0.5, "but it does not happen at once: %.2f days" % main.season.get_days_held())
	check(life.told.size() >= 4, "and not without having been asked: %s" % [life.told])
