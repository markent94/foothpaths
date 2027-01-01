class_name Pack
extends RefCounted
## What someone carries, in slots. A slot holds a few pieces of the same material or wall, or a single thing that was made.

const EMPTY := Vector2i(-1, 0)

var slots: Array[Vector2i] = []  # which Item, and how many of it
var stack: int  # how many pieces fit in a slot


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
		if item in World.STACKED and slots[i].x == item and slots[i].y < stack:
			return i
	return slots.find(EMPTY)


func can_take(item: int, many: int) -> bool:
	var room := 0
	for slot in slots:
		if slot == EMPTY:
			room += stack if item in World.STACKED else 1
		elif slot.x == item and item in World.STACKED:
			room += stack - slot.y
	return room >= many


## The first slot with an item in it, or -1.
func find(item: int) -> int:
	return slots.find_custom(func(slot: Vector2i) -> bool: return slot.x == item)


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
