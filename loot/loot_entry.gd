class_name LootEntry
extends Resource
## One line of a loot table.

@export var item: ItemDefinition
## How likely compared to the other lines.
@export var weight := 1.0
@export var count_min := 1
@export var count_max := 1
## Only used for items that wear out.
@export_range(0, 1) var condition_min := 0.4
@export_range(0, 1) var condition_max := 1.0
