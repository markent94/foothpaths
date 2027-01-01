class_name Pack
extends RefCounted
## What someone carries, in slots. A slot holds some pieces of one material, or a single thing that was made.

const EMPTY := Vector2i(-1, 0)

var slots: Array[Vector2i] = []  # which Item, and how many of it
var stack: int  # how many pieces of a material fit in a slot


func _init(size: int, pieces: int) -> void:
	slots.resize(size)
	slots.fill(EMPTY)
	stack = pieces


func count(item: int) -> int:
	var total := 0
	for slot in slots:
		if slot.x == item:
			total += slot.y
	return total


## The slot that one more of an item would go into, or -1 if there is no room for it.
func room_for(item: int) -> int:
	for i in slots.size():
		if item in World.MATERIALS and slots[i].x == item and slots[i].y < stack:
			return i
	return slots.find(EMPTY)


## Adds one of an item, for which there has to be room. Returns the slot it went into.
func add(item: int) -> int:
	var i := room_for(item)
	slots[i] = Vector2i(item, slots[i].y + 1)
	return i


func remove(item: int) -> void:
	for i in range(slots.size() - 1, -1, -1):
		if slots[i].x == item:
			slots[i] = Vector2i(item, slots[i].y - 1) if slots[i].y > 1 else EMPTY
			return


## How many pieces of material are in it.
func gathered() -> int:
	var total := 0
	for item in World.MATERIALS:
		total += count(item)
	return total


func drop_gathered() -> void:
	for i in slots.size():
		if slots[i].x in World.MATERIALS:
			slots[i] = EMPTY
