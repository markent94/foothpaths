class_name Building
extends RefCounted
## Setting things down and taking them back, all by pointing with the mouse. What is in your hand goes where you point,
## or right beside it if it only fits there. Walls and floors are drawn from one corner to the other: walls go up all around
## that, and floors all over it.

const ARM := 6.0  # how far from you things can go, and come back from
const NOWHERE := Vector2i(-1, -1)
const FULL := "Your pack is full. Put something away first."

var aim := Vector2.ZERO  # where you point
var is_aiming := false  # whether you have just moved the mouse there, so that you mean what is under it
var corner := NOWHERE  # where you started to draw


# ---- where things go ----

## Where what is in your hand would go. It is never further away than your arm reaches, and anything that you do not draw
## slips into the closest place beside it where it fits. A door looks for a wall. For a bed this is the end with the pillow.
func site(world: World) -> Vector2i:
	var item := world.placing()
	var at := world.you.pos + (aim - world.you.pos).limit_length(ARM)
	var tile := Vector2i(at.floor())
	if _is_drawn(item):
		return tile
	var best := tile
	var closest := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			var beside := tile + Vector2i(x, y)
			var away := at.distance_to(Vector2(beside) + Vector2(0.5, tiles_of(item, beside).size() * 0.5))
			if away < closest and (item != World.Item.DOOR or world.things.has(beside)) and trouble(world, item, beside) == "":
				closest = away
				best = beside
	return best


## The tiles that something stands on, or lies on.
func tiles_of(item: int, tile: Vector2i) -> Array[Vector2i]:
	return Thing.tiles_of(World.BECOMES.get(item, -1), tile)


# Whether you draw it from corner to corner, instead of setting it down with a click.
func _is_drawn(item: int) -> bool:
	return item == World.Item.WALL or item in World.FLOORS


# Whether a tile has what you would draw there already. Floors need nothing under a wall, as they reach up to its middle.
func _has(world: World, item: int, tile: Vector2i) -> bool:
	if item == World.Item.WALL:
		return world.rooms.is_piece(world.things, tile)
	return world.floors.get(tile, -1) == item or (world.things.has(tile) and world.things[tile].kind == World.Kind.WALL)


## What keeps something from standing somewhere, or an empty text. A floor also goes under what you made. A pastime needs
## room for its seats too, a door can go into a wall, and apart from walls nothing can go right before a door.
func trouble(world: World, item: int, tile: Vector2i) -> String:
	if item in World.FLOORS:
		var is_clear: bool = not world.things.has(tile) or World.BECOMES.values().has(world.things[tile].kind)
		return "" if is_clear and Rect2i(0, 0, World.W, World.H).has_point(tile) else "Something is in the way"
	if item == World.Item.DOOR and world.things.has(tile) and world.things[tile].kind == World.Kind.WALL:
		return "" if _leads_somewhere(world, tile) else "Nobody could get through there"
	var tiles := tiles_of(item, tile)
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
	return world.placing() >= 0 and not gives_way(world) and trouble(world, world.placing(), site(world)) == ""


## Whether a click uses what you point at, instead of setting down what is in your hand beside it. What you draw only gives
## way where it does not fit: a floor still goes under a bed, and a wall right behind someone.
func gives_way(world: World) -> bool:
	var what: Variant = world.pointed_at()
	if not world.reaches(what) or not world.prompt(what)[1]:
		return false
	var tile := Vector2i(aim.floor())
	var is_on_it: bool = world.things.get(tile) == what
	if _is_drawn(world.placing()):
		return is_on_it and trouble(world, world.placing(), tile) != ""
	return what is Person or is_on_it


## You press the button with something in your hand. Walls and floors wait until you have drawn where they go. Returns false
## if there is nothing to set down, or it does not fit.
func press(world: World) -> bool:
	var item := world.placing()
	if _is_drawn(item) and (can_set_down(world) or _has(world, item, site(world))):
		corner = site(world)
		return true
	if not can_set_down(world):
		return false
	var tile := site(world)
	_put(world, tile)
	_step_aside(world, tiles_of(item, tile))
	world._after_building()
	return true


func is_drawing(world: World) -> bool:
	return corner != NOWHERE and _is_drawn(world.placing())


## The ground you have drawn so far, from corner to corner.
func drawn(world: World) -> Rect2i:
	return Rect2i(corner, Vector2i.ONE).merge(Rect2i(site(world), Vector2i.ONE))


## Where walls or floors would go: each tile that has none yet, with what is wrong there, in the order they are put there.
func plan(world: World) -> Dictionary:
	var item := world.placing()
	var to := site(world)
	var tiles := {corner: true}
	if item == World.Item.WALL:
		var at := corner
		for turn: Vector2i in [Vector2i(to.x, corner.y), to, Vector2i(corner.x, to.y), corner]:
			while at != turn:
				at += (turn - at).sign()
				tiles[at] = true
	else:
		for y in absi(to.y - corner.y) + 1:
			for x in absi(to.x - corner.x) + 1:
				tiles[corner + Vector2i(x, y) * (to - corner).sign()] = true
	var found := {}
	for tile: Vector2i in tiles:
		if not _has(world, item, tile):
			found[tile] = trouble(world, item, tile)
	return found


