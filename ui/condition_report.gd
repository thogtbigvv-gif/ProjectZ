class_name ConditionReport
extends VBoxContainer
## The state of the survivor in whole sentences, the most urgent first. See Condition.


func show_state(player: Player) -> void:
	show_lines(Condition.get_report(player))


## For places with little room.
func show_summary(player: Player) -> void:
	show_lines(Condition.get_summary(player))


func show_lines(lines: Array[Condition.Line]) -> void:
	while get_child_count() < lines.size():
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	for i in get_child_count():
		var label := get_child(i) as Label
		label.visible = i < lines.size()
		if label.visible:
			label.size.x = maxf(size.x, custom_minimum_size.x)      # or it breaks after every letter at first
			label.text = lines[i].text
			label.modulate = UiStyle.DIM if lines[i].level == Condition.Level.FINE else UiStyle.color_of(lines[i].level)
