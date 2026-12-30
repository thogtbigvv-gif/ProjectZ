class_name HeroTeller
extends RefCounted
## Brings onto the screen what becomes of him: what he has learned. One for every session, as
## StoryTeller is for his sister and WorldTeller for the settlement.

var _main: Main


func _init(main: Main) -> void:
	_main = main


func follow(player: Player) -> void:
	player.set_meta(&"hero_teller", self)        # lives as long as he does
	player.skills.learned.connect(_on_learned)


func _on_learned(skill: Skill, level: int) -> void:
	_main.notices.show_toast(_main.tr("NOTICE_LEARNED") % [_main.tr(skill.name_key), level])
	_main.story.remark(StringName("learned_" + skill.id))
