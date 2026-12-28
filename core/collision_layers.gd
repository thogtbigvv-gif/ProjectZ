class_name CollisionLayers
extends RefCounted
## Physics layer bits. Names are mirrored in Project Settings > Layer Names.

const WORLD := 1 << 0          ## Walls, furniture, vehicles.
const PLAYER := 1 << 1
const ZOMBIE := 1 << 2
const INTERACTABLE := 1 << 3
const SIGHT := 1 << 4          ## Anything that blocks vision and muffles sound.
const DOOR := 1 << 5           ## Closed doors; kept out of the navigation bake.
const BREAKABLE := 1 << 6      ## Window glass. Blocks nobody, but blows find it.
const DOWNED := 1 << 7         ## A zombie lying on the ground. One can step over it, and blows find it.
