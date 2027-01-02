class_name Person
extends RefCounted
## Someone who lives in the valley: you, a helper, or whoever is lost.

enum Cut { BUN, BRAIDS, LONG, CURLS, SHORT, TUFT, BEARD }
enum Need { FOOD, WATER, REST }  # the first two are numbered like the items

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
var bed: Thing
var camp := Vector2.ZERO  # without a bed: where their bedroll lies
var sleeps_out := false  # they would rather lie under the open sky, and sleep as well there as others do in a bed
var has_refused := false  # have they told you so
var goal: Thing  # what they are on their way to gather from
var barred: Array[Thing] = []  # what they found no way to, until something changes
var hello := ""  # what they say when they first see you
var met := false  # have you two spoken yet
var loves := -1  # the pastime they like most, as a World.Item
var has_told := false  # do you know which
var settled := false  # have you two sat down at it together
var joy := 0.0  # how good their last evening was: 1 for a full one outdoors, and more in a rec room
var in_the_dark := 0.0  # for how many seconds they have been out in it
var is_scared := false  # did the dark get to them last night
var spot: Thing  # the pastime they sit at, or are on their way to
var chair := 0  # and which of its seats they have
var route := PackedVector2Array()  # the turns still ahead
var route_to := Vector2.INF
var route_layout := -1


## Makes them look the way you do, as a woman or as a man.
func be_you(woman: bool) -> void:
	is_woman = woman
	cut = Cut.BUN if woman else Cut.TUFT


func lies_at() -> Vector2:
	return bed.centre() if bed != null else camp


## The Need they have least left of, if that is down to some level, or -1.
func lack(level: float) -> int:
	var left := [needs[Need.FOOD], needs[Need.WATER], rest]
	var least: float = left.min()
	return left.find(least) if least <= level else -1
