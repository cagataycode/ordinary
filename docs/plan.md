# Implementation Plan

## Playable chapter · 2026-12-22

`scenes/kilnside.tscn` starts the game. It extends the original street
scene with a connected neighbourhood, a street index, a timed work week,
saved days and a final walk. The 16 three-step stories and four optional
encounters live in `data/stories/`. See [development](development.md)
for the full playthrough and the macOS export.

The chapter uses a compressed 130 × 119 m street plan in
`scripts/kilnside/plan.gd` with a single navigation mesh. Characters walk at
4 m/s and hurry at 5.6 m/s. The laundrette and bakery have walk-in rooms.
The other meetings play on the streets. Some actions use written stage
directions and shared clips. Street sounds and music are synthesized.
Kiln Road's shops, bag, wages, bus, cat and passers-by are played as in
[the bag and money](design.md#the-bag-and-money): `amenities.gd` runs what can
be used, `goods.gd` lists what's for sale and what each resident likes,
`crowd.gd` walks 24 people between doors, and `bus.gd` and `cat.gd` do their
own. `tests/scenes/kiln_road_shops.tscn` plays all of it.
The larger layout in [Kilnside](kilnside.md) and the original production
backlog below describe the design targets.

## Original implementation notes · 2026-12-07

## Strategy

Answer the two riskiest questions before building content:

1. **Look:** can low-poly 3D at 640×360 reach the detail of *CHANGE*?
2. **Core loop:** do players find stories without quest prompts, and do they notice color spreading from the people they've helped?

The other 3 areas and the outro wait until a vertical slice has answered both. New Game+ comes after release ([constraints](design.md#constraints)).

## Decisions to make before Phase 2

All decided except the walking speed, which waits for the slice.

| Question | Decision |
|---|---|
| Movement | **Decided 2026-12-07:** [point and click first](#movement), like *Disco Elysium*; the gamepad steers directly. |
| The "simple action" verbs | **Decided:** the ten in [design.md](design.md#verbs). |
| Day length | **Decided:** [days and time](design.md#days-and-time) in design.md. The slice runs a week, Monday to Sunday. |
| Dialogue tool | **Decided 2026-12-07:** [our own, small](#dialogue-tool), reading the lines already in the story data. Not the Dialogue Manager addon. |
| Test framework | **For now:** a small runner of our own, `tests/run_tests.gd`, so nothing needs downloading. gdUnit4 if it falls short. |
| Slice area | Shopping Street & Transit Hub (shopfronts suit the *CHANGE* look) |
| Walking speed | **Open.** 4 m/s now; a 2.5 m/s stroll may suit the mood ([size and pace](kilnside.md#size-and-pace)). Settle it on the slice, with hurry as the faster of the two. |

### Movement

Changed 2026-12-07: the game plays like *Disco Elysium*, so the mouse comes first. Point and click is the main way to move and act; a gamepad steers directly. Keyboard steering (WASD) is a setting.

How *Disco Elysium* does it (checked 2026-12-07):
- Left-click to walk there, or to walk to a person or thing and interact with it. Double-click, or click and hold, to go faster. Space stops.
- Tab, or the right mouse button, highlights everything you can interact with.
- The number keys pick dialogue options.
- The first release had no gamepad. The Final Cut added one, and reviewers called its mapping the port's weak point. So we design the gamepad as its own scheme from the start instead of copying the mouse.

How our verbs work with the mouse:
- **Walk / hurry:** click the ground; double-click, or hold the button, to hurry. There's no sprint; hurrying only saves clock time ([verbs](design.md#verbs)).
- **Stop:** Space, or click the hero.
- **Stop and listen:** standing still. After a moment with no order, the hero settles into the listening pose and nearby sound comes up.
- **Talk, use, sit, carry, lend a hand:** click the person or thing. The hero walks there and does whichever fits.
- **Follow:** click someone who's walking and isn't in a situation. The hero keeps pace at a distance until the next order.
- **Wait:** hold the click on the hero (the watch glance). It stops when something happens nearby.
- **Leave:** click anywhere away. Walking out of range of an opening is leaving, however the hero gets there.

Gamepad: the left stick steers relative to the camera; forward stays where it was through a 45° camera turn until the stick is let go. A face button acts on the nearest thing the hero is facing; the right trigger hurries. Both schemes move on the same navmesh, so kerbs and walls work the same way.

**Highlight:** Tab, the right mouse button or a shoulder button, held, outlines everyone the hero can talk to and everything they can use, the same way for all of them ([dialogue](design.md#dialogue)).

### Dialogue tool

Our own, small system, reading the lines that `SituationDef` and `SituationOption` already hold.

Why not the Dialogue Manager addon:
- **There's no branching to manage.** A situation has one choice with four fixed options ([story template](design.md#story-template)). The addon's main strength, scripting branches and conditions, has nothing to do here.
- **The conditions already live in the story rules.** Which options show, whether the trait's approach is open and what each outcome does are worked out by `StoryState` and checked by tests. The addon would need a second copy of that in its own script format.
- **The lines are already in one place.** `StoryDef.problems()` checks them against the template and counts the line budget. Moving them into `.dialogue` files would split them from that check.
- **Its UI would be replaced anyway.** The game wants bubbles above heads in the pixel font and options beside the hero, not the addon's balloon.
- Nothing to download, update or keep in step with Godot.

What to build:
- **`Conversation`** (`scripts/story/`): plays a situation from its opening for the tone, then at most one of the [traits' voices](design.md#the-traits-voices), then shows the options `StoryState` allows, plays the chosen option's lines, and returns the option. It holds the Clock while it runs and releases it with the situation's set length. Lines in brackets are stage directions: not shown, and passed on as a signal for animation.
- **`SpeechBubble`** (`scenes/ui/`): over the speaker's head, in the pixel font, up to three lines of about 28 characters. A longer line becomes two bubbles. Advanced by the action button, or automatically when the setting is on.
- **`ChoiceList`** (`scenes/ui/`): up to three options beside the hero, with "…" always last. Picked with up and down and the action button, the d-pad, or a click. The two spoken options swap places from one situation to the next.
- **`VoiceLine`** (`scenes/ui/`): a trait's line beside the hero, starting with its name. Not a bubble.
- **Data:** `SituationDef` gains one optional voice line per trait (all three openings share them), and `problems()` checks the budget of 3.
- Walking out of range while the options are up is the Leave option.
- Translation: lines stay plain strings, so Godot's own `tr()` and PO files can take them later without a change of format.

## Phase 0: Housekeeping

- [ ] First commit, as a baseline. Waiting for a weekday: no commits on weekends.
- [x] Update `project.godot`'s description. The game is called "Ordinary".
- [ ] Folder layout, used as new files are added (existing files stay where they are):
  ```
  scenes/   areas/  characters/  props/  ui/
  scripts/  systems/ (autoloads)  story/  area/  ui/  debug/
  data/     stories/  areas/
  tools/
  tests/
  ```
- [x] Screenshot tool, `tools/capture.gd`. It runs the game, saves 1280×720 PNGs at every zoom level and two rotations, at a list of amounts of color everywhere, or with patches of color ("x,z,radius"):
  ```
  godot --path . -s res://tools/capture.gd -- --out <folder> [--color 0,0.5,1] [--spread "1.5,1.5,6;10.5,1.5,20"]
  ```

## Phase 1: Look spike

Goal: one street block that holds up next to *CHANGE*.

- [x] Generated buildings and streets (`scripts/art/`). Areas are assembled from nodes with settings, built in the editor and in game; nothing is modeled by hand:
  - `Building`: width, depth, floors, wall textures, ground floor (houses, shop, shuttered, plain), shop sign text and colors, awning, roof (pitched or flat), chimneys. Windows are lit by a fixed random rank against `lit_fraction`, so raising it lights more windows without reshuffling (the hook for area warmth).
  - `Street`: a straight street from pavement and lane settings. Lamps every `lamp_spacing`, bins and trees between them, an optional bus stop, road markings, puddles, litter by density, a garden wall across the road, ground behind the buildings.
  - `Prop`: one piece of street furniture placed by hand (bench, bollard, A-board, shelter, tree, bin, lamp).
  - Shared code: `MeshKit` (meshes by material, world-space UVs), `KitMaterials` (toon materials by name: `<token>`, `t_<texture>`, `e_<texture>`), `Palette`, `SignPainter` (signs from text), `PropKit`.
  - Textures stay scripted: `python3 tools/art/make_textures.py` paints them into `assets/textures/street/`. Their imports must keep `detect_3d/compress_to=0`, or Godot switches them to lossy VRAM compression.
  - Blender is for hand-made props and characters only. `tools/art/kit_import.gd` is the import script for those: same material names, `Light_<kind>` empties become lights, `-col` objects get collision.
- [x] One street block (`scenes/areas/shopping_street/street_block.tscn`, the main scene's level), built from those nodes: a brick terrace, a mini market, a laundrette with the block's one neon sign, a shuttered shop, three lamps, a bench, bins, bollards, a bus shelter, trees, litter, a back alley. The navmesh bakes from the generated collision.
- [x] Warmth-driven dressing. An `Area` node (`scripts/area/area.gd`) holds its warmth, sets the screen's grade when it's the current area, and dresses every `Building` and `Street` under it from a table of values at cold, start and full warmth: lit windows (12% / 25% / 50%), flower boxes (0 / 5% / 40% of front windows), graffiti (all / half / none of the tag spots), working lamps (50% / 80% / 100%) and litter (7 / 3 / 0.5 per 10m). Every piece has a fixed rank, so warming only adds or removes pieces and never reshuffles them. Render: `docs/renders/street-block-warmth.png`.
  - Changed for the [spreading color](design.md#color-spreads-from-peoples-places): each window, flower box, tag, lamp and piece of litter now follows the color at its own spot (`dress_at` on `Building` and `Street`, set by `Area`), from the start values to the full ones. The cold end is gone, since the street never gets colder than the start. Litter is drawn from fixed candidates, each with a spot and a rank.
- [x] Curved streets and junctions: a Street is a Path3D whose curve is its building line (straight along +X when it has no curve). A Junction is a square of road with arms on any of its four sides, rounded kerbs where two arms meet, zebra crossings with dropped kerbs and tactile paving at both ends, and a yard per corner that can be switched off. Streets attach at `Junction.anchor(side)` with matching pavement and lane widths. The street block now has a T junction, a short east street and a 55° bend; the navmesh joins them all.
- [ ] Next for the generators: buildings that follow a curved street; corner buildings; per-area texture variants; contribution props (a story's lasting change, e.g. a repaired lamp or a shop open late), set by the story system rather than by warmth.
- [ ] Night lighting: lamp pools and lit windows work. Still to check: glow, and the toon bands with overlapping lights. The night was too dark for warmth to read, so ambient is now 0.9 (token said 0.55) and the moon 0.4 (token said 0.25); the design system tokens need the same change.
- [ ] Look pass: shop interiors still read too bright and flat; buildings hide the hero when the camera turns (needs a cutaway or fade).
- [ ] Rain or snow particles at pixel scale.
- [ ] One rigged character at about 72 px tall: walk, idle, and two postures (slumped and open). Built; still to test on people. Renders: `docs/renders/character-postures.png` (the hero slumped, neutral and open, then the older adult the same three ways) and `character-postures-profile.png` (the same from the side), from `scenes/tests/posture_lineup.tscn`.
  - Body: our own low-poly bodies, built by script (`tools/art/make_body.py`, about 7,200 to 9,200 triangles), each garment a flat palette token. A garment is one smooth solid, so a sleeve runs into the shoulder and a knee bends without a seam. The first try, a library mannequin (13,744 triangles, sculpted, one colour), read as too detailed at 70 px: every muscle catches a band edge and a crease highlight. The second, 888 triangles of separate blocks, read as crude once the game went to 1440p: no hair shape, no face, gaps at the joints. Now smooth surfaces keep the shading calm, and hair, face and clothes carry the detail. Bodies get two light bands and no grain (`KitMaterials`, body materials).
  - Residents: each of the 20 has their own body, with the skin, hair, coat and details (glasses, beard, cap, apron) of their portrait (`scripts/ui/portrait.gd`, `CAST`). `tests/test_bodies.gd` fails when a body's skin or coat no longer matches. Passers-by share nine more bodies and the hero has one, so 30 in all.
  - Body types (all 4: adult, older adult, teen, child; renders `docs/renders/body-types.png` and `body-types-profile.png`, from `scenes/tests/body_lineup.tscn`). A body type is a set of changes to the adult figure in the `BODIES` table of `tools/art/body_rig.py`: leg length, torso length (the arms follow it), head size, width, and for the older adult narrower shoulders, a fuller waist and a rounded upper back. The garments are built once on the adult and warped to the body by their bone weights, and the joints move with them, so every outfit fits every body. Older adult 1.62 m, teen 1.61 m with long legs and a slim build, child 1.32 m with shorter legs and a big head for the body. The walk's stride holds at about 1.01 hip heights per second on all of them, so feet stay planted at any size.
  - Builds: thin, heavy, broad, tall and short, in the same file's `BUILDS` table. They combine with any body type and with each other (a tall thin adult, a heavy older adult). A look's `soft` adds narrower shoulders and jaw, a waist and a bust. Heavy bodies also carry their arms out at runtime (`CharacterModel.arms_out`, 6 or 7 degrees), or the clips put the arms through the belly. Renders: `docs/renders/body-builds.png` and `body-builds-profile.png` (the hero, thin, heavy, broad, tall and thin, short, heavy older adult), from `scenes/tests/build_lineup.tscn`. Known limit: a skirt bunches up when its wearer sits, so nobody who sits wears one yet.
  - Mobility aids (the wheelchair is built; the rest are a decision, since the content list is closed). What each needs beyond a body:
    - Walking stick: a stick prop in the hand and a stick walk, authored with the script's own pose solver (the hand reaches the ground at each step). The cheapest, and common among older residents.
    - Rollator (a walker): a prop pushed ahead and a lower-arms layer on the walk.
    - White cane: a long cane prop and a sweeping-arm layer on the walk.
    - Mobility scooter: a vehicle prop and the library's seated and driving clips; no new animation.
    - Wheelchair: a chair prop, the library's seated clip, a new wheel-push clip, and dropped kerbs at crossings in the street and junction generators (every kerb is a 15 cm step now).
      - Built. `scenes/characters/wheelchair.tscn` (`Wheelchair`, `scripts/characters/wheelchair.gd`) seats any character scene as its `rider`, the older adult by default.
      - The chair is Kenney's, converted by `tools/art/kenney_aid.py` (`assets/props/wheelchair/`): 656 triangles, 0.65 m wide, seat 0.44 m up, 0.6 m wheels. It has palette materials and separate wheels and casters, and its push handles are shortened so at game scale they don't read as raised arms.
      - The rider plays the seated idle with their hips on the chair's `Seat` marker. Two-bone IK (`TwoBoneIK3D`, new in Godot 4.6) puts the hands on the rims, so no new clip was needed.
      - Each wheel turns by the ground its hub covers, so nothing slides whatever moves the chair, and a turn on the spot turns the wheels opposite ways. While a wheel turns, its hand grips the rim from 40° behind the top to 45° in front, then lets go and comes back over the top in 0.3 s. Going backwards it pulls the other way. Half a second after stopping, the hands go back to the lap. Wheels and hands move in steps at the rider's 12 fps.
      - Dropped kerbs: crossings are only at junctions, so they are all in `Junction`.
        - At both ends of each zebra, the kerb comes down to 1 cm above the road across the crossing's width, with 0.4 m sloped sides.
        - The pavement ramps down to it over 1.2 m straight back from the kerb (about 1 in 9), less on a tight corner. The rest of the corner stays flat.
        - Red tactile paving covers the first 0.8 m of the ramp. Where a crossing meets a rounded corner, it follows the curve.
        - The same change fixed the corners' kerb tops and faces, which had been wound backwards since the junction was built, so the renderer culled them.
        - Renders: `docs/renders/dropped-kerbs.png` (the T junction at night, a chair crossing), `dropped-kerbs-detail.png` (a lone junction in daylight, a straight and a rounded corner) and `wheelchair-crossing.gif`.
      - Tests: `scenes/tests/wheelchair_test.tscn` (one parked, one pushing along the pavement, one standing for scale) and `crossing_test.tscn` (over the junction's east crossing, down one dropped kerb and up the other; the chair follows the ground). Renders: `docs/renders/wheelchair.png` and `wheelchair-push.gif`.
      - Open:
        - No NPC drives one yet. `move()` and `idle()` exist only so callers can drive either kind of body.
        - The player can't use one.
        - The navmesh still lets walkers step any kerb (0.2 m climb). Wheelchair users will need their own navmesh with about a 2 cm climb, so their paths cross only at the dropped kerbs.
    - Crutches: two props and a swing-through walk, all new animation; the most work.
    - Found on the web:
      - Downloaded: Kenney's Mini Characters 2.0 (CC0, https://opengameart.org/content/mini-character-1), unpacked in `art/library/kenney-mini-characters/` as GLB, FBX and OBJ.
        - Aids: a manual wheelchair (656 triangles), a deluxe one (696), two power chairs (880 and 1,040), a walking stick (80), a white cane and a low-vision cane (64 each) and a forearm crutch (144).
        - Each aid is one mesh coloured from a shared texture (`colormap.png`), so it needs its faces split into palette-token materials before `KitMaterials` can colour it. The wheels are part of that mesh: turning them needs them split off too.
        - They are made for small figures, about a third of real size. At real size (chair 0.65 m wide, 1.06 m long and 0.9 m to the handles; stick 0.9 m; white cane 1.25 m; crutch 1 m) the chair fits the hero seated, and everything still reads at game scale. Render: `docs/renders/mobility-aids-scale.png` (detail: `mobility-aids-scale-detail.png`). These are flat Blender renders, not the game's shader.
        - The clips don't carry over. The figures have a six-bone rig (root, legs, torso, arms, head) with no elbows, knees or spine, so their seven wheelchair clips can't map to the humanoid profile.
      - Poly Pizza (Poly by Google, CC-BY 3.0, needs a credits line): a walking stick (476 triangles), forearm crutches (1,136) and two wheelchairs (17k and 28k triangles, too dense next to our bodies).
      - Sketchfab (CC-BY, needs the user's login): a rollator (3.8k faces), a walking frame (5.3k), a mobility scooter (10k) and a wheelchair (8.4k).
      - No free humanoid clip for a wheel push, a cane walk or a crutch walk turned up. Ailive's Injury Animation Pack (crutch limps; FBX on UE5's Manny) is paid on Fab, and Mixamo needs an Adobe login to check. Our libraries already have a seated idle, sitting down and getting up, a push and a carrying walk, so the wheelchair can be the seated idle plus an arm-push layer, like `Posture`.
  - Clips: shared from Quaternius's Universal Animation Libraries 1 and 2 (CC0, 85 clips, merged by `CharacterModel.clip_sources`). The first has idle, talk, walk, jog, sit, push, pick up, interact and kneel. The second adds carrying, folded arms, leaning on a rail, drinking, phoning, nodding and shaking the head, getting up from lying, watering and planting, and holding a lantern (render: `docs/renders/character-clips.png`, from `scenes/tests/clip_lineup.tscn`). Still missing: standing while carrying, a wave, the listening pose, the watch glance, and lend a hand. Every body is mapped to Godot's humanoid profile with the silhouette fix on (`tools/art/library_import.gd`), so one clip set drives any body. The scripted rig has the profile's bones one for one (a missing upper chest bent the arms wrong).
  - `CharacterModel` (`scripts/characters/`) plays clips by role, matches the walk and jog rate to ground speed so feet don't slide, and steps animation at 12 fps like drawn frames. `Posture`, a `SkeletonModifier3D`, bends spine, neck, head and shoulders on top of any clip, from -1 (open) to 1 (slumped), so a slumped resident also walks and sits slumped. It also carries an older body's stoop (`stoop`, 0 to 1): upper back rounded, head forward, chin up. A stoop has to be a layer, because animation overrides any bend in the skeleton's rest pose. It keeps the gaze level, so age doesn't read as slumped, and the two add up.
  - Per character from here: a look in `LOOKS` (`tools/art/make_body.py`: body, hair, face, garments and colours), one command to build it, an import setting with its bone map, and a scene with the clip sources and, for older adults, the stoop. Every body reuses every clip. Folded arms, a phone at the ear and hands on a lap are placed on each body by `Posture.rest_on`, since the clips were made for one body; `front` in the scene says how far the torso reaches forward. `CharacterModel.feet_in` moves the feet under the hips while someone stands, because the shared idle clip stands with them wide apart.
  - Measured on every body: the walk clip's planted foot moves 1.03 hip heights per second (0.93 m/s on the hero), the jog's 6.2 (5.6 m/s, a long run). So a jog keeps its step rate and shortens the stride to the speed (`Posture.stride`), which keeps the planted foot within about 6% of the ground's speed; see the walking speed in [kilnside.md](kilnside.md#size-and-pace).
  - Open: night contrast (a navy coat on night pavement reads dark; lighter or warmer garment tokens, or a rim light, would help); faces at this size; whether people can tell slumped from open.
- [x] Warmth prototype: a global shader value drove saturation and a cold or warm tint in the post-process (`shaders/pixel_outline.gdshader`), one value for the whole screen.
- [x] Color per spot, for the [spreading color](design.md#color-spreads-from-peoples-places). The post-process works out each pixel's spot of ground from the depth buffer and reads the color map there (shader globals `color_map`, `color_map_rect`). The map's edge band is dithered in cells of 2 screen pixels. Named residents mark their pixels instead (toon.gdshader's `person_code`, carried in the roughness buffer, which Godot 4.6 stores as written) and get their own grade. Render: `docs/renders/spreading-color.png` (grey; a Trusting patch at the laundrette; Accepting, with a stand-in resident at ease and one at full strain; Contributing).
  - Open: at night the step from grey to full color is quiet. Tune the start and full saturation, and the tint, on the slice.

**Done when:**
- A screenshot holds up beside *CHANGE*.
- People who don't know which is which can tell the slumped posture from the open one.
- It runs at 60 fps on the target hardware.

## Phase 2: Core systems

Data-driven and unit-tested, without real content yet.

- [x] **Clock** (autoload), following [days and time](design.md#days-and-time): 2 real minutes per in-game hour; stopped while people talk, then jumped forward by the situation's set length; fast-forward while waiting; day and weekday counter starting on a Monday; sleeping (or 3 a.m.) ends the day; hooks for day/night lighting, the hourly bell and shop hours.
  - `scripts/systems/clock.gd` (autoload `Clock`): `hold(reason)` and `release(reason)` stop and start it (talk, menus); `advance(minutes)` jumps it; `waiting` runs it 20 times faster; `sleep()` ends the day. Signals: `minute_passed` (light, shop hours), `hour_struck` (the bell; once after a jump), `jumped` (the watch glance), `day_ended` then `day_started`.
  - `scripts/systems/game_time.gd` (`GameTime`): the time arithmetic and the hero's fixed times (wake, the train, work). A game day's minutes run past 1440 into the small hours, so a night belongs to the day before it: 1:30 on Saturday night is Saturday's 1530.
- [x] **Hero routine**: wake at 6:00 and a skippable routine to 6:30; the 8:20 train, which the hero always catches (closing any open situation as a walk-away); 9 to 5 as a time-lapse; back at 17:30. At weekends, a lie-in until nine. The watch glance when waiting and after a situation.
  - Built: `HeroRoutine` (`scripts/systems/`, in `main.tscn`) and the routine rules in `GameTime` (`hero_phase`, `train_due`, `checks_watch`, `can_sleep`, tested). The hero wakes at their front door; on weekdays the routine runs fast to 6:30 behind a card with the weekday's name, and a click or key skips it. At 8:20 (or on any jump past it) the hero catches the train wherever they are: a running situation ends as a walk-away (`SituationSpot.abandon`), work is a 2.5 s card, and they step off at the Halt at 17:30. They glance at their watch every 5 minutes from 8:00, when waiting starts, and after the clock jumps. Clicking the front door walks them home; from 18:00 they go in and sleep. At 3:00 the Clock sends them to bed.
  - Decided while building: sleep only from 18:00, so a day can't be slept away.
  - Stand-ins: the home is a terrace door in the street block and the Halt a Place marker by the junction (`home` and `halt`), until Pottery Row and Station Road are built; the routine and work are a fade with a line of text, until the opening time-lapse; the watch glance shows the time over the hero's head, until a glance clip exists.
  - Still to do: day and night lighting following the clock (every hour is night now), and the routine changing (design.md#opening-and-play).
- [x] **Story data**, following the [story template](design.md#story-template): a `StoryDef` resource with an id, home area, required flag, lean trait, routine (weekday and weekend), cue, three situations and a contribution scene. Each situation has a place, a time window, a set length, warm, cool and strained openings, the four options (be there, the trait's approach, the wrong answer, leave) and an `is_space` flag. The contribution scene names its prop, its chord part and its outro color piece.
  - Resources in `scripts/story/`: `StoryDef`, `SituationDef`, `SituationOption` (kind and outcome), `ContributionDef`, `StoryCue`, `RoutineEntry` and `TimeWindow` (days of the week and times as on a clock, "18:00" to "2:00"). A situation can have more than one window (Gary's step 3 has a weekday one and a Saturday one).
  - Outcomes are set per option rather than worked out from the kind, because a space situation's leave can resolve (Fiona's step 2) or strain (Winston's step 1).
  - `StoryDef.problems()` checks a story against the template: three situations, one of each option with the outcome the template allows, the right wrong answer for each step, strained openings, a space situation, a window in the hero's free time, and a contribution that leaves a prop, a chord part and an outro piece. A test runs it on every file in `data/stories/`. Lines are plain text for now ("speaker: line", or a stage direction in brackets) until the dialogue task settles the format.
- [x] **Story rules**, plain GDScript with tests:
  - A story moves at most one state per day.
  - The next situation appears the following day.
  - Strain goes up by 1 when the hero engages and leaves, or pushes in a space situation.
  - Resolving a situation clears strain.
  - Contributing is permanent.
  - A story's warmth is its state minus its strain.

  Built as `StoryState` (one story) and `StoryBook` (all of them, and area warmth) in `scripts/story/`, with the `Stories` autoload, which loads `data/stories/` and settles every story when the Clock ends the day. How the rules work out:
  - A situation plays once a day, whatever the hero chooses. Walked away from, it comes back the next day in its strained opening, not the same evening.
  - The outcome waits for the night: the step, the strain and the warmth change when the hero sleeps, so they all show the next morning.
  - The outcome is the one the chosen option has in the story data, so pushing in a space situation strains when the data says so (the rescue), and leaving can resolve one.
  - Strain stops at 2 and closes the trait's approach; a cool answer doesn't. Warmth runs from −2 to 3 per story.
- [ ] **Hero movement**, following [movement](#movement): click to walk, act, follow or wait, double-click to hurry, Space to stop, standing still into listening; gamepad steering with the held forward through camera turns.
  - Built (`scripts/player.gd`, `scripts/main.gd`): click to walk, double-click to hurry (×1.4), click a resident to walk up to them, click a seat (a node in the `seats` group, +Z the way a sitter faces) to sit, press and hold on the hero to wait, Space to stop.
  - The head turn: within 4.5 m of someone they can talk to (`Player.look_radius`, a little beyond a situation's 3 m start), the hero turns their head toward the nearest one, up to 70°, eased (`HeadTurn`, a skeleton modifier after `Posture`; tested by `tests/scenes/hero_looks.tscn`). Everyone in the `residents` group counts alike, whether or not a situation is open.
  - Still to do: follow, the listening pose (no clip yet), and the gamepad.
- [ ] **Hero verbs** ([design.md](design.md#verbs)): follow at a distance; stop and listen, where standing still brings up nearby sound; wait, which stops when something happens nearby; carry one thing; lend a hand as a paired animation.
- [ ] **Situations in the world**: a trigger zone, a cue (animation, sound and caption), and detection of engaging, resolving and walking away. The opening starts when the hero comes within a few meters and is aimed at them (the person looks up, the hero turns their head); walking on after that is the Leave option. A cue seen from farther away costs nothing ([a cue or an event](design.md#strain)).
  - Built: `SituationSpot` (`scripts/story/`), placed by the resident. It shows them while their routine has them at the story's place, stops waiting when its situation opens within 15 m, starts the opening when the hero comes within 3 m, counts walking 7 m away as leaving (their reply plays out behind the hero), plays the chosen act (sit walks the hero to the spot's seat), and jumps the clock by the situation's length. The street block has Winston (the older adult) in the laundrette doorway, his spot and a seat on the bench.
  - Walked up to (a click) when nothing is open, outside the window or already played that day, the resident turns to the hero, nods (UAL2's `Yes` clip, via `CharacterModel.gesture`) and turns back; no words. Tested by `tests/scenes/winston_nods.tscn`.
  - The cue, for every story alike: each `SituationSpot` makes a `CuePlayer` (`scripts/story/`) that plays its story's `StoryCue` while the spot is waiting (the resident is at their place and today's situation is open but hasn't started). The behavior plays as the resident's idle clip (`CuePlayer.BEHAVIOR_CLIPS` maps behavior names to clips; anything else is taken as a clip name). People get bubbles and objects get captions: the cue's `line` shows as a passing bubble over the resident (`TalkUI.overhear`), and its `sound` plays from the spot's `cue_source` object (Winston's: a `Radio` marker in the laundrette doorway) with the `caption` over that object in `Captions` (`scripts/ui/`, in `main.tscn`). Both show while the hero is within 18 m, or 30 m once they've stood still for 0.8 s (stop and listen, which also makes the sound 6 dB louder). The cue stops when the opening starts. A caption whose object is off screen holds on to the nearest edge with an arrow toward it. Tested by `tests/scenes/winston_cue.tscn`. Adding a story's cue is data only.
  - Still to do: the cue's sounds (the audio pass), the resident looking up, residents' own animations, the next morning's beats (Winston lifting a hand at seven), and the hero's washing.
  - The laundrette is a room the hero walks into ([interiors](interiors.md)): laid out by hand from `RoomKit` fittings under a `Room`, with the building cut away while the hero is inside. Winston waits inside by his chair; his spot's `room` means his situations start only once the hero is in. Machine four's door hangs open, his cue's radio stands on the counter, and "be there" sits the hero on the laundrette's bench. The navmesh is now baked on a 0.1 m grid for a 0.4 m agent, so the door can be walked through. Tested by `tests/scenes/laundrette_room.tscn`.
- [ ] **Areas**: an `Area` node that computes warmth from its required stories and drives what belongs to the whole area: the finger test, the seam, the empty units, the background lines and the ambience. The sum itself is done: `StoryBook.area_warmth(area)`.
- [x] **Spreading color**, following [color spreads from people's places](design.md#color-spreads-from-peoples-places):
  - Each story has a patch at its place, sized by its state (Trusting about 6 m, Accepting 20 m, Contributing 50 m, plus a second patch where a contribution lands elsewhere). After a step, the edge creeps out over two or three nights. A patch never shrinks.
  - Patches spread along walkable ground and up the street-facing fronts, never through buildings, with a ragged dithered edge, and merge where they meet. Together they paint the color map.
  - The dressing, each part's own pieces and the grade read the map at their spot. Contribution props switch on with their story.
  - Each named resident's own color follows their story's state, one shade darker per strain point.

  Built as:
  - `StoryState.patch` grows each night by a third of the way from its size at the last step to its state's size, and never shrinks; `contribution_patch` does the same where a contribution lands elsewhere (20 m). An optional story stops at the Trusting size. Each story has a `place` its color spreads from.
  - `ColorField` (`scripts/area/`): a grid of 0.5 m cells over the baked navigation mesh. Distances run along walkable ground (8 neighbors, chamfer costs) and climb 1.5 m onto the faces beside it, but never along or through a wall. Each place's distances are worked out once, the first time it has a patch. The edge wanders with fixed noise (up to 3 m, less for small patches) and fades over 2 m.
  - `ColorSpread` (a node in `main.tscn`) builds the field once the navigation mesh is baked, with a source at each `Place` marker (the street block has `laundrette` and `lyles`). Each morning it repaints from the stories' patches and hands the map to the shader, every `Area`'s dressing and the residents.
  - `CharacterModel.story_id` makes a model a named resident; `show_story(state, strain)` sets their color and posture (slumped while Withdrawn, open at Contributing, closing by half a step per point of strain).
  - Still to do: each part's own pieces and the contribution props (they don't exist yet), and the background lines and ambience reading the map.
- [ ] **Ending check**: when every area is at 0.6 or more, flag the ending for the next morning.
- [ ] **Dialogue**, following [Dialogue](design.md#dialogue) and built as in [dialogue tool](#dialogue-tool): speech bubbles in the pixel font (three lines of about 28 characters), advanced by the player or automatically; up to three options beside the hero, with "…" always last and the other two swapping places; walking away as leaving; the hero turning their head as the only talk hint.
  - Built: `Conversation` (the logic, tested), `TalkUI` (`scripts/ui/`: bubbles over heads paged at 3 × 28 characters, the trait voice and the options on the hero's side away from the resident, number keys or up/down and Enter, a click on the bubble or Enter/Space to move on, an auto-advance setting). Stage directions show as a grey note in brackets over the resident until residents act them out (`TalkUI.show_directions`). Nothing shows at the bottom of the screen.
  - Still to do: the pixel font (the default font stands in; a pixel font needs choosing and downloading), and a settings screen for auto-advance.
- [x] **Traits**: three hidden counts of trait approaches used, settled when the hero sleeps. A story's approach is offered at its first situation, after one use at its second, and after two at its third. No levels, points or numbers on screen. The counts also pick which [voice](design.md#the-traits-voices) may speak: only traits used at least once, the strongest first.
  - Built: `HeroTraits` (`scripts/story/`), held by the `Stories` autoload and settled with the stories each night. Tested in `tests/test_conversation.gd`.
- [ ] **Highlight key**: hold to outline every person and usable thing in range, alike ([dialogue](design.md#dialogue)). The outline post-process can draw it.
  - Built for people: the `highlight` action (Tab, the right mouse button, the left shoulder button) sets the `highlight` shader global from `main.gd`, and `pixel_outline.gdshader` rings everyone carrying a `person_code` within 15 m of the hero (`HIGHLIGHT_RANGE`) in one pixel of window-warm.
  - Usable things on Kiln Road show their names while it is held (`BagUI.tags`).
  - Still to do: seats, the hero's door and passers-by, which carry no code the outline pass can read yet.
- [x] **HUD** (`scripts/ui/hud.gd`, in `main.tscn`), following [telling the time](design.md#days-and-time): the day and time top left, always on, and under them the hero's next fixed point from `GameTime.hero_plan` ("Work: the 8:20 train", "Home after 18:00", "Home by 3:00"). It sits below the routine's cards, so a fade covers it. The minimap is an [open question](design.md#open-questions).
- [ ] **Save and load**: clock, story states, stats, area changes.
- [ ] **Debug overlay**, essential since everything is hidden. It shows area warmth, the color map, and each story's state, strain and next situation, with commands to advance the day and set state or strain. So far: the day and time, and buttons to jump an hour or sleep; a "Color everywhere" slider; and "Spread here", which puts a patch at the hero's feet at once and grows it through the three sizes when pressed again in the same spot.
  - Timeless mode (`Stories.timeless`), **the default for now** (decided 2026-12-07); `-- --timed` on the command line or the overlay's checkbox turns the hours back on. In timeless mode: residents are always out at their place, situations are open at any hour, each outcome applies as soon as the situation ends (`StoryState.settle_now`, color at full size), and the waking card and the 8:20 train stand aside. The hero has to step back out of 3 m before the next situation starts. Tested by `tests/scenes/timeless_arc.tscn`, which plays Winston's whole arc in one sitting.
- [ ] **Tests** for the story rules, warmth math, ending check and leveling. The runner and the tests for the clock, story data, story rules and warmth math are in `tests/`:
  ```
  tools/check.sh
  ```
  It imports, runs the unit tests and the scene tests (`tests/scenes/`), and runs the main scene headless as a smoke test; the pre-commit hook runs it too. [development.md](development.md) lists the other commands and the tool versions. The tests that check refused choices print errors on purpose.

## Phase 3: Vertical slice (Shopping Street & Transit Hub)

The slice is one of four areas, so it's a quarter of the game's required stories.

- [ ] The area's 4 required stories with full arcs (Withdrawn → Contributing), strained variants, and a space situation in each: Winston (the laundrette), Fiona (Lyle's) and Gary (outside the bookmaker) on the shopping street, and Nadia (Kilnside Cars) in the transit hub. Written in full, with the optional story, in [stories/shopping-street-and-transit-hub.md](stories/shopping-street-and-transit-hub.md); still to build in the game.
- [ ] The area's optional story (the man who misses the last train) and 6–10 background people per part, with ambient lines.
- [ ] Color spreading from the four stories' places, the residents' own color and darkening, contribution props, and the area-wide signs and audio across the whole range.
- [ ] Slice ending: at warmth 0.6, the hero's routine changes the next morning (placeholder).
- [ ] A placeholder opening time-lapse.
- [ ] Captions for sound cues. Noticing sounds is core to the game, so players who can't hear them need a visual equivalent. Built for story cues (`Captions`); still to do: ambient sounds, and a setting to turn them off.

**Playtest** with 3–5 people who haven't read the design:
- Do they find stories without prompts? How long until the first one? Do they use the highlight key, and does it lead them to stories or only to things?
- Do the traits' voices help them know the hero, or read as hints to the right answer?
- Do they notice color spreading from the people they've helped, and sound coming back?
- Does walking away feel fair? Do they sense strain without being told? Do they read a darkened person as someone to go back to?
- Does crossing to the far pavement feel like a fair way to say "not now", or does ignoring an event feel like a trap?
- Can every build finish each required story?

**Done when** the findings are written up in `docs/playtest-1.md` and `design.md` is updated.

## Phase 4: After the slice

- Write the other 3 areas' situations (36, for 12 stories) from the premises in [kilnside-stories.md](kilnside-stories.md), and build the areas.
- Opening time-lapse, outro coloring, changes to the hero's routine.
- Audio pass and accessibility pass.
- New Game+ is after release (it needs a second neighborhood).

## First steps

1. ~~Baseline commit.~~ Done.
2. ~~Decide movement and the dialogue tool.~~ Done: [movement](#movement), [dialogue tool](#dialogue-tool).
3. ~~Winston as data.~~ Done: `data/stories/winston.tres` passes `StoryDef.problems()`, and `SituationDef` has its three optional voice lines (Winston's aren't written yet).
4. ~~"Number four" playable.~~ Done: walk up to Winston in the laundrette doorway between 18:00 and 2:00, choose or walk away, sleep, and the next evening he's Trusting, his color has started to spread and "Visiting's till eight" opens (with Spirit's voice if the hero used Spirit's approach). F1 shows each story's state. Played through by script, not yet by hand.
5. ~~The hero routine.~~ Done: wake, the 8:20 train, work, the Halt at 17:30, the watch glance and sleep. Played through by script, not yet by hand.
