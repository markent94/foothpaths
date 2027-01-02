class_name Folk
extends RefCounted
## Everyone who may turn up in your valley. Who they are is up to chance, but no two share a name, a coat or a knack.

const WOMEN: Array[String] = ["Ada", "Cleo", "Edda", "Fern", "Greta", "Ida", "Juno", "Maren", "Nell", "Petra", "Tilda", "Wren"]
const MEN: Array[String] = ["Anton", "Bram", "Caspar", "Emil", "Finn", "Gus", "Hugo", "Jasper", "Milo", "Otto", "Rufus", "Silas"]
const WOMENS_CUTS: Array[int] = [Person.Cut.BUN, Person.Cut.BRAIDS, Person.Cut.LONG, Person.Cut.CURLS]
const MENS_CUTS: Array[int] = [Person.Cut.SHORT, Person.Cut.TUFT, Person.Cut.BEARD, Person.Cut.CURLS]

var _women := WOMEN.duplicate()
var _men := MEN.duplicate()
var _coats := range(1, Look.COATS.size())  # the first one is yours
var _knacks := Items.materials.duplicate()
var _habits: Array[bool] = [true, false, false, false]  # one in four sleeps outside
var _welcomed := false  # has the first stranger come
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


## The first stranger finds you at the first dusk, or night, when a fire burns near your stores.
func step(world: World) -> void:
	if _welcomed or world.phase() == World.Phase.DAY:
		return
	var fire := world.home_fire()
	if fire == null or fire.glow < 0.5:
		return
	_welcomed = true
	world.settle_in(meet(Vector2(0.5, World.ROAD_Y + 0.5)))
	world.told.emit("Someone has seen your fire.")


## Someone you have not seen before.
func meet(at: Vector2) -> Person:
	var p := Person.new()
	p.pos = at
	p.is_woman = _rng.randf() < 0.5
	p.name = _take(_women if p.is_woman else _men)
	p.cut = _any(WOMENS_CUTS if p.is_woman else MENS_CUTS)
	p.hair = _rng.randi_range(0, Look.HAIR.size() - 1)
	p.skin = _rng.randi_range(0, Look.SKIN.size() - 1)
	p.coat = _take(_coats)
	p.knack = _take(_knacks)
	p.sleeps_out = _take(_habits)
	p.loves = _any(Items.does.keys())
	return p


func _any(choices: Array) -> Variant:
	return choices[_rng.randi_range(0, choices.size() - 1)]


# Takes one out at random, so that nobody else gets it.
func _take(left: Array) -> Variant:
	return left.pop_at(_rng.randi_range(0, left.size() - 1))
