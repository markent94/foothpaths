class_name Person
extends RefCounted
## Someone who lives in the valley: you, a helper, or whoever is lost.

enum Cut { BUN, BRAIDS, LONG, CURLS, SHORT, TUFT, BEARD }

var name: String
var is_woman := true
var cut: int = Cut.BUN
var hair := 0  # this, skin and coat are places in the lists of colours in Look
var skin := 0
var coat := 0
var pos: Vector2
var face := Vector2.DOWN
var doing: int = World.Doing.STANDING
var pack := Pack.new(World.THEIR_ROOM, 1)
var needs := PackedFloat32Array([1.0, 1.0])  # food and water, by Item
var rest := 1.0
var work := 0.0  # 0..1 through the piece being worked on
var task := -1  # the Item being worked on, or -1
var knack := -1  # the Item they gather twice as fast as other helpers
var chore := -1  # the Item they gather, since you gave them the tool for it, or -1
var home: House
var camp := Vector2.ZERO  # without a house: where their bedroll lies
var goal: Thing  # what they are on their way to gather from
var met := false  # have you two spoken yet
var route := PackedVector2Array()  # the turns still ahead
var route_to := Vector2.INF
var route_layout := -1


## Makes them look the way you do, as a woman or as a man.
func be_you(woman: bool) -> void:
	is_woman = woman
	cut = Cut.BUN if woman else Cut.TUFT


func bed() -> Vector2:
	return home.bed() if home != null else camp


## Where they stand before they lie down.
func bedside() -> Vector2:
	return home.beside_bed() if home != null else camp


func weak() -> bool:
	return needs[World.Item.FOOD] == 0.0 or needs[World.Item.WATER] == 0.0 or rest == 0.0
