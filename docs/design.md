# Game Design (working draft)

Last updated: 2026-12-07. Incomplete; see [Open questions](#open-questions).

## Concept

- A story-led, non-linear **RPG/adventure** with simple action, inspired by _Limbo_'s (tells its story without a single word of dialogue or cutscene) storytelling and _GTA III_'s (feels creepy because its bleak, fog-heavy atmosphere, sparse or uncanny crowds, and quiet industrial spaces combine with early-2000s technical limits to make city feel surreal and isolating) urban atmosphere.
- An original, mid-sized city: ordinary on the surface, but dark and unsettling because people feel distant.
- Everyone carries a different burden that leads to a similar depression-like feeling, without realizing others feel it too. The message is **realization**: perfection isn't necessary to make a difference.
- Grounding, split in two:
  - **The city** comes from Plato's _Republic_: a city exists because nobody can live alone, and a healthy one feels its people's pain. See [City design](#city-design).
  - **The stories** come from Alfred Adler: feelings of inferiority are universal, and meaning comes from contribution to others (community feeling). See [Story design](#story-design).
  - Both are filtered for today. See [What we leave out](#what-we-leave-out).

## Pillars

Decided 2026-12-06. Every feature, story and system is checked against these four. An idea that fails one changes or goes.

1. **Shown, not told.** Everything reaches the player through the world: a person's burden through their behavior, sound, place and time of day, and the change through color, light, sound and where people walk.
   - **Rules out:** quest prompts, objective markers, meters, "+XP" pop-ups, dialogue that explains someone's burden outright.
   - **Test:** could a player notice this by paying attention, without being told?
2. **Be there, don't fix.** The hero's power is presence: noticing, staying, listening, coming back, small acts alongside someone. Residents take their own steps and make their own changes.
   - **Rules out:** rescues, the hero arranging people's lives, fetch chains that solve problems, rewards for helping.
   - **Test:** who does the important part here, the resident or the hero?
3. **Small is enough.** Small acts count, not everyone gets reached, and the hero ends whole anyway. Nobody is graded.
   - **Rules out:** completion pressure, checklists, a "perfect" ending, judging the player on doing it right.
   - **Test:** does this make the player feel they have to do everything, or do it perfectly?
4. **An ordinary day.** Ordinary people, ordinary places, ordinary acts.
   - **Rules out:** villains, conspiracies, magic, big set pieces, and the scope they bring.
   - **Test:** could this happen on a real street on a Tuesday?

## Constraints

Decided 2026-12-06. Everything below has to fit inside these.

| Constraint | Decision                                                                       |
| ---------- | ------------------------------------------------------------------------------ |
| Playtime   | **3–4 hours** to the main ending                                               |
| Team       | **Solo**, with Claude helping on code, tools and drafts                        |
| Timeline   | **No deadline.** Developed whenever there's time, with no sprints or schedule. |
| New Game+  | **After release.** The first release is Kilnside alone.                        |

What they imply:

- With weekdays of about 15 minutes and weekend days of about 30 ([Days and time](#days-and-time)), after the opening and the outro, a playthrough runs about **11–13 in-game days**.
- If a player engages about 4 situations a day, and about one in five ends with walking away, they complete roughly **36–40 story steps** per playthrough. Both rates are assumptions to check in the playtest.
- The ending should need about 30 of those steps, so players have room to choose whom they reach. Kilnside's 32 drafts would have needed 64, so its cast was cut to 16. See [Content budget](#content-budget).
- Working solo, the most expensive content (unique characters, their animation and their lines) sets the scope. The number of people in the cast matters more than the size of the map.
- With no deadline, scope is held by a fixed list of content, not by a date. See [Content budget](#content-budget).

## Visual target

- Low-poly 3D rendered at **1280×720** for a pixel-art look (changed 2026-12-24, from 640×360), with an orthographic camera rotating in fixed steps. On a 2560×1440 monitor every pixel is exactly doubled. The interface keeps its own 640×360 grid, scaled up by two.
- **Pixel density reference:** _Project Zomboid_. Characters about **115 render pixels tall**, roughly a seventh of the screen height, with the camera moving in close for conversations so gestures and faces read clearly.
- Camera, for a 1.6-unit-tall character:
  - Default orthographic size **10** (about 18 m of street visible across), a closer level of 7.5 and a wider one of 14 for travel.
  - Pitch **−25°** (anywhere from −20° to −25° works), so building fronts and faces carry the detail rather than roofs and ground.
- Textures are still painted at **48 texels per meter**. The picture now has 72 render pixels per meter at the default zoom, which the toon shader's `grain_scale` matches, so walls and ground need repainting in more detail.
- Lighting carries the mood: lit windows, lamp pools, signs, weather. Light bounces off surfaces, bright signs glow, and the six lamps nearest the hero cast shadows (`scripts/art/lighting.gd`). The target is 60 frames a second at 1440p on an M1 Mac.
- A muted, desaturated night palette is the starting look. Color returns where people have been helped, spreading out from their places ([Area warmth](#area-warmth)).

## Opening and play

A time-lapse shows the hero's repetitive ordinary life. The player takes control on a day that feels different to the hero, without them sensing the player. Their job and personal burden remain unspecified.

There are **no quest prompts**: the player must notice behavior and sounds. The hero can choose a speaking approach, use or carry objects, lend a hand, or walk away (see [Verbs](#verbs)). Time advances automatically; the hero has a skippable routine that can change.

## Core loop

Decided 2026-12-06.

**A moment** (seconds to a few minutes): walk the streets, notice a cue, step closer or don't. In a situation, choose how to be there (an approach), then stay or leave. It resolves, waits, or gains [strain](#strain).

**A day** (about 15 minutes of play on a weekday, 30 at the weekend; see [Days and time](#days-and-time)):

1. **Morning:** the hero's routine, which can be skipped.
2. **Free time:** the hero works **9 to 5 on weekdays**, and work passes in a time-lapse. On a weekday the player has the early morning before the train and the evening and night after it; at the weekend, the whole day. Residents keep their own hours, so the hero can't be everywhere, and people who are only around in the daytime can be met at the weekend. **Choosing where to be is the main decision.**
3. **Night:** sleep. Everything changes overnight: new situations, the color spreading from people's places, the street dressing, trait growth. The player sees the results the next morning.

**A playthrough** (11–13 days, so at least one weekend): areas warm one change at a time, and contributions stay. Background routes start crossing the [seam](#city-design), and the square's music fills in. The morning after every area reaches 0.6, the [ending](#ending) starts.

**Depth comes from time**, not from complicated situations. Each step stays simple. It matters because it uses part of a limited day, chosen over someone else. This fits every [pillar](#pillars): people's hours are learned by watching, the main decision is where to be, the clock means nobody reaches everyone, and the day is an ordinary one.

**Promises:** when the hero agrees to be somewhere at a time, missing it counts as walking away, and gains strain.

### Days and time

Decided 2026-12-06.

**The clock:**

- One in-game hour takes **2 real minutes** while the hero walks, sits or waits.
- **The clock stops while people talk.** When a situation ends, the clock jumps forward by that situation's set length, usually 30–60 in-game minutes: the time it took to sit through a wash or walk the towpath. Reading speed never costs time, and each situation's cost is set when it's written.
- [Wait](#verbs) fast-forwards.

**A weekday:**

| Time              | What happens                                                                                                                                                                                    |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 6:00              | The hero wakes. The routine can be skipped; either way they're out of the door at 6:30.                                                                                                         |
| 6:30–8:20         | Free. Room for about one situation.                                                                                                                                                             |
| 8:00              | The hero starts checking their watch.                                                                                                                                                           |
| 8:20              | The train leaves the Halt. Wherever the hero is, they catch it; a situation still open counts as leaving it. The train is the hero's own [promise](#core-loop).                                 |
| 9:00–17:00        | Work, as a time-lapse                                                                                                                                                                           |
| 17:30             | Off the train at the Halt                                                                                                                                                                       |
| Evening and night | Free until the hero sleeps, at their front door, from 18:00 (decided 2026-12-07, so a day can't be slept away). At 3 a.m. at the latest, they go home. A late night costs nothing the next day. |

About 15 real minutes with a typical evening, about 20 if the hero stays out late.

**A weekend day:** a lie-in until nine, then free until the hero sleeps. About 30 real minutes.

**The week:**

- The game starts on a **Monday**. Five weekdays teach the routine, the first weekend falls on days 6–7, in the middle of a playthrough, and most playthroughs end in the second week. Starting midweek would give two weekends, but push the playtime past 4 hours.
- Residents' routines have a weekday and a weekend version, and some have a day of their own (Iris on Fridays, Ruth's Saturday story time).
- **There's no last day.** The ending comes when the neighborhood is warm, not when a calendar runs out.

**Telling the time**: a small HUD in the top-left corner always shows the day and the time, and under them the hero's next fixed point: the 8:20 train on a weekday morning, then when they can go home and the latest they can stay out (decided 2026-12-07; until then there was no clock on screen). It shows only the hero's own day, never anyone else's hours, which are still learned by watching. The world tells the time too: the light and the sky, St Saggar's bell on the hour, the trains, shops opening and closing, and the hero's watch, which they glance at whenever they wait and when the clock jumps after a situation.

**The hero can't miss work**, and can't call in sick. The fixed 9 to 5 is what makes where to be the main decision, and every story in the cast can be reached around it. The one exception is the [last morning](#ending).

## Verbs

Decided 2026-12-06. These ten are the whole of what the hero can do, and every situation is built from them.

| Group    | Verb                | What it does                                                                                                                                                                                 |
| -------- | ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Move     | **Walk / hurry**    | Get around. Hurrying saves clock time. There's no sprint.                                                                                                                                    |
|          | **Follow**          | Walk with someone at their pace, at a distance. It's how the player learns people's routes and hours, and sees where a route bends around an avoided place.                                  |
| Notice   | **Stop and listen** | Standing still sharpens nearby sound, and quiet cues come through: a radio through a wall, a cough in an arch. The signature verb.                                                           |
| Be there | **Sit**             | Benches, steps, chairs, the bus shelter.                                                                                                                                                     |
|          | **Wait**            | Let time pass in place, until someone's hour or until a bus has gone. It stops when something happens nearby. It's how promises are kept, and the hero glances at their watch as they do it. |
| Hands    | **Carry**           | Pick up, give, put down. Small things go in [the bag](#the-bag-and-money).                                                                                                                   |
|          | **Use**             | Doors, washing machines, kettles, a shop counter.                                                                                                                                            |
|          | **Lend a hand**     | A short action alongside someone: hold, push, lift, fold. Always with them, never instead of them.                                                                                           |
| Talk     | **Talk**            | Opens a situation's options: "…" (staying, saying nothing), the story's trait approach and a tempting wrong answer (see [Dialogue](#dialogue)). Walking away is leaving.                     |
| Day      | **Sleep**           | At home. Ends the day; the overnight changes happen.                                                                                                                                         |

**Not verbs, on purpose:**

- Fighting, stealing, jumping and climbing fail "an ordinary day".
- No haggling, debts or prices that move: money buys small things, and [never a story](#the-bag-and-money).
- No phone in the pocket: the red box on Kiln Road does that job.
- No journal or quest log.
- No "fix" action: lend a hand is always alongside someone, which keeps [pillar 2](#pillars).

Every step in Kilnside's 32 drafts can be played with these verbs. They cost about 15 hero animations: walk, hurry, three sits, the listening pose, carry and give, use, four lend-a-hand moves, a few talk gestures, and sleep. A resident needs only standing, walking, sitting, their own idle, and their half of the lend-a-hand moves.

### The bag and money

The hero has a bag with six slots and a little money, so there is something to do on the streets between stories.

- **Money.** The hero starts with £6.40 and gets £12.00 each working day on the way home, after rent and bills. Nothing has to be bought: a player who never spends a penny misses no story.
- **Things.** 29 small things (`scripts/kilnside/goods.gd`), each sold where a person would look for it. They can be eaten, read, given or binned.
- **Presents.** A resident the hero has met takes one present a day: a treat, or the one thing they like, which then stands next to their name in Street Notes. Strangers say no. A present never moves a story: that takes being there ([pillar 2](#pillars)).
- **Finding people.** The newspaper, the barber, the pub and the phone box say where someone can be found and when. The first three give the sound, never the name. The phone only reaches people the hero has met.
- **The cat** keeps away until it has been fed. After three days of meals it follows the hero about.

Everything Kiln Road offers, and when, is in [Shops and places](kilnside-stories.md#shops-and-places).

## The neighborhood

One playthrough focuses on one neighborhood. The city around it is drafted in [city.md](city.md), where the first neighborhood is Kilnside; its layout is in [kilnside.md](kilnside.md), and its people and stories are in [kilnside-stories.md](kilnside-stories.md). A neighborhood has **four areas** with 4 required stories each (see [Content budget](#content-budget)). An area is the unit of warmth. Each covers two of the neighborhood's eight parts: residential blocks, a shopping street, a public space, transit hub, civic area, park or waterfront, school or community center, and backstreets.

Residents, workers, officials and some places have stories. Other people are background characters who can still respond when spoken to.

## City design

Plato's _Republic_ decides where people are and what they do. Adler decides how they live it and how they change (see [Story design](#story-design)).

Plato's ideal city has two goals: everyone does work the others need, and the city feels like one body, so that when one person is hurt, everyone feels it. A neighborhood in this game kept the first and lost the second. Shops open and buses run, but nobody notices anyone else. Warmth is the second goal coming back.

What we take from the _Republic_, and how it shows in play:

| Idea                                                                      | In the game                                                                                                                                                                                                                   |
| ------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A city exists because nobody can live alone                               | Each neighborhood's history has a shared kind of work that once tied everyone together, and is gone                                                                                                                           |
| Everyone's work matters to the whole                                      | Background characters have jobs and daily routes. Areas are defined by what they do for the neighborhood.                                                                                                                     |
| A healthy city feels pain together                                        | The **finger test**: one small recurring incident in each part of an area. At warmth 0 people step around it; from about 0.6 they stop and help. It shows warmth without any UI.                                              |
| Inequality splits one city into two                                       | Each neighborhood has a **seam** between two halves. At low warmth, background routes stay on their own side; as warmth rises, they cross.                                                                                    |
| Wants that never end make a city sick                                     | As an area cools, empty units take businesses that profit from unhappiness (a payday lender, a pawnbroker). As it warms, they become To Let, then something useful. The business is the problem, never the people who use it. |
| A city should stay small enough to be one                                 | One neighborhood per playthrough, with exits that are seen but closed                                                                                                                                                         |
| Moderation: agreement that runs through everyone, like a chord            | The **chord**: the public space's music is built from every Contributing resident in the neighborhood, so it only sounds whole when every area is warm                                                                        |
| The simple "city of pigs" is enough                                       | Full warmth looks modest, not utopian: people eating outdoors, songs, chairs on the pavement                                                                                                                                  |
| The _Republic_ opens at a port during a night festival with a torch relay | Each neighborhood has a **festival route**, lit by its residents at full warmth, never by the hero                                                                                                                            |
| The cave: people see only shadows of each other                           | Each neighborhood has one place where people see each other only as shadows or silhouettes                                                                                                                                    |

The finger test changes no numbers. The hero can help; it's a reading of warmth, not a story.

## Story system

Each story entity has a **hand-set premise and possible outcomes**. Shared simulation rules develop one mostly independent story per entity; links to other stories are rare.

### Story states

Every story moves through four states. They follow the three parts of community feeling in Kishimi and Koga's reading of Adler (trust in others, self-acceptance, contribution), reordered for play:

| State        | Meaning                                                                                           | Warmth |
| ------------ | ------------------------------------------------------------------------------------------------- | ------ |
| Withdrawn    | Starting state. Their burden shows in behavior and sound; their first situation waits.            | 0      |
| Trusting     | They let the hero in.                                                                             | 1      |
| Accepting    | They take a step on their own burden. The hero encourages; the person acts.                       | 2      |
| Contributing | They do something for someone else or for the area, leaving a permanent change in a public space. | 3      |

The Contributing state is where "others feel it too" becomes visible: each story ends with that person giving back to the neighborhood. The neighborhood is restored by its residents, not by the hero fixing everyone.

### Pacing

- A story moves **at most one state per in-game day**.
- After a step, the next situation and its visible effects appear the **following day**. Otherwise situations wait for the hero.
- How well the hero helps sets the **tone** of the next situation (warmer or cooler), not how far the story moves.

### Strain

Strain is the cost of turning away from someone once they've asked something of the hero. Each story has **0–2 strain**; each point subtracts 1 warmth.

- **Gains strain:**
  - **Walking away mid-situation:** leaving mid-conversation, choosing "not now".
  - **Ignoring the event:** the situation's opening happens right in front of the hero (keys land at their feet, a machine door won't shut) and they walk on.
  - Pushing someone whose situation calls for space, or taking over a task that's theirs (a [rescue](#story-design)).
  - Missing a time they agreed to (a [promise](#core-loop)), including a situation still open when the 8:20 train goes.
- **No strain:** a cue noticed from across the street, or never going there. The situation simply waits, and the person stays as they were.
- **Effect:** the person darkens, one shade per point, and their posture closes, while their place keeps its color ([The people](#the-people)). Their next situation plays its _strained variant_: they're more guarded, and their trait's approach closes. Strained variants also provide the variation when a situation is revisited.
- **Cleared:** resolving that situation resets strain to 0, and their color comes back.
- **Contributing is permanent.** Strain never pulls a story back from it, so there is no late-game regression.

**A cue or an event.** The [cue](#story-template) can be picked up from across the street and asks nothing. The opening only starts when the hero comes within a few meters, and it's aimed at them: the person looks up, and the hero turns their head (the [talk hint](#dialogue)). Walking past on the far pavement keeps it a cue, so crossing the road is how the hero says "not now". Ignoring the event counts as the Leave option, so in a space situation walking on can still be the answer.

**Space situations:** some situations are resolved by leaving, or by simply staying nearby. Walking away is sometimes the right choice.

### Story design

Every story is written from an Adlerian picture of one person. The player never sees these fields. Writers use them so that the behavior, the steps and the contribution all come from the same person.

| Field            | What it is                                                                                       |
| ---------------- | ------------------------------------------------------------------------------------------------ |
| Burden           | What's really wrong                                                                              |
| Tells themselves | One sentence they keep repeating, which keeps the burden in place                                |
| Hidden goal      | "If I'm \_\_\_, I'll be safe"                                                                    |
| Early memory     | A childhood memory that shows their private logic. They tell it once they trust the hero.        |
| Avoids           | The life task they avoid (work, friendship or love), and the place it lives in, usually close by |
| The Question     | Their answer to "What would you do if this were gone?" It points at what they avoid.             |
| Own task         | What only they can do                                                                            |
| Rescue trap      | The tempting way the hero could take that task over                                              |
| Change           | What they give, to whom, and where it lands                                                      |

**On the map**, the states become visible:

- **Withdrawn:** their daily route bends around the place they avoid.
- **Accepting:** they face what they avoid, often by going there.
- **Contributing:** they give something to someone else. Where it can, the change lands across the neighborhood's [seam](#city-design).

**Hero approaches.** Each trait opens a kind of approach, taken from Adlerian practice. Each story leans on one trait, and its situations offer only that trait's approach, next to a way of being there that works for any hero (see [Story template](#story-template)).

| Trait    | Approaches                                                                                         |
| -------- | -------------------------------------------------------------------------------------------------- |
| Reason   | Questions instead of answers; asking "The Question"                                                |
| Spirit   | Encouragement; daring them to act "as if" for one day; standing beside them when they face someone |
| Appetite | Doing things side by side: eating, walking, carrying, repairing                                    |

**Tempting wrong answers.** Situations also offer moves that put the hero above the person, on purpose:

- **Praise** ("you're amazing"), **advice** ("you should…") and **pity** resolve the situation, but the next one plays cooler.
- **Rescue** (doing their own task for them: paying a debt, minding the shop, making the call) resolves nothing. The situation stays open and gains strain, because taking over someone's task tells them they can't do it.

The player learns this from the tone of what follows, never from a message.

**Getting help counts.** A step can be the person seeing a doctor, a counselor or a support group. The hero encourages; the hero never treats or diagnoses.

### Story template

Decided 2026-12-06. Every required story has the same shape and size, so the [content budget](#content-budget) is counted once and doesn't grow.

**A story has five pieces:**

1. **The sheet:** the fields above. For writing only; the player never sees it.
2. **A routine:** where the person is at each hour, on weekdays and at weekends, including the bend around the place they avoid. At least one window falls in the hero's free time: before work, in the evening, or at the weekend.
3. **A cue:** one behavior and one sound that can be picked up from across the street. [Stop and listen](#verbs) brings the sound closer.
4. **Three situations**, each with a fixed job (below).
5. **A contribution scene.**

**Each situation has a job:**

| Situation                   | Job              | The person…                                          | The next morning, the player sees…                           |
| --------------------------- | ---------------- | ---------------------------------------------------- | ------------------------------------------------------------ |
| 1. Withdrawn → Trusting     | **Let in**       | lets the hero close, during a small practical moment | they nod to the hero; their posture opens                    |
| 2. Trusting → Accepting     | **Face it**      | does their own task, the one they've been avoiding   | their route stops bending; they go to the place they avoided |
| 3. Accepting → Contributing | **Turn outward** | does something for someone else for the first time   | the first sign of their change                               |

**Every situation has the same layout**, the [moment](#core-loop) of the core loop (notice, approach, stay or leave):

- **One place and one time window** in the person's routine, and a **set length**: how far the clock jumps when it ends ([Days and time](#days-and-time)).
- **A physical opening**, built from the [verbs](#verbs), never a conversation: a bag splits, a bench needs holding, a bus is missed. It starts when the hero comes within a few meters; walking on once it has started counts as leaving ([A cue or an event](#strain)).
- **One choice, with four options.** There are no branching conversations; depth comes from time.

| Option                                                                                           | Who gets it                                                     | Outcome                                                                                                                         |
| ------------------------------------------------------------------------------------------------ | --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| **Be there:** listen, say nothing, sit, wait or lend a hand, whichever fits. On screen it's "…". | Any hero. It never closes.                                      | Resolves; the next situation plays warm                                                                                         |
| **Their trait's approach** (the story's lean)                                                    | Only a hero strong enough in that trait ([Dialogue](#dialogue)) | Resolves warm, and the person shows more of themselves: the early memory, or their answer to The Question                       |
| **One tempting wrong answer:** pity or praise in situation 1, the rescue trap in 2, advice in 3  | Any hero                                                        | Pity, praise and advice resolve, but the next situation plays cool. The rescue trap leaves it open and gains [strain](#strain). |
| **Leave:** the hero walks away, or walks on past the opening                                     | Any hero                                                        | Gains strain. In a space situation, leaving or staying nearby is the answer.                                                    |

Because a story only offers its own trait's approach, the hero's traits grow from whom the player spends time with: the people the player chooses shape who the hero becomes.

**Variants are cheap.** The cool and strained versions change only the opening lines and the person's posture. The strained version also closes the trait's approach; "be there" stays open.

**Limits per situation:**

- 2–4 minutes of play.
- About 15 resident lines, variants included.
- At most 3 [voice](#the-traits-voices) lines, one per trait, variants included.
- At most one new resident animation.
- At most one other named person. A link to another story never blocks a step.

**The contribution scene** has no choices: under a minute, about 5 lines. It plays if the hero happens to be nearby; otherwise the change simply appears, because residents make their own changes. It leaves three things:

- a prop for the street generators, which stays;
- a part in the public space's [chord](#city-design);
- a piece of the hero's color in the [outro](#ending).

**Every required story also has** at least one space situation, and a change the street generators can build. Within an area, the four burdens all differ, and all three traits and all three life tasks appear, so every trait has someone to grow with.

### Dialogue

Decided 2026-12-06. How the [story template](#story-template)'s four options reach the screen.

**How people talk:**

- Residents speak in **short speech bubbles** above their heads, in the pixel font: at most three lines of about 28 characters. A longer line becomes two bubbles.
- The player moves the bubbles on; a setting turns on auto-advance. The clock is stopped while people talk ([Days and time](#days-and-time)).
- No voice acting.
- **People get speech bubbles, objects get sound captions** (decided 2026-12-07). Every line is over the person who says it, and every sound caption is over the object that makes it; nothing shows as a subtitle at the bottom of the screen. A resident overheard from across the street shows a passing bubble that needs no answer. A person's sounds that aren't speech (footsteps) get no caption, since they can be seen.
- No "press to talk" prompt over anyone's head. When the hero is close to someone they can talk to, the hero turns their head toward them.
- **The highlight key** (decided 2026-12-07, after _Disco Elysium_'s Tab): while it's held, everyone the hero can talk to and everything they can use is outlined. It shows _what_ can be talked to, never _who needs it_: background people, shopkeepers and named residents look the same, and nothing marks a situation. So it isn't a [quest prompt](#pillars); noticing who is struggling is still the player's job.

**The hero's choice:** up to three short options appear beside the hero.

| Option                     | How it appears                                                                       | When it's there                                                                                               |
| -------------------------- | ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------- |
| **Be there**               | **"…"**                                                                              | Always, and always last. Choosing it makes the hero do the situation's act: sit, wait, follow or lend a hand. |
| **Their trait's approach** | The hero's own words, or a short act in brackets, such as "(Pick them up with him.)" | Once the hero is strong enough in that trait (below)                                                          |
| **The wrong answer**       | The hero's own words                                                                 | Always                                                                                                        |

- **Leaving isn't in the list: the hero walks away.** That's what leaving is.
- **Nothing marks an option:** no trait names, colors or icons. "…" is always at the bottom, so silence is easy to find and learn. The two spoken options swap places from one situation to the next, so position never gives the answer away.

**When a trait's approach appears:**

| Situation       | The trait's approach appears                                   |
| --------------- | -------------------------------------------------------------- |
| 1. Let in       | Always                                                         |
| 2. Face it      | Once the hero has used that trait's approach once, with anyone |
| 3. Turn outward | Once they've used it twice                                     |

- Uses count only after the night, when [trait growth](#rpg-progression) settles.
- Only the trait approaches grow traits. "…" and the wrong answers don't.
- A closed approach simply isn't in the list. The player never sees a locked option.

So first meetings are open to every hero, and going deeper means keeping to a way of being with people. Within one story it carries itself: keep using Fiona's approach and it stays open at each of her steps; choose "…" once, and the next step's approach needs Reason from someone else. "…" always works but never grows the hero; the approaches show more of the person and grow the hero. The player feels that trade without being told it.

## Area warmth

Decided 2026-12-06: **color spreads from people's places.** Warmth shows where it comes from. The street gets its color from the places of the people the hero has reached, and strain shows on the people themselves.

### The number

```
area warmth = sum of required stories' warmth / (3 × number of required stories)
```

- Starts at **0**, maximum **1**. Strain can push it down to about **−0.67**.
- An area's warmth uses only its fixed **required** stories. **Optional** stories have their own states and change only their own spot (their shop, their bench), not the area value.
- Residents count toward a fixed **home area** even when traveling.
- Warmth is hidden. The player cannot know for certain when an area is done.

The number decides the [ending](#ending) and drives what belongs to the whole area, blending continuously so there's no step to watch for:

| Area warmth | Across the area                                                               |
| ----------- | ----------------------------------------------------------------------------- |
| Below 0     | People hurry; empty units take a payday lender; the ambience thins out        |
| 0           | People pass without looking at each other                                     |
| about 0.3   | Radios and chatter; people pause at the [finger test](#city-design)           |
| about 0.6   | Small gatherings; music in the public space; someone helps at the finger test |
| 1           | Events in the public space                                                    |

The background lines, the ambience beds and the [seam](#city-design) follow it too. The look of the street doesn't: it follows the color at each spot.

### Color spreads from people's places

- The street starts muted and desaturated, and only gets color from the people the hero reaches. It never gets colder than the start.
- Each required story colors the street outward from its **place**, where its situations happen: the laundrette, Lyle's, the pavement outside the Lucky Star, the taxi hatch.
- The patch grows with each step the story takes. A story never steps back, so **a patch never shrinks**: if the hero later walks away from someone, their place stays colored.

| Story state  | The patch reaches                                                                                                                                |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Withdrawn    | Nothing                                                                                                                                          |
| Trusting     | Their doorway and the pavement in front, about 6 m                                                                                               |
| Accepting    | Their building and one on each side, about 20 m                                                                                                  |
| Contributing | Along the street to the next corner, about 50 m. A contribution that lands somewhere else, such as across the seam, starts a second patch there. |

The sizes are placeholders, tuned on the slice so that the ending's 0.6 (two people Contributing and one Accepting, say) looks like most of the area in color. An optional story colors its own spot, no further than a Trusting patch.

**How it spreads:**

- **Overnight only,** like every other change.
- **It creeps.** After a step, the edge moves out over the next two or three nights, so each morning it has gone a little further.
- **Along the ground people walk on:** pavements, round corners, and up the fronts that face the street. Never through buildings.
- **A ragged edge:** blotches of dithered pixels, not a neat circle. Patches merge where they meet.
- **Anyone in a patch is in color,** background people included, and loses it on walking out.

**The street follows the color at each spot:** lit windows, flower boxes, graffiti, working lamps, litter, and each part's own pieces ([kilnside.md](kilnside.md#each-part-cold-and-warm)). Every piece has a fixed rank, so color coming in only adds or removes pieces; nothing moves around. Each Contributing state also adds its own permanent change to a public space (chairs outside a shop, a mural, a regular gathering), which is the heart of its patch.

### The people

- Each named resident carries their own color, set by their story's state: grey while Withdrawn, full color at Contributing. They keep it as they walk their routine, outside their patch too.
- **Strain darkens them:** one shade per point, darker than the grey street, and their posture closes ([Strain](#strain)). A strained shopkeeper reads as a dark figure in a bright doorway: their place keeps its color, they don't.
- Resolving their next situation clears the strain, and their color comes back.
- The number counts strain, so a street can look colored while its darkened people hold the ending back. They're the visible reason, and they show the player who to go back to.

## RPG progression

Decided 2026-12-06: the traits are **hidden, and grow by use**.

The hero has three traits: **Reason, Spirit and Appetite**. They grow only from the trait approaches the hero chooses (see [Story design](#story-design)), never from "…" or the wrong answers: questions build Reason, encouragement and standing beside someone build Spirit, and doing things side by side builds Appetite. Growth settles overnight, as the hero's own sense of having mattered. Each story offers only its own trait's approach ([Story template](#story-template)), so the traits grow from whom the player spends time with.

Nothing appears as a number: no levels, points or "+XP". Traits show in the world instead:

- **Which approaches appear:** a trait's approach is offered always at a first meeting, and after one or two uses for the deeper steps ([Dialogue](#dialogue)).
- **How the hero carries themselves:** posture, pace, how they stand beside someone.
- **How residents respond:** each favors different traits and has their own standards.

Some approaches stay closed to a given hero, but "be there" works for any hero in every situation. There's no cap to balance against and no point redistribution: the hero becomes whoever the player's choices make them.

Following the Adlerian preference for encouragement over praise and reward, residents never hand out rewards for being helped.

### The traits' voices

Decided 2026-12-07, after _Disco Elysium_'s skills, but without its checks or numbers.

Reason, Spirit and Appetite speak, now and then, as voices in the hero's head. Only the hero hears them.

- **When:** at a situation's opening, before the choice, and sometimes when the hero stops and listens near a cue. At most one voice per moment.
- **Which:** a trait speaks only once the hero has used its approach at least once, so a new hero's head is quiet, and the voices that grow are the ones the player chose. The strongest trait speaks first when more than one could.
- **What they do:** each reads the moment its own way: Reason notices and asks, Spirit feels and wants to stand by, Appetite wants to do something with its hands. A voice can be wrong. It can lean toward its trait's approach, or tempt toward the wrong answer (pity, the rescue, advice), but it never names an option, and nothing links it to one on screen.
- **How they look:** a short line of text beside the hero, in the pixel font, not a speech bubble. They're the only place the traits have a name on screen: the line starts with it ("SPIRIT: Stay. Just stay a minute.").
- **Shown, not told:** a voice reacts to what the player can see or hear. It never says what someone's burden is ([pillar 1](#pillars)).
- **No checks:** no dice, odds, success or failure, levels or points. A voice is flavor and a way to know the hero; it never decides an outcome.
- **Budget:** at most one line per trait per situation (3), counted apart from the resident lines.

Open: whether a voice ever speaks outside situations (walking past a place, at home at night), and how the [opening](#opening-and-play) introduces them.

## Ending

The main ending starts when **every area's warmth is 0.6 or higher** (the old "+3").

- The player never sees the threshold. The **next morning**, the hero's own routine changes, and that starts the ending: their route bends into Kiln Square instead of going to the Halt. On a weekday **the train leaves without them**, the only time the hero ever misses it. At the weekend, they're out before their lie-in would have ended.
- With 4 required stories, 0.6 is 8 of 12 points: for example, two people Contributing, one Accepting, and one never reached. Every area can end with someone the hero didn't reach. That is the message.

**Outro:** the monochrome hero walks through the colored neighborhood. The residents who reached Contributing each color part of the hero. The pieces are sized so the hero always ends **fully colored**: you didn't need to reach everyone to become whole. **Its meaning remains open to interpretation.**

## New Game+

**Not in the first release** (see [Constraints](#constraints)).

New Game+ follows a different resident with fresh attributes. The previous neighborhood remains as the player left it: its amenities are accessible, but its stories are closed. The previous hero remains a background NPC.

## Content budget

Decided 2026-12-06. There's no deadline ([Constraints](#constraints)), so the scope is held by this list instead of a date. **The list is closed:** a new idea replaces something on it, of about the same size; it never adds to it.

### How many stories

Per required story: **3 situations** (one per step) and **1 contribution scene**, at the size the [story template](#story-template) sets: about 15 resident lines per situation and 5 for the contribution scene, so about **50 resident lines and 12 short hero options** per story. Variants are included in that count.

The 3–4 hour target fits about **16 required stories**: 48 situations and 16 contribution scenes. Kilnside's 16 were chosen from 32 drafts; see [kilnside-stories.md](kilnside-stories.md#the-cast).

They're split as **4 areas × 4 stories**. It's the only 16-story split that keeps the message: every area can still end with someone the hero didn't reach. The options were:

| Structure           | Stories | Steps the ending needs | Can every area end with someone not reached?  |
| ------------------- | ------- | ---------------------- | --------------------------------------------- |
| 4 areas × 4 stories | 16      | 32 (8 of 12 per area)  | Yes                                           |
| 8 areas × 2 stories | 16      | 32 (4 of 6 per area)   | No: both people in every area must be reached |
| 6 areas × 3 stories | 18      | 36 (6 of 9 per area)   | Yes, but tight for 3–4 hours                  |

Kilnside keeps all eight parts on the map, paired into four areas (see [kilnside.md](kilnside.md#areas)).

### The list

**Stories and writing**

| Item                         | Count           | Notes                                                       |
| ---------------------------- | --------------- | ----------------------------------------------------------- |
| Required stories             | 16              | 48 situations, 16 contribution scenes, 16 routines, 16 cues |
| Optional stories             | 4, one per area | One situation each, and a small change at their spot        |
| Background lines             | about 200       | 4 areas × 3 warmth bands × about 15 lines                   |
| Finger-test incidents        | 8               | One per part, no lines                                      |
| Opening, last morning, outro | 3               | No dialogue                                                 |

That's about 1,250 lines in all: about 1,050 for residents and 200 short hero options, or roughly 15,000 words.

**Characters**

| Item            | Count | Notes                                                                                                                        |
| --------------- | ----- | ---------------------------------------------------------------------------------------------------------------------------- |
| Hero            | 1     | About 15 animations (see [Verbs](#verbs))                                                                                    |
| Body types      | 4     | Child, teen, adult and older adult, each with the shared moves: walk, stand, sit, talk, carry, and their half of lend a hand |
| Named residents | 20    | 16 required and 4 optional, each built on a body type, with about 4 animations of their own                                  |
| Background kit  | 1     | Bodies × heads × clothes × colors                                                                                            |

**Places**

| Item                                    | Count     | Notes                                                                                                                          |
| --------------------------------------- | --------- | ------------------------------------------------------------------------------------------------------------------------------ |
| Area scenes                             | 4         | Built from a plan file by the builder                                                                                          |
| New building types                      | 4         | House rows, civic, school, church                                                                                              |
| Interiors the hero can enter            | 8 at most | One room each, two per area. A story set indoors uses one of its area's two; every other building is seen through its windows. How they're built: [interiors](interiors.md). |
| Contribution props                      | 16        | One per required story                                                                                                         |
| Buildings that change with a story      | 5         |                                                                                                                                |
| Opening, festival route, outro, skyline | 1 set     |                                                                                                                                |

**Audio**

| Item                                           | Count                                              |
| ---------------------------------------------- | -------------------------------------------------- |
| Cue sounds                                     | 16, one per required story                         |
| Area ambience                                  | 12: 4 areas × 3 warmth bands                       |
| The square's music ([the chord](#city-design)) | 1 piece in 16 parts, one per Contributing resident |
| Sound effects for the verbs                    | 1 set                                              |

The biggest costs are the 48 situations, the 20 residents and the code behind them, so that's usually where a trade comes from.

## What we leave out

Both sources are old, and parts of each conflict with how we see people today. None of these appear in the game's rules or premises.

**From Plato's _Republic_:**

- Controlled breeding: guardians don't choose partners, and rulers rig who has children.
- Children taken from their parents and raised in common.
- Babies of "inferior" parents, or born with disabilities, left to die; doctors refusing care to the chronically ill.
- The "noble lie": rulers lying to the city, and the myth of metals that sorts people by birth.
- Censorship of poets, art and music. Here, art is part of the cure: a mural, music in the square.
- Philosopher-kings ruling people who supposedly can't know what's good, and contempt for democracy. Plato's names for failing cities (timocracy, oligarchy, democracy, tyranny) aren't used.
- One job for life, set by your "nature". People change.
- Hostility to outsiders. Newcomers belong to the neighborhood and count toward its warmth.
- Slavery.
- Plato's mapping of the soul's parts onto classes, with workers ruled by appetite and the educated by reason. Reason, Spirit and Appetite are traits of individual people, never of areas, jobs or classes.

Kept: Plato's case that women can do any job men do.

**From Adler, and Kishimi and Koga's reading of him:**

- Symptoms as excuses. Adler read symptoms as serving a hidden goal, and Kishimi and Koga claim trauma doesn't exist. Burdens are never written as choices or excuses.
- Homosexuality as a mistaken lifestyle. Queer residents are just residents.
- Disability as "organ inferiority" to compensate for. A disabled resident's burden is not their disability by default.
- Birth order as a cause. It can be flavor.

## Open questions

- **The dark end:** how dark a strained person and a cold area get at worst, how dark the game goes, and how it handles self-harm themes.
- **New Game+ scope** (after release): it implies a second neighborhood, which doubles content. Is the new hero from the new neighborhood? (A resident of the old one would already be Contributing or untouched.)
- **A minimap?** Not decided. It would help players find their way and learn the streets, but [Not verbs, on purpose](#verbs) has street signs and a map board at the Halt doing that job, and a minimap risks becoming an objective marker ([pillar 1](#pillars)) if it ever shows people. If there is one, it shows streets and places only.
- **Readability:** with no quest prompts, every distressed situation needs clear cues (animation, a sound motif per kind of distress, lighting). Test early whether players find stories on their own.
