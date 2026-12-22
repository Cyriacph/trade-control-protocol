class_name FacilitySlot
extends Button
## Scene component: one planet facility slot (greybox pilot, #038).
## Greybox law: default engine theme, no custom styling — the button
## text carries the slot state until the art pass (docs/art_backlog.md
## item 3). Scene file facility_slot.tscn is produced by
## generate_components.gd — never hand-edited.
##
## The state machine anticipates timed construction; the current economy
## builds instantly, so slots are only ever EMPTY or BUILT and progress
## stays 0 (decisions #038).

signal build_requested(facility_name: String)

enum SlotState { EMPTY, BUILDING, BUILT }

@export var facility_name: String = "":
	set(v):
		facility_name = v
		_refresh()
@export var state: SlotState = SlotState.EMPTY:
	set(v):
		state = v
		_refresh()
@export var progress: float = 0.0:
	set(v):
		progress = v
		_refresh()


func _ready() -> void:
	pressed.connect(_on_pressed)
	_refresh()


func _on_pressed() -> void:
	## Clicking an empty slot requests its facility; built slots are inert.
	if state == SlotState.EMPTY and facility_name != "":
		build_requested.emit(facility_name)


func _refresh() -> void:
	if not is_node_ready():
		return
	match state:
		SlotState.EMPTY:
			if facility_name == "":
				text = "EMPTY"
			else:
				text = "BUILD %s" % facility_name.to_upper()
		SlotState.BUILDING:
			text = "BUILDING %d%%" % int(progress * 100.0)
		SlotState.BUILT:
			text = facility_name.to_upper()
