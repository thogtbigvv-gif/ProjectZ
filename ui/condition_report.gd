class_name ConditionReport
extends VBoxContainer
## The state of the survivor in whole sentences, the most urgent first. See Condition.

## So many rows of text at most, or 0 for as many as it takes. The last statements go first.
var most_rows := 0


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
	var left := most_rows
	for i in get_child_count():
		var label := get_child(i) as Label
		label.visible = i < lines.size()
		if label.visible:
			label.size.x = maxf(size.x, custom_minimum_size.x)      # or it breaks after every letter at first
			label.text = lines[i].text
			label.modulate = UiStyle.DIM if lines[i].level == Condition.Level.FINE else UiStyle.color_of(lines[i].level)
			label.max_lines_visible = -1
			if most_rows > 0:
				label.visible = left > 0
				label.max_lines_visible = clampi(label.get_line_count(), 1, maxi(left, 1))
				label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
				label.custom_minimum_size.y = label.max_lines_visible * label.get_line_height() + (label.max_lines_visible - 1) * label.get_theme_constant(&"line_spacing")
				left -= label.max_lines_visible
