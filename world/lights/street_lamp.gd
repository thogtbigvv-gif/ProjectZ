class_name StreetLamp
extends WorldLight
## A lamp in the street. There has been no power since before the first day, but now and then
## something somewhere starts up again for some minutes. See EventWork.

## Game minutes until it goes out again.
var minutes_left := 0.0

var _until_blink := 0.0


func _ready() -> void:
	super()
	add_to_group(&"street_lamps")
	var clock := GameClock.find(self)
	if clock != null:
		clock.ticked.connect(_on_ticked)
	_show()


func _process(delta: float) -> void:
	super(delta)
	_until_blink -= delta
	if _until_blink <= 0.0:                      # the tube does not hold
		var is_dark := ($Glow as CanvasItem).visible and randf() < 0.3
		($Glow as CanvasItem).visible = not is_dark
		_until_blink = randf_range(0.04, 0.12) if is_dark else randf_range(0.3, 4.0)
	if not ($Glow as CanvasItem).visible:
		energy = 0.0


func burn(minutes: float) -> void:
	minutes_left = minutes
	_show()


func _on_ticked() -> void:
	if minutes_left > 0.0:
		minutes_left -= GameClock.TICK_MINUTES
		if minutes_left <= 0.0:
			_show()


func _show() -> void:
	is_lit = minutes_left > 0.0
	enabled = is_lit
	($Glow as CanvasItem).visible = is_lit
	set_process(is_lit)                          # there are many, and they are dark
	if is_lit:
		Sounds.start_loop(&"hum_loop", self)
	else:
		Sounds.stop_loop(self)


func save_state() -> Dictionary:
	return {minutes_left = snappedf(minutes_left, 0.1)}


func load_state(state: Dictionary) -> void:
	burn(state.get("minutes_left", 0.0))
