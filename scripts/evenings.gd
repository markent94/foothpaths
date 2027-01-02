class_name Evenings
extends RefCounted
## The time between work and bed: the pastimes you set down, who sits where, and what a good evening is worth.
##
## Everyone has a pastime they love. They enjoy any of them, but that one most. A good evening gives helpers
## more spirit for the next day, and makes your lantern burn longer. It is better still in a rec room.

const KINDS := {World.Item.GAMES: World.Kind.GAMES, World.Item.DRUM: World.Kind.DRUM, World.Item.FLOWERS: World.Kind.FLOWERS}
const SEATS: Array[Vector2] = [Vector2(-0.85, 0.05), Vector2(0.85, 0.05), Vector2(0.0, 0.8)]  # from the middle of its tile
const NEAR_HOME := 20.0  # how far from the stores people go for a pastime
const JOY_SECONDS := 36.0  # until someone has had all the joy an evening can give
const SNUG := 1.5  # how much better that is in a rec room
const LIKED := 0.5  # how much of that helpers get out of a pastime that is not the one they love
const SPIRIT := 0.3  # how much faster a joy of 1 makes a helper, all the next day
const GLOW := 0.5  # how much longer it makes your lantern burn

const DOES := {World.Kind.GAMES: "Play a game", World.Kind.DRUM: "Play the drum", World.Kind.FLOWERS: "Look after the flowers"}
const WISHES := {
	World.Kind.GAMES: "Back home we played checkers every evening. I always lost.",
	World.Kind.DRUM: "I used to play the drum when the day was done.",
	World.Kind.FLOWERS: "We had flowers by our door back home. I loved looking after them.",
}
const STORIES := {
	World.Kind.GAMES: "My grandmother taught me this game. She cheated, you know. I never told her.",
	World.Kind.DRUM: "I last drummed at my sister's wedding. I never thought I would again.",
	World.Kind.FLOWERS: "My mother grew these. Now it smells like home here, too.",
}
const AT_PLAY: Array[String] = ["Come and sit with us.", "This is the best part of the day.", "A little longer, and then to bed."]
const IN_REC_ROOM: Array[String] = ["Good company and a warm room. What more could I want?", "Shut the door and stay a while.", "I look forward to this all day."]
const AFTERWARDS := "That was a lovely evening. I could work all day!"

var spots: Array[Thing] = []  # every pastime that stands in the valley


func has(kind: int) -> bool:
	return spots.any(func(spot: Thing) -> bool: return spot.kind == kind)


func seat(spot: Thing, chair: int) -> Vector2:
	return spot.centre() + SEATS[chair]


## Whether a tile is where people sit at a pastime.
func is_seat(tile: Vector2i) -> bool:
	return spots.any(func(spot: Thing) -> bool: return tile in seat_tiles(spot.tile))


func seat_tiles(tile: Vector2i) -> Array[Vector2i]:
	return [tile + Vector2i.LEFT, tile + Vector2i.RIGHT, tile + Vector2i.DOWN]


## The seat someone would take at a pastime: their own, or else the closest one that is free, or -1.
func free_chair(world: World, spot: Thing, p: Person) -> int:
	if p.spot == spot:
		return p.chair
	var best := -1
	for chair in SEATS.size():
		var taken := (world.helpers + [world.you]).any(func(o: Person) -> bool: return o.spot == spot and o.chair == chair)
		if taken or world.ways.is_solid(Vector2i(seat(spot, chair).floor())):
			continue
		if best < 0 or p.pos.distance_to(seat(spot, chair)) < p.pos.distance_to(seat(spot, best)):
			best = chair
	return best


## How much better a pastime is for the place it stands in.
func comfort(world: World, spot: Thing) -> float:
	var room := world.rooms.at(spot.tile)
	return SNUG if room != null and room.is_rec_room() else 1.0


## The most joy someone can get out of a pastime.
func worth(world: World, p: Person, spot: Thing) -> float:
	return comfort(world, spot) * (1.0 if p == world.you or spot.kind == p.loves else LIKED)


## Picks a seat for a helper: where they enjoy it most, and if that is in several places, at the closest.
func choose(world: World, p: Person) -> void:
	var best: Thing = null
	var highest := -INF
	for spot in spots:
		if spot in p.barred or free_chair(world, spot, p) < 0 or spot.centre().distance_to(world.stores.centre()) > NEAR_HOME:
			continue
		var score := worth(world, p, spot) * 1000.0 - p.pos.distance_to(spot.centre())
		if score > highest:
			highest = score
			best = spot
	if best != null:
		p.chair = free_chair(world, best, p)
	p.spot = best


## One moment of fun for whoever sits at a pastime.
func enjoy(world: World, p: Person, dt: float) -> void:
	p.joy = maxf(p.joy, minf(worth(world, p, p.spot), p.joy + dt / JOY_SECONDS * comfort(world, p.spot)))
