class_name WorldTeller
extends RefCounted
## Brings onto the screen what the settlement does on its own: the nights of the horde, crates from
## the air. What belongs to the two of them is told by StoryTeller. One for every session.

const FAR_GROANS := 3

var _main: Main


func _init(main: Main) -> void:
	_main = main


func follow(player: Player) -> void:
	player.set_meta(&"teller", self)             # lives as long as he does
	_connect(_main.horde.announced, _on_horde_announced)
	_connect(_main.horde.arrived, _on_horde_arrived)
	_connect(_main.horde.passed, _on_horde_passed)
	_connect(_main.events.crate_fell, _on_crate_fell)
	for salvage: Salvage in _main.get_tree().get_nodes_in_group(&"salvage"):
		salvage.taken.connect(func(_by: Player, is_all: bool) -> void:
			if is_all:
				_main.story.remark(&"salvaged"))


## To things that outlive the session, without leaving anything behind.
func _connect(source: Signal, target: Callable) -> void:
	source.connect(target)
	_main.player.tree_exiting.connect(func() -> void: source.disconnect(target))


func _on_horde_announced() -> void:
	_main.story.remark(&"horde_signs")
	_main.notices.show_toast(_main.tr("NOTICE_HORDE_TONIGHT"), Condition.Level.WARN)


func _on_horde_arrived(_number: int, side: StringName) -> void:
	for i in FAR_GROANS:
		Sounds.play_around(&"zombie_groan", randf() * TAU, 6.0 + 3.0 * i)
	_main.player.sleep.wake("WOKE_HORDE")
	_main.notices.show_toast(_main.tr("NOTICE_HORDE_HERE") % _main.tr("FROM_" + side.to_upper()), Condition.Level.DANGER)
	_main.story.remark(&"horde_here")


func _on_crate_fell(pile: GroundPile) -> void:
	_main.notices.show_toast(_main.tr("NOTICE_CRATE") % _main.tr("AT_" + _main.horde.name_side(pile.global_position).to_upper()), Condition.Level.FINE)
	_main.story.remark(&"crate")
	_main.story.add(&"crates")


func _on_horde_passed(fallen: int, number: int) -> void:
	var key := "NOTICE_HORDE_ALL" if fallen >= number else "NOTICE_HORDE_SOME" if fallen > 0 else "NOTICE_HORDE_OVER"
	_main.notices.show_toast(_main.tr(key).format({fallen = fallen, number = number}))
	_main.story.add(&"hordes")
	if _main.player.is_alive():
		_main.player.deeds.add(&"horde")
	_main.story.remark(&"horde_over")
