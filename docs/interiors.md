# Interiors

Last updated: 2026-12-07. The rooms the hero can walk into: two per area, eight in the game ([content budget](design.md#content-budget)). Every other building is seen through its windows.

**How we get there:** the first room of each kind is laid out by hand from reusable parts. The rules below are written down from it. Once a second room has tested them (Lyle's, after the laundrette), they can become a generator, and maybe fill the other shop windows too. Until then, nothing here is generated.

## The parts

- **`Building.interior`**: the shop door stands open, 1.4 m wide (`OPEN_DOOR_W`), and the shop windows lose their painted backdrop, so the room shows through.
- **`Room`** (`scripts/art/room.gd`): a child of the building at its origin. It fills the shopfront's width and `depth` meters back, with a checked floor, a dado and skirting, and walls that face inward only.
- **`Fitting`** (`scripts/art/fitting.gd`): one piece from `RoomKit` (`scripts/art/room_kit.gd`), placed by hand under the room. Its node name is its anchor name. Its `label` is its painted text (a machine's number, a sign's words), drawn in the sign font's small print (7 texels, about 15 cm).
- **Cutaway:** while the hero is inside the room (or in its doorway), `Room` sets `Building.cut_away`. That hides the building's outside: walls, upper floors and roof. Collision stays. It also cuts away any other building in the area that stands in front of the room on screen, on every camera turn. The room's walls face inward, so the camera looks over the near ones into the room, like a doll's house.
- **Indoor situations:** `SituationSpot.room`. The opening starts only once the hero is inside, so it can't start through a wall, and walking out is leaving.

## What a real laundrette has

The laundrette was laid out a second time from real British laundrettes. These are what make one read as a laundrette and not just a room with machines in it:

- **Commercial machines in banks, each with a big number.** The numbers are how people talk about them ("number four's broken"). Washers are about 0.7 m wide and 1.2 m tall, with a control panel and coin slot on top. Dryers are built into a wall: big drums, two high, stainless, with a panel above up to the ceiling.
- **Somewhere to wait:** a bench facing the washers, and plastic seats on a beam along the window, with their backs to the street.
- **A folding island** in the middle, and wheeled laundry trolleys with a hanging rail.
- **The attendant's corner:** a counter with a bell and a ticket book, and shelves of service washes (tied bags with tickets) behind it.
- **Paying:** a powder vending machine and a change machine by the door.
- **Signs:** prices over the machines ("WASH £4.50", "DRY 20P"), the rules ("DO NOT OVERLOAD"), the hours ("LAST WASH 1AM"). Also a clock, a notice board of cards for local services, a bin, and a pot plant that has been there for twenty years.
- **Strip lights** in rows, cold, and a vinyl floor.

## Rules from the laundrette

**Room**
- Height 3 m (the shop's ceiling, below the 3.5 m fascia). There's no ceiling mesh: the camera looks down into the room.
- The front wall is 0.45 m thick (the door's reveal). The floor starts behind it.
- Floor: a 0.5 m check of two light tokens (`render-cream`, `render-grey`). Walls: a `paint-green` dado to 1.1 m, with `render-cream` above it, a `wood` skirting and a `render-cream` rail.

**Fittings**
- Origin on the floor at the middle of the back edge, with the front (+Z) facing into the room. Small things (a radio) stand on something: their origin is that thing's top (a counter's top is at 0.97 m).
- Keep every part 2 texels (about 4 cm) or more, so it survives 48 texels a meter.
- **Put the showpiece on the back and left walls.** On the camera's usual turn (45°), those two walls face the camera. Fittings on the right wall show their backs until the player turns the camera. The laundrette has its washers on the back wall, its dryer wall and soap machine on the left, and only the notice board, the clock and a trolley on the right.
- Washers in a bank along the back wall, 0.72 m apart. A 7 m shop holds six, with room for the attendant's corner beside them. Dryer bays are 0.8 m wide and touch, so four read as one wall.
- Seating faces what people watch: the bench faces the washers, with a 1 m walkway in front of their doors, and the attendant's chair faces the window. That way someone sitting is seen from the street.
- Number the machines left to right, washers first, then the dryer drums from the bottom up.
- Signs sit above anything tall, at eye height or over the machines (1.4 to 2.1 m). Keep them to a few words: small print is 6 texels a letter, so "DO NOT OVERLOAD" is 1.9 m wide.
- Lights hang from the ceiling at 3 m: a tube every 1.8 m along the room's middle. Cold light (`screen-cold`, energy 0.55, range 4.5) for a working room. Brighter lights wash the upper walls out into white pools.
- **Turning a fitting in a scene file:** Godot writes a `Transform3D` row by row. Facing +X (the left wall's fittings) is `Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, …)`, and facing -X is `Transform3D(0, 0, -1, 0, 1, 0, 1, 0, 0, …)`. `tests/scenes/laundrette_room.tscn` fails if a fitting stands outside its room.

**From the street**
- Street trees keep clear of an enterable shop's windows (`Street._window_spans`). The clear stretch is the shopfront widened on each side by the tree's distance from the shopfront plus its crown (about 3.8 m), since a camera turned 45° sees a pavement tree that far to one side of the window behind it. A tree in the way moves to the nearest clear spot between the same two lamps, or is left out.

**Walking**
- The navmesh is baked on a 0.1 m grid, with a 0.4 m agent radius (the hero's own). A 1 m door doesn't get through on the old 0.25 m grid; the 1.4 m door is wide enough on the new one.
- Leave a 1 m walkway between rows of fittings and from the door to the middle of the room.

**Anchors**
- Name a fitting that a story uses for what it is in the story: `Machine4`, `Bench` (with a `Seat` marker in the `seats` group), `Radio`, `AttendantChair`. Spots and story data refer to these names. Rename them only together with the story.
- Fittings no story uses get plain numbered names (`Dryers2`, `Tube1`).

## Not yet

- **Glass:** the shop windows are open holes. They need a pane that reflects a little.
- **Lyle's**, the area's second interior. It tests whether these rules hold for a bakery, or were laundrette-specific.
- **A generator**, once two rooms agree on the rules.
