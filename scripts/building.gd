class_name Building
extends RefCounted
## Setting things down and taking them back, all by pointing with the mouse. What is in your hand goes where you point,
## or right beside it if it only fits there. Walls go up all around whatever you draw, from one corner to the other.

const ARM := 6.0  # how far from you things can go, and come back from
const NOWHERE := Vector2i(-1, -1)

var aim := Vector2.ZERO  # where you point
var is_aiming := false  # whether you have just moved the mouse there, so that you mean what is under it
var corner := NOWHERE  # where you started to draw walls


# ---- where things go ----

## Where what is in your hand would go. It is never further away than your arm reaches, and anything but a wall slips
## into the closest place beside it where it fits. A door looks for a wall. For a bed this is the end with the pillow.
func site(world: World) -> Vector2i:
	var item := world.placing()
	var at := world.you.pos + (aim - world.you.pos).limit_length(ARM)
	var tile := Vector2i(at.floor())
	if item == World.Item.WALL:
		return tile
	var best := tile
	var closest := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			var beside := tile + Vector2i(x, y)
			var away := at.distance_to(Vector2(beside) + Vector2(0.5, Thing.tiles_of(World.BECOMES[item], beside).size() * 0.5))
			if away < closest and (item != World.Item.DOOR or world.things.has(beside)) and trouble(world, item, beside) == "":
				closest = away
				best = beside
	return best


## What keeps something from standing somewhere, or an empty text. A pastime also needs room for its seats, a door can go
## into a wall, and apart from walls nothing can go right before a door.
func trouble(world: World, item: int, tile: Vector2i) -> String:
	if item == World.Item.DOOR and world.things.has(tile) and world.things[tile].kind == World.Kind.WALL:
		return "" if _leads_somewhere(world, tile) else "Nobody could get through there"
	var tiles := Thing.tiles_of(World.BECOMES[item], tile)
	if not tiles.all(_is_open.bind(world)):
		return "Something is in the way"
	if item in Evenings.KINDS and not world.evenings.seat_tiles(tile).all(_is_open.bind(world)):
		return "There is no room for the seats"
	if not item in [World.Item.WALL, World.Item.DOOR]:
		for t in tiles:
			for side in Rooms.SIDES:
				if world.things.has(t + side) and world.things[t + side].kind == World.Kind.DOOR:
					return "That would block the door"
	for p: Person in world.helpers + [world.you]:
		var at := Vector2i(p.pos.floor())
		if p.doing == World.Doing.ASLEEP and (at in tiles or at + Vector2i.DOWN in tiles):
			return "Somebody is asleep there"
	return ""


func _is_open(tile: Vector2i, world: World) -> bool:
	return not world.ways.is_solid(tile) and not world.things.has(tile) and not world.evenings.is_seat(tile)


# Whether people could walk through a wall if there was a door in it.
func _leads_somewhere(world: World, tile: Vector2i) -> bool:
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		if not world.ways.is_solid(tile + way) and not world.ways.is_solid(tile - way):
			return true
	return false


# ---- setting down ----

func can_set_down(world: World) -> bool:
	return world.placing() >= 0 and trouble(world, world.placing(), site(world)) == ""


## You press the button with something in your hand. Walls wait until you have drawn where they go. Returns false if there
## is nothing to set down, or it does not fit.
func press(world: World) -> bool:
	var item := world.placing()
	if item == World.Item.WALL and (can_set_down(world) or world.rooms.is_piece(world.things, site(world))):
		corner = site(world)
		return true
	if not can_set_down(world):
		return false
	var tile := site(world)
	_put(world, tile)
	_step_aside(world, Thing.tiles_of(World.BECOMES[item], tile))
	world._after_building()
	return true


func is_drawing(world: World) -> bool:
	return corner != NOWHERE and world.placing() == World.Item.WALL


## The ground you have drawn so far, with the walls around it.
func drawn(world: World) -> Rect2i:
	return Rect2i(corner, Vector2i.ONE).merge(Rect2i(site(world), Vector2i.ONE))


## Where walls would go up: each tile that has none yet, with what is wrong there.
func plan(world: World) -> Dictionary:
	var to := site(world)
	var tiles := {corner: true}  # in the order they go up in
	var at := corner
	for turn: Vector2i in [Vector2i(to.x, corner.y), to, Vector2i(corner.x, to.y), corner]:
		while at != turn:
			at += (turn - at).sign()
			tiles[at] = true
	var found := {}
	for tile: Vector2i in tiles:
		if not world.rooms.is_piece(world.things, tile):
			found[tile] = trouble(world, World.Item.WALL, tile)
	return found


## You let go of the button: the walls you have drawn go up, as far as they last.
func let_go(world: World) -> void:
	if is_drawing(world):
		var tiles := plan(world)
		var built: Array[Vector2i] = []
		for tile: Vector2i in tiles:
			if tiles[tile] == "" and world.placing() == World.Item.WALL:
				_put(world, tile)
				built.append(tile)
		if not built.is_empty():
			_step_aside(world, built)
			world._after_building()
	corner = NOWHERE


