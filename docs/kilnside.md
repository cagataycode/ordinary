# Kilnside (draft layout)

Last updated: 2026-12-06. Goes with [city.md](city.md) and [design.md](design.md). Names are placeholders.

![Kilnside plan](kilnside-map.svg)

Kilnside is the first neighborhood: an island of terraces cut off by the railway, the ring road, the river and the canal. This page fixes its streets, areas and plots, so it can be built from a plan instead of placed by hand.

## Size and pace

- **360 m west to east, 280 m north to south.** On the city map it's about 0.9 km across. The playable version is compressed so every street is worth walking.
- The hero currently moves at **4 m/s**. At that speed:

| Walk | Distance | Time |
|---|---|---|
| Hero's home to Kiln Square | 150 m | 40 s |
| West edge to east edge along Kiln Road | 360 m | 90 s |
| Station to the canal basin (the longest trip) | 500 m | about 2 min |

At 2 real minutes per in-game hour ([days and time](design.md#days-and-time)), the 90-second walk across the neighborhood costs 45 in-game minutes, about a tenth of a weekday's free time: enough that where you go matters, not so much that walking becomes the game. If walking slows to a stroll (about 2.5 m/s, which may suit the mood better), every time grows by about 60%. The animation clips fit a walk near 0.9 m/s and a jog near 2.4 m/s; at 4 m/s the jog plays 65% fast (see [plan.md](plan.md#phase-1-look-spike)).

## Edges and exits

The edges are physical, so there are no invisible walls. Each exit can be seen but is closed to the hero, who simply doesn't go that way today. The routine in the time-lapse opening is where the hero uses them.

| Edge | What it is | Exit |
|---|---|---|
| North | Railway embankment with brick arches | Kilnside Halt (trains); the towpath tunnel under the line |
| East | The ring road, raised on a concrete wall | The underpass at the end of Kiln Road; the footbridge from the civic area |
| South | The river Wend, behind an embankment wall | None. You look across the water to the gasholder and Over Wend. |
| West | The Kiln Cut canal | The canal bridge at the west end of Kiln Road |

## Streets

| Street | Runs | Length | Kind |
|---|---|---|---|
| **Kiln Road** | West to east, from the canal bridge to the underpass | 360 m | Main road. Two lanes and 4 m pavements, like the street block. |
| **Station Road** | North from Kiln Road to the station | 110 m | Main road |
| **Civic Street** | South from Kiln Road, curving east to the footbridge | 120 m | Main road. The curved street already built. |
| Chapel Street | South from Kiln Road to the embankment | 120 m | Side street, narrower |
| Cross Lane | North from Kiln Road to Arches Lane | 115 m | Side street, the terraces' spine |
| Clay Street, Pottery Row | West to east through the terraces | 290 m, 190 m | Terrace streets |
| Arches Lane | Along the railway arches | 260 m | Service lane, no pavements |
| Ginnels | Behind the terraces | 3 × 185 m | Footpaths, 2 m wide |
| Towpath, Basin Walk, Embankment Walk | Along the canal, the basin and the river | 230 m, 110 m, 360 m | Footpaths |

**Junctions:** a crossroads where Station Road, Civic Street and Kiln Road meet; T junctions at Cross Lane, Chapel Street and the terrace streets.

## Areas

Kilnside has **four areas**, the units of warmth, with 4 required stories each (see [design.md](design.md#content-budget)). Each area covers two neighboring parts of the map:

| Area | Parts | Where |
|---|---|---|
| **Terraces & Backstreets** | Terraces, Backstreets | The homes and the railway arches behind them, north-west |
| **Shopping Street & Transit Hub** | Shopping street, Transit hub | Kiln Road and Station Road up to the Halt. The vertical slice. |
| **Kiln Square & Civic** | Kiln Square, Civic | The square and the civic buildings on Civic Street |
| **School & Waterfront** | School & church, Waterfront | Chapel Street down to the basin and the river |

Each part keeps its own look, sound and landmarks, so players still know where they are. Both parts of an area share its warmth, the number behind the ending. The color on the street comes from the places of the people the hero has reached ([design.md](design.md#area-warmth)).

| Part | What's there | Its look and sound | Where its stories are |
|---|---|---|---|
| **Terraces** (residential) | Kiln-worker terraces on Clay Street and Pottery Row, the corner pub, the hero's house | Red brick, net curtains, televisions through walls | Edna's doorstep on Clay Street; Dev's house on Pottery Row, curtains never open; the wall the boy plays ball against (optional) |
| **Backstreets** | Arches Lane, the garages under the railway, the ginnels | Dark brick, dripping arches, trains overhead | The arch where Kez sleeps; the ginnels Leon rides and tags |
| **Transit hub** | Kilnside Halt, the forecourt, bus stops by the underpass, taxi office, kebab shop | Announcements, buses idling, a station clock | Nadia's taxi office; the Halt at the last train (optional) |
| **Shopping street** | Kiln Road between Cross Lane and Station Road | Shop signs, the laundrette's neon | Winston's laundrette; Fiona's shutter; outside the bookmaker, Gary |
| **Kiln Square** (public space) | A paved square round the old kiln chimney, flats over shops on its south side | Open, echoing; pigeons | The edge by the chimney where Iris plays; Pete's bench; the bench where Malcolm makes his six o'clock call |
| **Civic** | Library, health centre, police office, job club, the footbridge | Concrete, strip lights, queues | Ruth's library, and the woman who returns the same book (optional); the job club |
| **School & church** | Primary school and playground, the church and its hall | Bells, the school run | Priya's lit classroom and the car park; Hamid's boiler house step; the waste ground behind the hall |
| **Waterfront** | The canal basin with a café and moored narrowboats, the river embankment | Water, wind, gulls | Callum's narrowboat and the towpath; Sofia's café terrace; the trolley in the canal (optional) |

The hero's home is on **Pottery Row**: 40 seconds from the square, a minute from the shops, two minutes from the river. Every day starts and ends there.

## The city layer

How the ideas in [City design](design.md#city-design) sit on this map.

**Built on the kiln.** The kiln was Kilnside's shared work: the terraces were built for its workers, the canal brought its coal and the basin shipped its pots. Since it closed, people work elsewhere and leave by train, and the chimney stands cold in the middle of the square, with the council planning to pull it down. The neighborhood is named for heat, and its center is cold.

**The seam.** Kilnside has two halves:
- **The red-brick west** was built for the kilns: the terraces, the school, the church and the older shops on Kiln Road.
- **The concrete east** came with the ring road: the station buildings, the civic center and the crossroads.

They meet in the band between Cross Lane and Station Road, and Kiln Square sits on the seam. People who live in the west go east only to queue (the health center, the job club). Many who work in the east arrive by train or over the footbridge and leave the same way. At low warmth, background routes stay on their own side; as warmth rises, they cut through Kiln Square.

**Small enough to be one.** 360 m across and 90 seconds to walk: everyone could know everyone. The five exits are seen but closed, and later neighborhoods lie beyond them (see [city.md](city.md)).

**The chord.** Kiln Square is where the whole neighborhood is heard. Every Contributing story, from any area, adds a voice to the music in the square, so it only sounds whole when every area is warm. Iris's Friday evenings are the live version of it.

**The festival route.** It starts on Embankment Walk by the basin, where the pots were shipped, goes up Chapel Street past St Saggar's, and ends at the chimney. At full warmth in Kiln Square, the residents carry lanterns along it and light the chimney as if the kiln were firing again. Kept stories' changes already line it: Callum's lights on the basin and Sofia's terrace lights at the start, Priya's open playground and Hamid's garden on Chapel Street, and Iris's chalk stage and Pete's planted beds at the chimney.

**The cave.** The railway arches. At night, lit trains on the embankment throw moving shadows of their passengers onto the arch walls, so people in the Backstreets see others only as shadows passing overhead. Kez's mural puts drawn faces where the shadows fall.

**The city of pigs.** The waterfront at full warmth: people eating outdoors on Embankment Walk and the café terrace, looking across at Over Wend.

**The shared table.** St Saggar's on Chapel Street, between the school and the square: the food bank in the hall, and behind it the waste ground that becomes Hamid's community garden.

**Businesses that profit from unhappiness.** As an area cools, empty units take a payday lender or pawnbroker sign. As it warms, they go back to To Let, then to something useful. The Lucky Star bookmaker stays at any warmth, because Gary's story needs it.

### Each part, cold and warm

On top of the shared dressing in `scripts/area/area.gd` (lit windows, window boxes, graffiti, working lamps, litter), each part gets a few pieces of its own. Like the shared dressing, they follow the color at their own spot, which spreads from the places of the people the hero has reached ([design.md](design.md#color-spreads-from-peoples-places)).

| Part | What it's for | Cold | Warm |
|---|---|---|---|
| Terraces | Homes | Curtains drawn, ginnels empty, back gates shut | Washing lines across the ginnels, chairs on doorsteps, back gates open |
| Shopping street | The market | Shutters half down; an empty unit taken by a payday lender | Chairs outside shops; people waiting together in the laundrette |
| Transit hub | Arriving and leaving | Everyone walks straight from the train to their door | People linger on the forecourt; someone meets the train |
| Backstreets | Wants that never end | Arches shuttered, one light in Ray's | Arches open as workshops |
| Civic | Looking after the neighborhood | Counters closed, queues outside, "no loitering" signs | Doors propped open; people talk in the queue |
| School & church | Learning, and the shared table | Parents wait apart at the gate, and it's locked straight after pick-up | Parents talk at the gate, kids on the towpath, the hall busy |
| Kiln Square | Where everyone meets | Empty, the chimney fenced off | Stalls, music, the festival |
| Waterfront | Rest, the simple life | Empty benches | People eating outdoors |

### The finger test

One recurring incident in each part, at a fixed spot, following its area's warmth. At warmth 0 passers-by step around it; from about 0.3 someone looks; from about 0.6 someone helps.

| Part | Incident |
|---|---|
| Terraces | A pram stuck at a high kerb on Clay Street |
| Shopping street | Change spilled across the pavement outside the post office |
| Transit hub | Someone trips on the Halt's steps with a suitcase |
| Backstreets | A cyclist's chain comes off on Arches Lane |
| Kiln Square | A dog slips its lead and runs across the square |
| Civic | Someone sits down hard in the queue outside the health center |
| School & church | A child's scooter wheel comes off at the gate at pick-up |
| Waterfront | A hat blows toward the water on Embankment Walk |

### The hero's route

The routine runs from Pottery Row down Cross Lane, along Kiln Road past the square's north side, and up Station Road to the Halt. The terraces, the shopping street and the transit hub are seen every day, and the square in passing. The other parts are off the route, so noticing starts with stepping off it.

Two situations sit on the route itself: Fiona's shutter on Kiln Road in the morning, and Nadia's hatch on Station Road in the evening. Both streets need a pavement on each side, so the hero can pass on the far one without starting the opening, which would cost strain if they walked on ([a cue or an event](design.md#strain)).

**The last morning** (the start of the [ending](design.md#ending)): the route bends at Kiln Road. Instead of turning up Station Road, the hero walks into Kiln Square, where the neighborhood is setting up for the festival. On a weekday the 8:20 train leaves without them, the only one they ever miss. The outro walk follows the festival route.

## Finding your way

The orthographic camera has no horizon. Distant things never appear in the background the way they would with a perspective camera. A 35 m chimney fills the screen when you're beside it and vanishes otherwise. So:

- **Every part needs its own identity close up:** its own wall materials, colors, lighting and ambient sound (see the table above). That is how players will know where they are.
- **Street-name signs** at every junction, readable at 640×360.
- **The skyline from [city.md](city.md) becomes a backdrop.** Draw it as a painted layer, one per camera direction, seen only where the view is open: along the river, across the basin, in Kiln Square and from the station platform. Those open spots then become the places where the player sees the city.
- **The kiln chimney** is Kiln Square's own landmark, and the laundrette's neon is the shopping street's.

## What the stories change on the street

The people and their stories are in [kilnside-stories.md](kilnside-stories.md). They change the layout only slightly, but they add a lot that the generators must be able to show.

**Places the layout gains:**
- Kiln Road north: a bookmaker, a charity shop and a pharmacy, west of the street block. Kiln Road south: a barber, and a post office with a newsagent.
- The Navigation pub at the canal bridge, and The Kilnworkers pub on the corner of Clay Street.
- Station Road: The Fryer and the Kilnside Cars taxi office, across from the halt.
- Arches Lane: Ray's repair arch and the empty arch Kez sleeps in.
- The waste ground behind the church hall, for Hamid's garden.
- Narrowboats in the basin, Callum's among them.

**Buildings that change with a story** (not with warmth):
- Lyle's bakery is the street block's shuttered shop. It opens when Fiona's story is Contributing.
- The laundrette's neon flickers until Winston's story is Contributing, then burns steady.
- The library's late-opening sign, the job club's boarded window and the café's stacked chairs each switch on their story.
- Opening hours set which shopfronts are lit at which time of day, so a shop's lights follow the clock as well as the color at that spot.

**Contribution props**, one per required story. They're new pieces for the generators:

| Kind | Pieces |
|---|---|
| Street furniture | Chairs and a teapot on a doorstep (Edna); market stalls (Gary); a bench and a "free lifts" sign outside the taxi office (Nadia); a book box (Ruth) |
| Lights | A string of lights across Pottery Row (Dev); terrace lights over the water (Sofia); lights on the basin and a mended lock gate (Callum) |
| Surfaces | The arches mural (Kez); hand-painted street-name signs at every junction (Leon) |
| Places | A chalk stage and chairs (Iris); planted beds round the chimney (Pete); a community garden with a greenhouse (Hamid); the school playground's gate propped open, with a "Play here" sign (Priya) |
| Shopfronts | Lyle's open and lit, "pay what you can" until noon (Fiona); the laundrette's steady neon and a "warm space, kettle's on" sign (Winston); the job club's window open as the "Kilnside Office" (Malcolm) |

Each piece is hidden until its story reaches Contributing. It never goes away again, and it sits at the heart of its story's patch of color.

## Building it

The street block built so far is Kiln Road's north side between Cross Lane and Station Road, plus the crossroads. The junction needs its north arm switched on for Station Road. Its curved street is Civic Street.

The next step is a plan file and a builder:

- **The plan** lists every street as a curve with its widths, every junction with its arms, and every plot as a stretch of building line with a building type and a seed.
- **The builder** turns the plan into one scene per area, covering its two parts: Street, Junction and Building nodes under an Area node. Areas stay separate scenes, so each has its own warmth and can be loaded on its own.
- After building, hand-placed story props and characters go on top, and the builder never overwrites them.

Each part is about 100 m across and holds roughly 20–40 building fronts, so an area holds 40–80, which the generators make cheap. What stays expensive is the hand-made part: interiors, story props, characters. The [content budget](design.md#content-budget) allows at most 8 interiors the hero can enter, one room each and two per area; every other building is seen through its windows.

## Open questions

- **Walking speed:** 4 m/s or a slower stroll? It changes every time on this page.
- **One scene or four:** loading the whole neighborhood at once is simplest. 360 × 280 m of low-poly geometry should fit, but needs a performance test before deciding.
- **Building types:** the terraces need house rows, the civic area needs flat-roofed public buildings, the school needs a low wide building with a playground, and the church is a one-off. Which become Building options and which are made by hand?
- **Exits:** is "the hero doesn't go that way today" enough, or does each exit need a small reason (a closed bridge, the underpass at night)?
- **The seam:** is "people who live here, people who pass through" enough to make the concrete east a second half? Or does it need homes of its own, such as new-build flats by the Halt?
