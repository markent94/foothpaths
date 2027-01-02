class_name Folk
extends RefCounted
## Everyone who may turn up in your valley. Who they are is up to chance, but nobody gets a name, a
## coat or a knack that someone else has, until every one of them is taken.

const WOMEN: Array[String] = ["Ada", "Cleo", "Edda", "Fern", "Greta", "Ida", "Juno", "Maren", "Nell", "Petra", "Tilda", "Wren"]
const MEN: Array[String] = ["Anton", "Bram", "Caspar", "Emil", "Finn", "Gus", "Hugo", "Jasper", "Milo", "Otto", "Rufus", "Silas"]
const WOMENS_CUTS: Array[int] = [Person.Cut.BUN, Person.Cut.BRAIDS, Person.Cut.LONG, Person.Cut.CURLS]
const MENS_CUTS: Array[int] = [Person.Cut.SHORT, Person.Cut.TUFT, Person.Cut.BEARD, Person.Cut.CURLS]
const HABITS: Array[bool] = [true, false, false, false]  # one in four sleeps outside
const FRIGHTS: Array[String] = ["Eyes! There were eyes!", "Something touched me!", "I am not sleeping out there!"]
const SEEN_FIRE := "I saw your fire from the road. May I stay?"
const SEEN_BEACON := "There was a light over the woods! I had to see who lit it. May I stay?"

var _women: Array = []  # these hold whoever, or whatever, has not turned up yet
var _men: Array = []
var _coats: Array = []
var _knacks: Array = []
var _habits: Array = []
var _came := 0  # how many strangers have found you
var _came_on := 0  # the last day that one did
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


## Strangers find you at dusk, or at night, when a fire burns near your stores: one to begin with, and one more for every
## beacon that burns again. No more than one comes in a day.
func step(world: World) -> void:
	if world.phase() == World.Phase.DAY or _came_on == world.day() or _came > world.lit_beacons():
		return
	var fire := world.home_fire()
	if fire == null or fire.glow < 0.5:
		return
	var p := meet(Vector2(0.5, World.ROAD_Y + 0.5))
	p.hello = SEEN_FIRE if _came == 0 else SEEN_BEACON
	world.settle_in(p)
	world.told.emit("Someone has seen your fire." if _came == 0 else "Someone has seen the beacon.")
	_came += 1
	_came_on = world.day()


## Someone you have not seen before.
func meet(at: Vector2) -> Person:
	var p := Person.new()
	p.pos = at
	p.is_woman = _rng.randf() < 0.5
	p.name = _take(_women, WOMEN) if p.is_woman else _take(_men, MEN)
	p.cut = _any(WOMENS_CUTS if p.is_woman else MENS_CUTS)
	p.hair = _rng.randi_range(0, Look.HAIR.size() - 1)
	p.skin = _rng.randi_range(0, Look.SKIN.size() - 1)
	p.coat = _take(_coats, range(1, Look.COATS.size()))  # the first one is yours
	p.knack = _take(_knacks, Items.materials)
	p.sleeps_out = _take(_habits, HABITS)
	p.loves = _any(Items.does.keys())
	return p


func _any(choices: Array) -> Variant:
	return choices[_rng.randi_range(0, choices.size() - 1)]


# Takes one out at random, so that nobody else gets it. Once none are left, they all go back in.
func _take(left: Array, all: Array) -> Variant:
	if left.is_empty():
		left.assign(all)
	return left.pop_at(_rng.randi_range(0, left.size() - 1))
