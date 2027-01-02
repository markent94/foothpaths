class_name Items
extends Object
## Everything you can carry, each described in one place. Icons draws it, and Prop draws it once it stands in the valley.
##
## Every item has a name and says what it is about. Apart from that it only has what applies to it:
##   tint, tool, seconds, past  what you gather: its colour, the tool for it, how long you take for one piece with that
##                              tool, and what people say who have a knack for it
##   cost, batch                what you make: what goes into it, and how many you get at once if that is more than one
##   becomes, girth, tip        what you set down: the World.Kind it is from then on, how far it reaches from the middle of
##                              its tile if it does not fill it, and where it is best put
##   does, wish, story          pastimes: what you do there, and what people who love it say before and after they have it
##   is_floor                   what you lay on the ground, under everything else
##   is_small                   what you find in the woods, and can carry several of in a slot
##   is_keepsake                what you find in a trunk, and what makes a rec room better

const COMPANY := "Close to the fire is nice, and two in one room is even better."
const KEEPSAKE := "In a rec room it makes every evening better."

const ALL := {
	World.Item.FOOD: {
		name = "food", about = "You eat it on your own when you get hungry.",
		tint = Color("c9324c"), tool = World.Item.BASKET, seconds = 0.45,
		past = "I grew up picking berries. Give me a basket and I'll keep us fed.",
	},
	World.Item.WATER: {
		name = "water", about = "You drink it on your own when you get thirsty.",
		tint = Color("4a9fd8"), tool = World.Item.BUCKET, seconds = 0.45,
		past = "I carried water for a whole village once. All I need is a bucket.",
	},
	World.Item.WOOD: {
		name = "wood", about = "Feeds the fire, and you need it for everything you make.",
		tint = Color("9a6a38"), tool = World.Item.AXE, seconds = 0.6,
		past = "I used to fell trees. Hand me an axe and I'll get to work.",
	},
	World.Item.STONE: {
		name = "stone", about = "You need it for tools and walls.",
		tint = Color("9093a0"), tool = World.Item.PICK, seconds = 0.7,
		past = "My family cut stone. With a pick I'd be useful here.",
	},

	# What you make, in the order of the workbench: first what you work with, and then what makes a home.
	World.Item.FIRE: {
		name = "campfire", about = "Keeps murks away at night, and strangers find you by it.",
		cost = {World.Item.WOOD: 5},
		becomes = World.Kind.FIRE, girth = 0.36, tip = "Close to your stores is best.",
	},
	World.Item.LANTERN: {
		name = "lantern", about = "Keeps the dark off for a minute, or less deep in the woods.",
		cost = {World.Item.WOOD: 3, World.Item.STONE: 2},
	},
	World.Item.AXE: {
		name = "axe", about = "Chops twice as fast. Or give it away, and they chop for you.",
		cost = {World.Item.WOOD: 3, World.Item.STONE: 2},
	},
	World.Item.BASKET: {
		name = "basket", about = "Picks twice as fast. Or give it away, and they pick for you.",
		cost = {World.Item.WOOD: 4},
	},
	World.Item.BUCKET: {
		name = "bucket", about = "Draws water twice as fast. Or give it away, and they fetch it.",
		cost = {World.Item.WOOD: 4},
	},
	World.Item.PICK: {
		name = "pick", about = "Breaks stone twice as fast. Or give it away, and they do it.",
		cost = {World.Item.WOOD: 3, World.Item.STONE: 3},
	},
	World.Item.PAVING: {
		name = "stone path", about = "Draw it where people walk. Everyone is much faster on it.",
		cost = {World.Item.STONE: 2}, batch = 8, is_floor = true,
	},
	World.Item.LOGS: {
		name = "log bundle", about = "Lights an old beacon for good. You can carry one at a time.",
		cost = {World.Item.WOOD: 12},
	},
	World.Item.WALL: {
		name = "wall", about = "Draw a room with the mouse, from corner to corner.",
		cost = {World.Item.WOOD: 4, World.Item.STONE: 2}, batch = 8,
		becomes = World.Kind.WALL,
	},
	World.Item.DOOR: {
		name = "door", about = "Click a wall to put it in. Nobody moves in without one.",
		cost = {World.Item.WOOD: 2},
		becomes = World.Kind.DOOR,
	},
	World.Item.PLANKS: {
		name = "wood floor", about = "Draw it indoors or out. It is quick to walk on, too.",
		cost = {World.Item.WOOD: 2}, batch = 8, is_floor = true,
	},
	World.Item.BED: {
		name = "bed", about = "For one person. Put as many in a room as you like.",
		cost = {World.Item.WOOD: 4},
		becomes = World.Kind.BED, tip = "It has to be in a closed room with a door.",
	},
	World.Item.GAMES: {
		name = "game table", about = "A game after work. It seats three.",
		cost = {World.Item.WOOD: 4, World.Item.STONE: 1},
		becomes = World.Kind.GAMES, girth = 0.42, tip = COMPANY,
		does = "Play a game",
		wish = "Back home we played checkers every evening. I always lost.",
		story = "My grandmother taught me this game. She cheated, you know. I never told her.",
	},
	World.Item.DRUM: {
		name = "drum", about = "A little music after work. It seats three.",
		cost = {World.Item.WOOD: 4},
		becomes = World.Kind.DRUM, girth = 0.34, tip = COMPANY,
		does = "Play the drum",
		wish = "I used to play the drum when the day was done.",
		story = "I last drummed at my sister's wedding. I never thought I would again.",
	},
	World.Item.FLOWERS: {
		name = "flower bed", about = "Something pretty to look after in the evening. It seats three.",
		cost = {World.Item.WOOD: 2, World.Item.WATER: 3},
		becomes = World.Kind.FLOWERS, girth = 0.42, tip = COMPANY,
		does = "Look after the flowers",
		wish = "We had flowers by our door back home. I loved looking after them.",
		story = "My mother grew these. Now it smells like home here, too.",
	},

	# What you find in the woods: a light to put anywhere, and then the keepsakes.
	World.Item.GLOWCAP: {
		name = "glowcap", about = "It shines in the dark, wherever you set it down.",
		becomes = World.Kind.GLOWCAP, is_small = true,
	},
	World.Item.CHAIR: {
		name = "rocking chair", about = "It creaks a little. Somebody must have loved it.",
		becomes = World.Kind.CHAIR, girth = 0.36, tip = KEEPSAKE, is_keepsake = true,
	},
	World.Item.CLOCK: {
		name = "tall clock", about = "It still ticks, after all these years.",
		becomes = World.Kind.CLOCK, girth = 0.3, tip = KEEPSAKE, is_keepsake = true,
	},
	World.Item.BOOKS: {
		name = "bookcase", about = "Old stories, and hardly any mice got to them.",
		becomes = World.Kind.BOOKS, girth = 0.42, tip = KEEPSAKE, is_keepsake = true,
	},
	World.Item.MUSIC: {
		name = "gramophone", about = "It plays three songs, and a bit of a fourth.",
		becomes = World.Kind.MUSIC, girth = 0.36, tip = KEEPSAKE, is_keepsake = true,
	},
	World.Item.GLOBE: {
		name = "globe", about = "Nobody can find this valley on it.",
		becomes = World.Kind.GLOBE, girth = 0.34, tip = KEEPSAKE, is_keepsake = true,
	},
	World.Item.STOVE: {
		name = "stove", about = "With a kettle on top. Tea for everyone!",
		becomes = World.Kind.STOVE, girth = 0.38, tip = KEEPSAKE, is_keepsake = true,
	},
}

# One of these for each of the above, with only the items that have it: Items.cost[item], or item in Items.cost.
static var name := _all_with("name")
static var about := _all_with("about")
static var tint := _all_with("tint")
static var tool := _all_with("tool")
static var seconds := _all_with("seconds")
static var past := _all_with("past")
static var cost := _all_with("cost")
static var batch := _all_with("batch")
static var becomes := _all_with("becomes")
static var girth := _all_with("girth")
static var tip := _all_with("tip")
static var does := _all_with("does")
static var wish := _all_with("wish")
static var story := _all_with("story")
static var floors := _all_with("is_floor").keys()
static var keepsakes := _all_with("is_keepsake").keys()
static var materials := tool.keys()  # what you gather; the rest is made or found


## Whether more than one fits in a slot: that goes for what you gather, what you make several of at once, and what is small.
static func stacks(item: int) -> bool:
	return item in tool or item in batch or ALL[item].has("is_small")


static func _all_with(what: String) -> Dictionary:
	var found := {}
	for item: int in ALL:
		if ALL[item].has(what):
			found[item] = ALL[item][what]
	return found
