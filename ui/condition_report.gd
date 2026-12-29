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
		add_child(ReportLine.new())
	var left := most_rows
	for i in get_child_count():
		var row := get_child(i) as ReportLine
		row.visible = i < lines.size() and (most_rows == 0 or left > 0)
		if row.visible:
			left -= row.show_line(lines[i], maxf(size.x, custom_minimum_size.x), left)
