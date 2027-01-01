class_name Hints
extends Object
## The next thing worth doing: a tutorial that follows how far you have come. And what everything is for.

## Indexed by World.Item.
const ABOUT: Array[String] = [
	"You eat it on your own when you get hungry.",
	"You drink it on your own when you get thirsty.",
	"Feeds the fire, and you need it for everything you make.",
	"You need it for tools and houses.",
	"Chops twice as fast. Or give it away, and they chop for you.",
	"Picks twice as fast. Or give it away, and they pick for you.",
	"Draws water twice as fast. Or give it away, and they fetch it.",
	"Breaks stone twice as fast. Or give it away, and they do it.",
	"Keeps the dark off for a minute. It fills up beside a fire.",
	"Keeps murks away at night, and strangers find you by it.",
	"A bed for one of your people. They work longer before they tire.",
	"A game after work. It seats three.",
	"A little music after work. It seats three.",
	"Something pretty to look after in the evening. It seats three.",
]

## The hint for right now, as [title, text].
static func next(world: World) -> PackedStringArray:
	var you := world.you
	var dark := world.phase() != World.Phase.DAY
	if you.doing == World.Doing.ASLEEP:
		return ["Sleeping", "The murks can come as close as they like. They never step into the light."]
	if you.doing == World.Doing.PLAYING:
		return ["A good evening", "Your lantern will burn %d%% longer tomorrow. Stay a while, or walk away when you like." % (Evenings.GLOW * you.joy * 100.0)]
	if world.following:
		return ["Lead %s home" % world.lost.name, "%s keeps to your heels. Get back to your stores before the lantern burns out." % world.lost.name]
	if you.pos.x > World.GLOOM_FROM:
		if not world.has_lantern():
			return ["Too dark in here", "Murks live in these woods, and they will catch you without a light. Make a lantern first."]
		if world.lost != null:
			return ["Follow the voice", "Someone is calling. Your lantern burns for about %d seconds, so turn back at half." % world.lantern_lasts()]
	if you.needs[World.Item.FOOD] == 0.0 or you.needs[World.Item.WATER] == 0.0:
		return ["You are %s" % ("starving" if you.needs[World.Item.FOOD] == 0.0 else "parched"), "You walk much slower like this. Berries grow on bushes, and the pond is south-west of your house. You eat and drink on your own."]
	for bundle: Array in [
		[World.Item.FIRE, "Set down your campfire", "Close to your stores is best."], [World.Item.HOUSE, "Set down the house", "It needs a lot of clear ground."],
		[World.Item.GAMES, "Set down the game table", "Close to the fire is nice."], [World.Item.DRUM, "Set down the drum", "Close to the fire is nice."],
		[World.Item.FLOWERS, "Set down the flower bed", "Close to the fire is nice."],
	]:
		if you.pack.count(bundle[0]) > 0:
			return [bundle[1], "%s Stand where you want it and press E. %s" % [_take_in_hand(world, bundle[0]), bundle[2]]]
	if world.fires.is_empty():
		if world.have(World.Item.WOOD) == 0 and you.pack.gathered() == 0:
			return ["Chop some wood", "Walk with W A S D or the arrow keys. Stand by a tree and hold E."]
		if world.why_not(World.Item.FIRE) != "":
			return ["Build a fire before dark", "You have %d of the 5 wood it takes. Murks come out at night, and they keep away from fire." % world.have(World.Item.WOOD)]
		return ["Make a campfire", "Press E at the workbench beside your door, and pick the campfire."]
	if dark and world.fires.all(func(f: Thing) -> bool: return f.stock == 0 and f.burn == 0.0):
		return ["The fire is down to embers", "Put some wood on it. Nobody finds their way here without a light."]
	if world.phase() == World.Phase.DUSK and not world.evenings.spots.is_empty():
		return ["The work is done", "Press E at the %s to sit down. A good evening makes your lantern burn longer tomorrow." % _name_of(world.evenings.spots[0].kind)]
	if world.phase() == World.Phase.NIGHT:
		return ["Time for bed", "Stand by the bed in your house and press E. The night is over quickly when you sleep."]
	for p in world.helpers:
		if p.chore < 0:
			return _equip(world, p)
	if not _has_hands(world, World.Item.WOOD) and world.fires.all(func(f: Thing) -> bool: return f.stock < 5):
		return ["Feed the fire", "It burns about 5 wood in a night. Stand by it and hold E to put some on."]
	for need: Array in [[World.Item.FOOD, "Gather food", "Berries grow on bushes."], [World.Item.WATER, "Fetch water", "The pond is south-west of your house."]]:
		if not _has_hands(world, need[0]) and world.have(need[0]) < 3:
			return [need[1], "%s Put what you gather in the stores, by the yellow flag. Everyone here lives off them." % need[2]]
	if world.helpers.is_empty() and dark:
		return ["Wait by the fire", "Someone may have seen it. Or go to bed: you will find out in the morning."]
	if world.helpers.is_empty() and you.pack.count(World.Item.AXE) == 0:
		return ["Make yourself an axe", "You chop twice as fast with one. It takes 3 wood and 2 stone at the workbench."]
	if world.evenings.spots.is_empty() and not world.helpers.is_empty():
		return _cheer(world, world.helpers[0])
	if not world.has_lantern():
		return ["Make a lantern", "Someone is lost in the dark woods to the east. It takes 3 wood and 2 stone to go and look for them."]
	if world.lost != null:
		return ["Go into the woods", "Follow the road east. Your lantern burns for about %d seconds, and fills up again beside your fire." % world.lantern_lasts()]
	for p in world.helpers:
		if p.home == null:
			return ["Build %s a house" % p.name, "They sleep badly on the ground, and tired people work slower. A house takes 12 wood and 6 stone."]
	for p in world.helpers:
		if not p.settled:
			return _cheer(world, p)
	return ["Everyone is home", "You have a fire, a roof for everybody, and good evenings together. This is as far as the valley goes for now."]