## You let go of the button: what you have drawn is built, as far as your pack lasts.
func let_go(world: World) -> void:
	if is_drawing(world):
		var item := world.placing()
		var tiles := plan(world)
		var built: Array[Vector2i] = []
		for tile: Vector2i in tiles:
			if tiles[tile] == "" and world.held() == item:
				_put(world, tile)
				built.append(tile)
		if item in World.FLOORS:
			world.rebuilt.emit()
		elif not built.is_empty():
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
	if item in World.FLOORS:
		var before: int = world.floors.get(tile, -1)
		world.lay(item, tile)
		if before >= 0:
			_give_back(world, before)
		return
	if world.things.has(tile):  # a door that goes into a wall
		world._take_away(world.things[tile])
		_give_back(world, World.Item.WALL)
	world.struck.emit(world.add(World.BECOMES[item], tile))


# What you take back or replace goes into your pack, or to the stores if there is no room for it. Returns its slot, or -1.
func _give_back(world: World, item: int) -> int:
	if world.you.pack.room_for(item) >= 0:
		return world.you.pack.add(item)
	world.keep(item, 1)
	world.told.emit("Your pack is full, so the %s went to your stores." % World.ITEM_NAMES[item])
	return -1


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


## The floor you point at, as an Item, if you can reach it, or -1.
func floor_there(world: World) -> int:
	var tile := Vector2i(aim.floor())
	if world.you.doing in [World.Doing.ASLEEP, World.Doing.PLAYING] or (Vector2(tile) + World.MIDDLE).distance_to(world.you.pos) > ARM:
		return -1
	return world.floors.get(tile, -1)


## Takes what you point at back into your hand: what stands there, or the floor if nothing does or you have a floor in your
## hand. With the button held down it goes on, but only with the same thing. Returns what it goes on with, or -1.
func take_back(world: World, only := -1) -> int:
	var thing := piece(world)
	var ground := floor_there(world)
	if ground >= 0 and (ground == only or (only < 0 and (thing == null or world.held() in World.FLOORS))):
		if world.you.pack.room_for(ground) < 0:
			world.told.emit(FULL)
			return -1
		world.take_up(Vector2i(aim.floor()))
		world.hand = world.you.pack.add(ground)
		world.rebuilt.emit()
		return ground
	if thing == null or (only >= 0 and World.BECOMES.find_key(thing.kind) != only):
		return -1
	var problem := _what_holds(world, thing)
	if problem != "":
		world.told.emit(problem)
		return -1
	world._take_away(thing)
	var item: int = World.BECOMES.find_key(thing.kind)
	var slot := _give_back(world, item)
	if slot >= 0:
		world.hand = slot
	if thing.kind == World.Kind.FIRE:
		world.store[World.Item.WOOD] += thing.stock
	world._after_building()
	return item if _is_drawn(item) else -1


# Why something cannot be taken back right now, or an empty text. If you are shut in with a full pack, a wall just comes down.
func _what_holds(world: World, thing: Thing) -> String:
	if thing.glow > 0.0:
		return "The fire is still burning."
	for p in world.helpers:
		if (p.bed == thing and p.doing == World.Doing.ASLEEP) or (p.spot == thing and p.doing == World.Doing.PLAYING):
			return "%s is using that." % p.name
	if world.you.pack.room_for(World.BECOMES.find_key(thing.kind)) < 0 and not (world.shut_in and thing.kind == World.Kind.WALL):
		return FULL
	return ""


# ---- what the mouse does ----

## What the buttons do where you point, as [button, text]. Without a button, it says what is wrong.
func prompts(world: World) -> Array[PackedStringArray]:
	if is_drawing(world):
		return [_about_drawing(world)]
	var found: Array[PackedStringArray] = []
	var item := world.placing()
	if _is_drawn(item) and _has(world, item, site(world)):
		found.append(["Drag", "Go on from here"])
	elif can_set_down(world):
		if _is_drawn(item):
			found.append(["Drag", "Draw a room" if item == World.Item.WALL else "Draw a floor"])
		else:
			found.append(["Click", "Put the door in" if item == World.Item.DOOR else "Set it down"])
		return found
	elif item >= 0 and not world.reaches(world.pointed_at()):
		found.append(["", trouble(world, item, site(world))])
	var back: int = floor_there(world) if item in World.FLOORS else World.BECOMES.find_key(piece(world).kind) if piece(world) != null else -1
	if is_aiming and back >= 0:
		found.append(["Right-click", "Take the %s back" % World.ITEM_NAMES[back]])
	return found


func _about_drawing(world: World) -> PackedStringArray:
	var is_floor := world.placing() in World.FLOORS
	var tiles := plan(world)
	var many := tiles.values().count("")
	var have := world.you.pack.count(world.placing())
	if many == 0:
		return ["", "Something is in the way" if not tiles.is_empty() else "There is a %s already" % ("floor" if is_floor else "wall")]
	var number := str(many) if have >= many else "%d of %d" % [have, many]
	var text := "%s %s %s%s" % ["Lay" if is_floor else "Put up", number, "tile" if is_floor else "wall", "" if many == 1 else "s"]
	if is_floor:
		return ["Let go", "%s, %d by %d" % [text, drawn(world).size.x, drawn(world).size.y]]
	var inside := drawn(world).size - Vector2i(2, 2)
	if inside.x > 0 and inside.y > 0:
		text += ", %d by %d inside" % [inside.x, inside.y]
		if inside.x * inside.y > Rooms.MOST:
			text += ": too big for a room"
	return ["Let go", text]