# Puts up one of what is in your hand. If there are more of them in your pack, the next one is in your hand.
func _put(world: World, tile: Vector2i) -> void:
	var item := world.held()
	var pack := world.you.pack
	var left := pack.slots[world.hand].y - 1
	pack.slots[world.hand] = Vector2i(item, left) if left > 0 else Pack.EMPTY
	if left == 0 and pack.count(item) > 0:
		world.hand = pack.find(item)
	if world.things.has(tile):  # a door that goes into a wall
		world._take_away(world.things[tile])
		if pack.room_for(World.Item.WALL) >= 0:
			pack.add(World.Item.WALL)
	world.struck.emit(world.add(World.BECOMES[item], tile))


# Whoever stands where something has just gone up is moved to the closest open ground.
func _step_aside(world: World, tiles: Array[Vector2i]) -> void:
	for p: Person in world.helpers + [world.you]:
		var here := Vector2i(p.pos.floor())
		if not here in tiles or not world.ways.is_solid(here):
			continue
		var best := p.pos
		var closest := INF
		for y in range(-2, 3):
			for x in range(-2, 3):
				var middle := Vector2(here + Vector2i(x, y)) + World.MIDDLE
				if not world.ways.is_solid(here + Vector2i(x, y)) and middle.distance_to(p.pos) < closest:
					closest = middle.distance_to(p.pos)
					best = middle
		p.pos = world.ways.push_clear(best)


# ---- taking back ----

## What you point at, if you made it and can reach it, or null.
func piece(world: World) -> Thing:
	var thing: Thing = world.things.get(Vector2i(aim.floor()))
	if thing == null or not World.BECOMES.values().has(thing.kind) or world.you.doing in [World.Doing.ASLEEP, World.Doing.PLAYING]:
		return null
	return thing if thing.closest(world.you.pos).distance_to(world.you.pos) <= ARM else null


## Takes what you point at back into your hand, or only if it is a wall. Returns whether that was a wall.
func take_back(world: World, only_walls := false) -> bool:
	var thing := piece(world)
	if thing == null or (only_walls and thing.kind != World.Kind.WALL):
		return false
	var problem := _what_holds(world, thing)
	if problem != "":
		world.told.emit(problem)
		return false
	world._take_away(thing)
	var item: int = World.BECOMES.find_key(thing.kind)
	if world.you.pack.room_for(item) >= 0:
		world.hand = world.you.pack.add(item)
	if thing.kind == World.Kind.FIRE:
		world.store[World.Item.WOOD] += thing.stock
	world._after_building()
	return thing.kind == World.Kind.WALL


# Why something cannot be taken back right now, or an empty text. If you are shut in with a full pack, a wall just comes down.
func _what_holds(world: World, thing: Thing) -> String:
	if thing.glow > 0.0:
		return "The fire is still burning."
	for p in world.helpers:
		if (p.bed == thing and p.doing == World.Doing.ASLEEP) or (p.spot == thing and p.doing == World.Doing.PLAYING):
			return "%s is using that." % p.name
	if world.you.pack.room_for(World.BECOMES.find_key(thing.kind)) < 0 and not (world.shut_in and thing.kind == World.Kind.WALL):
		return "Your pack is full. Put something away first."
	return ""


# ---- what the mouse does ----

## What the buttons do where you point, as [button, text]. Without a button, it says what is wrong.
func prompts(world: World) -> Array[PackedStringArray]:
	if is_drawing(world):
		return [_about_walls(world)]
	var found: Array[PackedStringArray] = []
	var item := world.placing()
	if can_set_down(world):
		if item == World.Item.WALL:
			found.append(["Drag", "Draw a room"])
		else:
			found.append(["Click", "Put the door in" if item == World.Item.DOOR else "Set it down"])
		return found
	if item == World.Item.WALL and world.rooms.is_piece(world.things, site(world)):
		found.append(["Drag", "Go on from here"])
	elif item >= 0 and not world.reaches(world.under_mouse()):
		found.append(["", trouble(world, item, site(world))])
	if is_aiming and piece(world) != null:
		found.append(["Right-click", "Take the %s back" % World.ITEM_NAMES[World.BECOMES.find_key(piece(world).kind)]])
	return found


func _about_walls(world: World) -> PackedStringArray:
	var tiles := plan(world)
	var many := tiles.values().count("")
	var have := world.you.pack.count(World.Item.WALL)
	if many == 0:
		return ["", "Something is in the way" if not tiles.is_empty() else "There is a wall already"]
	var text := "Put up %d wall%s" % [many, "" if many == 1 else "s"] if have >= many else "Put up %d of %d walls" % [have, many]
	var inside := drawn(world).size - Vector2i(2, 2)
	if inside.x > 0 and inside.y > 0:
		text += ", %d by %d inside" % [inside.x, inside.y]
		if inside.x * inside.y > Rooms.MOST:
			text += ": too big for a room"
	return ["Let go", text]