# How to get someone to work who has no chore yet.
static func _equip(world: World, p: Person) -> PackedStringArray:
	if not p.met:
		return ["You have company", "Walk up to %s and press E to talk." % p.name]
	if world.chore_to_give(p) >= 0:
		return ["Give %s the %s" % [p.name, World.ITEM_NAMES[world.held()]], "Walk up and press E. They take that chore over for good."]
	var suits := "%s is at their best with a %s." % [p.name, World.ITEM_NAMES[World.TOOL_OF[p.knack]]]
	for tool: int in World.TOOL_OF.values():
		if world.you.pack.count(tool) > 0:
			return ["Give %s a tool" % p.name, "Whatever you give becomes their chore. %s %s" % [_take_in_hand(world, tool), suits]]
	return ["Make a tool for %s" % p.name, "Whatever tool you give becomes their chore. %s" % suits]


# How to make someone feel at home: find out what they love, make it, and sit down at it with them.
static func _cheer(world: World, p: Person) -> PackedStringArray:
	if not p.has_told:
		return ["Talk to %s" % p.name, "Everyone has something they love to do in the evening. Ask them about it."]
	if not world.evenings.has(p.loves):
		return ["Make a %s for %s" % [_name_of(p.loves), p.name], "They used to have one. Make it at the workbench, and set it down near the fire."]
	return ["Spend an evening with %s" % p.name, "When work is done they go to the %s. Sit down there too, and they will feel at home here." % _name_of(p.loves)]


static func _name_of(pastime: int) -> String:
	return World.ITEM_NAMES[Evenings.KINDS.find_key(pastime)]


static func _take_in_hand(world: World, item: int) -> String:
	if world.held() == item:
		return "You have the %s in your hand." % World.ITEM_NAMES[item]
	for i in World.SLOTS:
		if world.you.pack.slots[i].x == item:
			return "Press %d to take the %s in your hand." % [i + 1, World.ITEM_NAMES[item]]
	return ""


# Whether one of your people looks after an item, so that you no longer have to.
static func _has_hands(world: World, item: int) -> bool:
	return world.helpers.any(func(p: Person) -> bool: return p.chore == item)
