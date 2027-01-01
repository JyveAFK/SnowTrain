# SnowTrain

A cozy train game in endless snowy mountains (Godot 4.8, GDScript and shaders).
Drive a little steam train along an endless line that winds through the valleys, or, on some
seeds, up and down a short valley line or round a frozen lake.

Run the project: it opens on the title screen. With a journey saved, the big **Continue** (picked by
default) carries on from the last station you called at. Your train stands there behind the menu,
in the real ride: the world is built while the menu is up, the line under Continue says what is still
to come, and once it says **Ready** Continue sets off at once. A **career** journey and a **free ride** are
each saved on their own; the one you played last is on top, the other has a button below it.

**New journey** has a card of its own: career or free ride, the **type of mountains**, the **place**
(the seed: same number, same mountains, same line and the same stations; it opens on a new one each time,
and **Another place** picks the next) and the **season** (the next one round unless you pick). The view behind
is the real place for your choices and changes as you change them. The card says which saved journey
it replaces; the other kind is left alone. **All aboard** loads the ride (`game/main.tscn`).

The **time of day** can be **Now**, the time on your computer's clock, and the **Real time** box beside
it lets time pass during the ride (an hour of the day in an hour, round through dusk and a moonlit night).
**Options** holds engine smoke (off, light, full), chase camera distance, detail, the read-out and
fullscreen. Choices are saved in `user://settings.cfg`. **Esc** during the ride pauses: change the time of day or
the options and **Keep driving** carries on where you are, using them at once. **Title screen** is there too.

![Title screen, over the saved ride](docs/title_ride.jpg)
![New journey](docs/new_journey.jpg)
![Options](docs/options.jpg)

**Cab levers:** bottom left, the **throttle** (a brass lever on a black housing): lean it
right (forward) for power, upright to coast, left (back) to brake. Drag it with the mouse
(right or up for more), use the wheel for a notch, double-click to coast; let go near the
middle and it clicks into coast. It eases smoothly and shows the keys' lever too. Bottom
right, the **reverser** (a brass lever on a red quadrant): click it (or F) to swap forwards
and reverse when stopped; while moving it shakes and says "Stop first". As you come within
600 m of a set of points, the **points lever** (red, on a red disc) slides in at the right:
it leans towards the track the points are set for, with both tracks named either side (the
set one lit green), and a click flicks it across (A / D still work). Within 40 m it locks;
once past the points it slides away. The keys are written small on the controls (S under
BRAKE, X under COAST, W under POWER on the throttle, F on the reverser).
All three are ModelOverride ids (`cab/throttle`, `cab/reverser`, `cab/points_lever`), so
your own models replace them (contract in `tools/build_cab.gd`).

![Throttle, reverser and the points lever coming up to a siding](docs/cab_controls.jpg)

**Driving:** W / Up raises the lever (more power), S / Down lowers it (less power, then the
brakes once past coast), X sets it to coast, Space holds the brakes on gently, F changes
direction when stopped, A / D set the points ahead (see Junctions). **Back to <station>** on
the pause menu goes back to the last station you called at (after a "Back to <station>?"
card; Esc or Keep driving to stay). The train has weight: it takes a while to get going, slows on climbs,
runs on downhill and keeps to about 80 km/h on its own. It never derails.

**Stations:** every few km (1.5 to 7 km apart) the line passes a station: a platform (normal
120 m, or now and then a short 90 m or long 150 m one; the card says which) on one
side, a little station house with a canopy, name boards, lamps, benches, people waiting and
parcels stacked. A small card at the bottom says the next stop and how far. Ease to a stop
with the whole train beside the platform (the red STOP board is where the front of the
loco should be, but anywhere along it will do; the card tells you if a carriage is hanging
off the end). Passengers for that station get off, the ones waiting get on, parcels are
unloaded and loaded, one at a time, then "All aboard!" and the journey is saved. No
timetable, nothing to fail: leave early and the rest wait for next time; skip a station and
its passengers stay aboard until you come back for it (running right past a station is
noted as missed, kept in the save for the score card later; overrunning and backing up isn't).
New people gather at a station while you are away. Passengers mostly go one or two stops on, now and then one back.

**Career:** a new journey is part of your career unless the New journey card's **Ride** says **Free
ride** (the whole train from the start, no points). Journey 1 is on a little engine that only
carries a few parcels, at about 40 km/h. Nothing is locked: early loads only go between stations
you have reached and one new one, so you shuttle back and forth and creep on. Deliveries earn
points (more for longer trips and finer cargo), and so does each new station.

Once you have driven far enough (15 km on the first journey, 5 km more on each, 50 km at most)
the card at the bottom says **Complete journey at next station**, and from then on the card at every
station offers it; there is never any need to. **Complete journey** asks once, then the
points become tickets, you spend them on the **upgrades** page while still at that station (it says
what kind of bonus each is, not how much), and **New journey** starts on a new seed with a better
train. Tickets you don't spend are kept, and closing the game at the upgrades brings you back to
them. **Esc > Score and tickets** only shows the score. The trains, in order: a bigger
engine, the big green engine, the first carriage and passengers, a second and third, then a cargo
van. A journey keeps the train and upgrades it set off with. Upgrades include:

- **Station brakes:** first it finishes a stop you begin, then it does the whole stop. W runs past.
- **Driver's mate:** drives everything, sidings and turning round too, so the game can be left
  to run. Touch the lever to take over; **G** switches the mate on and off.
- **Station cafés:** every fifth call the driver has a coffee at the end of the platform and looks
  at the view (with the arrival scenes option on).
- **Busier villages:** more houses along the line, more people and parcels waiting.

The career is kept in `user://career.cfg`. Journeys saved before there were careers carry on as
free ones. Trains, prices and points are tables at the top of `game/career/career.gd`.

![The card at a station](docs/station_card.jpg)
![The score](docs/career_score.jpg)
![Upgrades](docs/career_upgrades.jpg)
![A coffee at the end of the platform](docs/career_cafe.jpg)
![The seven trains of a career](docs/career_trains.jpg)

**Passenger jobs:** everyone waiting has a name, a coat and a reason to travel ("visiting
Gran", "back to work"), and a stop they want: mostly one or two stations on, now and then one
back. Parcels have a kind and a person they are for. The card at the bottom lists who and
what is aboard and where for; delivered passengers and parcels and the distance driven are
kept in the save (for the score card in the last milestone).

**Arriving at a station:** when the train has stopped and the call starts, the camera cuts
to the platform, always to the guard blowing his whistle, with whoever is waiting to get on standing there. Then passengers for here step
off, one at a time; one who's being met hugs the friend who comes out of the station house for them, others walk
off through it. The waiting people queue at the carriage doors, let the others off and get on. The porter carries the parcels for here to whoever they're
for (they wave), up to three at a time, then loads the waiting parcels. Everyone walks round each other,
the lamps, the benches and the parcels. The guard blows the whistle again ("Peeep!").
Each view stays up for 6 to 13 seconds (the Arrival node's Cameras group). The view stays at the
station until you press **Continue this journey** (or Space or Enter), at any time; then the train
is yours again. The driver's mate waits for that too. Tick **Return to engine** on the card and the view goes back to
the train by itself 4 seconds after everyone is aboard (10 where the journey can be completed), so the mate can carry on
without you; your choice is remembered. It works the same on a free ride. In a career the card also says how far there
is to go until the journey can be completed.

**Replay**, beside that tick box, plays the stop's story again from the beginning, as often as you like (C stops it). At a
stop without a story it plays the happiest moment instead: a hug, a present, children playing. The scene waits meanwhile,
nobody gets on twice and no story moves on. It's greyed out while there is nothing to play again.

The levers do nothing while it plays. Options > "Station arrival scenes" turns it off (the old quick call
comes back, and the card only comes up once the journey can be completed). The people are ModelOverride ids `station/passenger` (and `station/passenger_1` to `_8`), `people/porter` and
`people/guard` (placeholders by `tools/build_people.gd`).

**Special days:** on some days someone else blows the whistle, by the date on your computer (not the journey's season):

| Who | When | Says | ModelOverride id |
| --- | --- | --- | --- |
| Santa | 1 December to 6 January, but for New Year | Ho ho ho! | `people/guard_santa` |
| New Year: a party hat, a blower, fireworks over the station | 31 December and 1 January | Toooot! | `people/guard_new_year` |
| Cupid, with hearts all over the platform | 14 February | Peeep! | `people/guard_cupid` |
| A leprechaun | 17 March | Peeep! | `people/guard_leprechaun` |
| A dog in the conductor's cap | 1 April | Woof! | `people/guard_april_fool` |
| A giant rabbit | Good Friday to Easter Monday | Peeep! | `people/guard_rabbit` |
| A pirate with a parrot | 19 September | Arrr! | `people/guard_pirate` |
| A ghost | 24 to 31 October | Wooooo! | `people/guard_ghost` |
| A giant turkey | Thanksgiving in the USA (the fourth Thursday of November) | Gobble gobble! | `people/guard_turkey` |

To see one on any other day pick them in Options > Conductor: they are there from the next station on, until the game is
started again. The table and the dates are in `game/arrival/special_guards.gd`; the placeholders are made by
`tools/build_special_guards.gd`, and your own models need no animations (`idle` and `whistle` are seen most).

![The conductors of special days](docs/special_guards.jpg)

**Little scenes:** at most stops two or three small wordless stories go on besides, told with movement and small
pictures over people's heads: a child runs to whoever they're meeting, someone has a present behind their back, a
latecomer dashes for the train, friends say goodbye, a forgotten case is brought back, a child comes to see what was in
the parcel, two people chat, someone dozes on a bench, and children play with snowballs (winter), bubbles (spring), a
ball (summer) or leaves (autumn). Which ones depends on who gets off and on, the cargo and the season, and the last few
don't come round again at once. Some of the people who get off stay, and wave as the train pulls out. The table at the
top of `game/arrival/little_scenes.gd` sets how often each comes up; the pictures are the files in `game/arrival/icons/`,
and the forgotten case is the ModelOverride id `people/suitcase`.

Family and friends who meet both get an exclamation mark as they see each other, then hearts as they hug; people who are
there on business shake hands.

**The regulars:** seven people and a dog whom you get to know, in four stories without words that go on from stop to stop
as you call at stations and carry them, or something of theirs. At most one of the stories starts a new chapter at each stop.

| Story | What happens | Who (ModelOverride ids) |
| --- | --- | --- |
| The letters | Barnaby posts a letter, you bring it to Marigold, she sets off to meet him, and they do | `people/barnaby`, `people/marigold`, `people/letter` |
| The lost dog | Poppy has lost Biscuit; someone finds him further on, and he comes home in the van | `people/poppy`, `people/biscuit` |
| The tea trolley | Juniper and Mr Pemberton shake hands on a plan, he sends teacups, and the trolley opens | `people/juniper`, `people/pemberton`, `people/tea_trolley` |
| The band | Felix plays alone, sets off, meets Clementine and her drum, and they play together | `people/felix`, `people/clementine` |

They keep to themselves on the map: any station will do, a parcel of theirs is on the route map's list like any other, and
nothing is lost when you skip a scene (one that's left early comes again at the next stop). On a train without seats they
do without a ride: whoever would have come with you is there already. How far each story is goes in the saved journey, and
over to the next journey (`user://journey_regulars.cfg`). Afterwards they turn up now and then, and in the end it all
starts again. They only come with the station arrival scenes on. The stories are the tables at the top of
`game/arrival/regulars.gd`; the placeholders are made by `tools/build_regulars.gd`.

**The slow stories:** fifteen more, each a small step at a time, so it can take dozens of stops to see how one ends.
Only one story moves on at a stop (now and then none), and there is never more than one bubble up at once.

| Story | What happens | When | Who (ModelOverride ids) |
| --- | --- | --- | --- |
| Hazel and Rowan | Two strangers stand a little closer each time | any | `people/hazel`, `people/rowan` |
| The stray puppy | Jasper wins over Pickle, loses him (look at the engine's cab) and gets him back; Pickle and Biscuit become friends, and so do Jasper and Poppy | any, after the lost dog | `people/jasper`, `people/pickle` |
| The grumpy commuter | Dot keeps smiling at Mr Grimble | any | `people/grimble`, `people/dot` |
| The nervous musician | Viola hardly dares to play for people | any | `people/viola` |
| Old friends' chess | One game, a few moves at a stop | any | `people/albert`, `people/stanley` |
| The new baby | Nell and Tom, and then Bea | any | `people/nell`, `people/tom`, `people/bea`, `people/ivy` |
| The apprentice porter | Alfie learns the job from Old Mr Briggs | any | `people/alfie`, `people/briggs` |
| The snowman | Wilf builds one, bigger every stop | winter | `people/wilf` |
| The flower tub | Fern plants one | spring | `people/fern` |
| The kite | Robin's gets stuck | summer | `people/robin`, `people/twig` |
| The leaf pile | Mr Twig sweeps | autumn | `people/twig` |
| The scarf | Granny Purl knits, longer and longer | winter | `people/purl` |
| The baker | Morris is asleep on his feet until Bettina brings warm bread | dawn | `people/bettina`, `people/morris` |
| The lamplighter | Mr Wick on his round | dusk | `people/wick`, `people/pip` |
| The stargazer | Stella and her telescope | night | `people/stella` |

A story that belongs to a season or an hour waits for it without holding up the others. The first stories have touches of
the season too (an umbrella in spring, a blanket in winter). Everything they use has a ModelOverride id as well, `story/...` in
`model_placeholders.cfg`. The stories are tables in `game/arrival/slow_stories.gd` (its header says how to write a new one,
no code needed), the bubbles are in `game/arrival/icons/`, and the placeholders are made by `tools/build_stories.gd`.

**Animations for your own people:** the game plays these by name from an AnimationPlayer in the model (the ids
`station/passenger*`, `people/porter`, `people/guard` and the regulars'). None are needed: for one that isn't there it plays the nearest
it has, and without any it bobs and leans the model.

| Name | What it is | Without it |
| --- | --- | --- |
| `idle` | standing | nothing |
| `walk` | about 1.4 m/s | `idle`, bobbing |
| `run` | about 3 m/s (latecomers, children) | `walk`, faster |
| `wave` | an arm up, standing | `idle`, hopping |
| `hug` | arms round someone 0.65 m in front | `idle`, leaning in |
| `sit` | on a bench: hips over the origin 0.5 m up, feet on the ground in front | nobody on the bench |
| `talk` | chatting with small gestures | `idle` |
| `cheer` | arms up, a happy hop | `wave` |
| `carry`, `carry_walk` | holding something in both arms (0.75 m up, 0.38 m in front), standing and walking | `idle`, `walk` |
| `give` | holding something out, about 1 s | `carry` |
| `pick_up` | bending down and up again, about 1 s | `idle`, leaning |
| `throw` | about 1 s | `idle` |
| `whistle` | the guard, with the flag up | `wave` |
| `shake_hands` | a hand out to someone 0.65 m in front, going up and down | `give` |
| `play` | playing the instrument they have on them (Felix, Clementine) | `talk` |
| `sad` | head down, standing | `idle`, leaning |
| `hold_hands` | a hand out to the side, to someone 0.66 m away | `idle` |
| `dance` | a happy little dance on the spot | `cheer` |
| `look_up` | head back, looking at the sky | `idle` |

Capitals don't matter, nor does what an exporter puts in front (`Armature|Walk`); the game loops the ones that go on.
Animate on the spot (the game moves people), about 1.7 m tall, feet at the origin, facing -Z. Children are the same
models at 0.62 of the size. The regulars have their own size (the table in `regulars.gd` says how tall the game takes them
to be, for the pictures over their heads); Biscuit is a dog, for whom `idle`, `walk`, `run`, `sad` and `cheer` do. The placeholders have simple versions of all of them (`tools/placeholder_moves.gd`).

**Many angles:** the view cuts between the platform, its far end, the front of the station house, high over the
roof, a window seat inside a carriage and the front of the engine, and goes close when something happens: a hug, a
parcel handed over, a busy door, the whistle. **C** goes to the next view. How long the views stay is set in the
`Arrival` node's Cameras group in `game/main.tscn`. What you see round the window seat is the ModelOverride id
`train/window_seat`; put a `SeatView` marker in your own carriage to look out from inside that instead.
Carriages without door markers of their own get an open door (`train/open_door`) while people get off and on
(your own carriage models don't).

**Different people:** put your own passenger models in any of `station/passenger` and
`station/passenger_1` to `station/passenger_8`, and the game mixes the ones you've filled (just one
works too). Everyone is a little shorter or taller than their model: **Shortest** and **Tallest**, in the Journey
node's Passengers group in `game/main.tscn`, are 0.9 and 1.1 of its height; set both to 1 to
leave your models as they are. A passenger keeps the same model, height and coat from the platform to
getting off, saved journeys included.

![From a window seat](docs/arrival_1.jpg)
![A hug](docs/arrival_2.jpg)
![In front of the engine](docs/arrival_3.jpg)
![A goodbye](docs/arrival_4.jpg)
![Snowballs](docs/arrival_5.jpg)
![Asleep on a bench](docs/arrival_6.jpg)

**Route map:** **M** shows a strip across the top of the screen: the line ahead to the right,
stations (with how many are waiting and how many aboard are for each), branches and tunnels,
and the train. A ring marks each set of points (green: set for the branch; grey: locked);
click a ring to change it, or click a station's name to set every set of points on the way
for it. The jobs aboard are listed under it. The other side of a valley fork is drawn further
out, with the parcels waiting there.

![The route map](docs/route_map.jpg)

![A station from across the line](docs/station_across.jpg)
![On the platform](docs/station_platform.jpg)
![Calling at a station](docs/station_chase.jpg)
![Coming into the next station, the card says how far to the STOP board](docs/station_ahead.jpg)

**Kinds of line:** the seed picks one, and the New journey card says which.

- **Endless line** (three seeds in four): goes on for ever, now and then with a **valley fork**.
  They are rare; many seeds have none for a long way. The points lever then reads "Left
  valley" and "Right valley". Take either; you can still back out and take the other, until you
  have passed the first station on your side. Then the valley you left is cut short: a long
  siding to its first station, which has 3 to 6 parcels waiting and never passengers, with a
  buffer stop just past it. Rolling fells fork most; try seed 7 there (at 10.5 km).
- **Valley line, there and back** (about one in seven, seeds 2 and 5 for example): 4 or 5
  stations between two buffer stops. Change direction (F) at the end and drive back.
- **Round the lake** (about one in ten, seeds 8 and 47 for example): a closed line of 4 stations
  round a frozen lake, 10 to 15 km a lap.

![A valley fork](docs/valley_fork.jpg)
![Round the lake](docs/lake_line.jpg)

A journey saved before there were forks carries on along the same line, with forks only past
what was already laid.

**Saving:** the journey (seed, type of mountains, the last station, which way the train
faced, passengers and parcels aboard, what's been delivered, how often each station has been
called at, and the line's steering choices) is kept in `user://journey.cfg`, a free ride in `user://journey_free.cfg`, written at every station and when a new journey
starts. Continue (or Back to <station>) lays the saved line again first (about a second for
100 km; if the game's planner or settings have changed since, it is planned afresh, which takes
longer the further you are, and saved again) and starts the train standing at its stop board, ready to go.

**Smoke:** the loco puffs a lazy white wisp when standing or coasting, and grey puffs in
time with the wheels (four chuffs a turn) when working, more and faster the harder you
push the lever, blending into a steady plume at speed. The puffs are left behind in the
world, so they trail back over the carriages. While the camera is behind the train the
puffs fade out after about a fifth of their life, so the trail doesn't hide the view.

![Working hard (puffs from a standing loco, for the shot)](docs/smoke_working.jpg)

**HUD and buttons:** round buttons in the top corners, each with its key under it until you
have used it once, so it all works
with a mouse or a finger (web, mobile): top left **pause** (Esc); top right **HUD**
(Tab) and **camera** (C). Tab (or the HUD button) cycles the HUD: both
parts, the lower part only (card, dials, levers), the top part only (route map),
none, then both again; M hides just the route map. The keys work whatever shows. The key hints on the
levers and the points box go the same way once used; Options brings them back. The frame rate
and camera only show with the read-out option ticked (off to begin with). The line being laid
and the mountains being built go to the output.
The pause screen has a **scoreboard** on the right: km along the line, the track's height and
the snow line, passengers carried, parcels delivered, distance driven, stations called at
and missed, and what's aboard.

**Music:** made while the game runs by [NoiseTunes](https://github.com/JyveAFK/NoiseTunes)
(`addons/noise_tunes`), told what to play by `RideMusic` (`game/music/ride_music.gd`); no audio files.
On the move it is a music box, a soft pad and a tune on felt piano or celeste. Each seed has its own, which starts on
the title screen and carries on into the ride without starting again (and back), and each leg after a
station has another. More of it joins in as the train goes faster; tunnels and the pause menu muffle it, and a
bell rings coming out of a tunnel. Every station has a cheerful tune of its own, made from its name, so it is the same
at each visit. The guard's whistle blows over each change; without arrival scenes it blows too. The next tune is
made ahead of time, so the change takes under a second. Options: Master volume, Music
volume (not the whistle) and Instrument, what plays the tune on the move (By seed or one of six).
`tools/music_check.gd` checks it headless.

**Camera:** **C** cycles the views: chase (behind and above) -> front of the train looking
ahead -> back of the train looking back -> free flight -> chase. In the chase view, hold the
right mouse to swing right round the train (it pivots on the middle of the train, keeps the
same distance all the way round and drifts back behind when you let go; V keeps your view),
mouse wheel closer / further. In the front and back views the right mouse looks about. Free
flight: right mouse or Tab to look, WASD to fly, Q / E down / up, Shift fast, wheel for fly
speed. **[** and **]** move the drawn snow line down / up 25 m. Going into a tunnel doesn't
move the camera: it stays where it is and keeps looking at the train inside.

**Thaws:** here and there the snow line lifts (up to 380 m, in patches a few km across,
`SnowMountainSettings` Thaws group, mirrored in the terrain shader), so the line now and then
runs out of the snow into rocky, patchy grass with the mountains still white above.

**The card at the bottom** opens for a few seconds when there is something new (all aboard, a
missed station), and whenever it is helping you stop or find a way on; between stations it is one
slim line with the next stop. The route map names who is aboard for where only while standing.

**Version:** the title screen shows it, bottom right of the card (`config/version` in
`project.godot`, set by hand).

**Dials:** over the two levers in the bottom corners, on the throttle a speed dial (0 to 100
km/h, a red mark at the train's top speed, the lever's power or braking as a coloured arc) and
on the reverser a slope gauge (the
ground tilted ten times over under a little train, with "uphill 2.1%" or "downhill" below).

**Junctions:** some stations stand on a **siding** beside the main line: most of these
(about 70%) are **station loops** that rejoin the main line past the far end, so you drive
in, call and drive on; the rest are dead ends. And some
stretches between stations have a **passing loop**. The card says when points are coming
("Points in 300 m, set for straight on · A / D: left / right"); **A** / **Left** sets them
for the left-hand track, **D** / **Right** for the right (press the same again for straight
on). They lock 40 m before the train reaches them. Drive into a dead-end siding, call at its station,
then stop at the buffer stop, press F and back out; once the whole train is back on the main
line the points go back to straight and you drive on. A loop simply rejoins the main line
further along. A signal by each set of points shows which way they are set.

**Tunnels:** where the line would need a cutting deeper than about 12 m for 100 m or more,
it goes through a tunnel instead: the mountain is left whole above it, with a stone portal
at each end. It gets darker inside, and the chase camera follows the train in along the
middle of the tunnel.

![Behind the train](docs/train_chase.jpg)
![From the side](docs/train_side.jpg)
![Coming round a curve](docs/train_front.jpg)
![The line winding along a valley](docs/train_above.jpg)
![Ballast, sleepers and rails](docs/track_close.jpg)

From the first build (the world on its own):

![Valley floor above the snow line](docs/valley.jpg)
![Below the snow line: patchy grass, tree clumps, a frozen pond](docs/below_up.jpg)
![From above](docs/overview.jpg)

## Seasons and weather (`game/season/`)

![The same station in winter, spring, summer and autumn](docs/seasons.jpg)

Each journey has a season. The first is the one outside, by the computer's date (northern half
of the world); every new journey moves it on by one, round and round. A saved journey keeps
its own. The title and pause menus say which it is, and the New journey card which comes next.

- **Winter** is the snowy look. In **spring** the snow goes back up the hills, with new grass,
  blossom and flowers; in **summer** only the high tops are white; **autumn** is straw and gold
  with the first snow on the heights. Ponds are open water outside winter. The land, the line
  and the trees stand in the same places all year.
- **Weather**: a little snow, blossom or leaves drift down in good weather. Now and then the sky
  greys over for a few minutes and it snows or rains (as snow above the snow line). Options >
  Weather thins it or turns it off.
- **Daylight** follows the computer's clock and time passes, unless you pick another time of day
  on the menu. Winter days are short (sunrise 8:15, sunset 16:15), summer days long (5:00 to 21:30).

In winter the lakes freeze, with cracks and drifts of snow; in spring the last of the ice floats on
them; after that they are open water. Nearly half the parcels are the season's (mince pies and
little fir trees, daffodils and chicks, strawberries and honey, pumpkins and cider), some
passengers travel for it, and stations and villages are decorated: lights, decorated firs and
snowmen; bunting, flower tubs, lambs and a maypole; sunflowers and hay bales; pumpkins, sheaves and
lanterns. `season_props.gd` lists them. Each is a ModelOverride id (`cargo/...`, `decor/...`), so
your own models can replace them; `tools/build_decor.gd` makes the placeholders and says what size
and facing to keep.

![A station and a lake in winter, spring, summer and autumn](docs/season_props.jpg)

Everything is in the tables at the top of `seasons.gd`. On your own models, name a mesh with
"snow" in it and it is hidden outside winter.

## Farmland and buildings (`game/scenery/`)

![A village station at blue dusk](docs/village_dusk.jpg)
![A farm beside the line](docs/farm_from_train.jpg)
![Winter fields from above](docs/winter_fields.jpg)

**Farmland** lies on the flat valley floors, on about three seeds in four and only where the
land suits: ploughed earth, stubble, young crops, roots, pasture and little woods, with
hedges and lines of trees between. Above the snow line the furrows show through thin snow.
Their colours follow the season; `bolFarmland` and
`bolBuildings` turn them off.

**Buildings**: cottages, farmsteads and the odd hamlet, mostly well away from the line and
now and then close to it. The same seed always has the same ones. Roofs are white above the
snow line, and windows light up at dusk and at night. About one station in seven is a **big
station**, with a clock tower that tells the game's time and, where there is room, houses
and a chapel. Each stands on a stone plinth; the ground isn't changed for it.

Your own models replace them through ModelOverride: `building/cottage`, `house`, `farmhouse`,
`barn`, `shed`, `silo`, `chapel` and `clock_tower` (all `building/...`). Sizes, windows that
glow and clock hands are described at the top of `tools/build_buildings.gd`.

**Carriage windows** glow at dusk and at night too, with a little light on the snow beside the train. The people aboard
show as soft shapes behind the glass (up to 12 a carriage), looking round and now and then changing seats
(`game/carriage_windows.gd`). In your own carriage, name the glass `Windows...` and leave the frames out of it.

![The train at night](docs/carriage_windows.jpg)

## The choices (`game/settings/game_settings.gd`)

`GameSettings` holds the choices (static values, no autoload) and the tables behind them:

- **Seed**: the world settings' `seed` and the route planner's seed (the same number).
- **Mountains** (`ARR_MOUNTAINS`): each type is a set of `SnowMountainSettings` values laid
  over `game/mountains.tres` (mountain height, ridged or rounded, peak size, valley floor and
  side widths, how much the valleys wind, floor rise and fall, tree line and cover), plus how
  hard the route planner keeps to the valley floors (`planner_valley_cost`, the Railway's
  `fltValleyCost`). Alpine is the milestone 1 world. Add a type by adding a name and an entry.
- **Time of day** (the clock's to begin with; `ARR_TIMES`): sun angle, colour and energy, fog colour, ambient energy,
  exposure and the sky shader's colours. Only these are set; everything else on the Sun and
  the Environment stays as set in the editor.

The main scene's root (`game/main.gd`) hands them over as the scene enters the tree, before
the terrain or the railway start: a copy of the world settings set up for the seed and type
(`mountains.tres` itself is never changed), the seed and valley preference to the Railway,
the time of day to the Sun and WorldEnvironment, and the options to the terrain, chase camera
and read-out. Untick `bolUseChoices` (or `bolUseTimeOfDay`) on the root to run the scene
exactly as set in the editor.

## The title screen (`game/start.tscn`, `game/title.tscn`)

`game/start.tscn` is what the project runs (`TitleStart`, `game/title/title_start.gd`): with a journey saved
it opens the main scene as the title screen (`SnowTrainMain.bolTitle`), the train held at its station and the
view on the scene's own `TitleCamera`; otherwise, and for a new journey, the title scene below.


Its own `WorldEnvironment`, `Sun`, `NoiseTerrainSky` and `TitleCamera` nodes (adjust them in
the editor), and `Cars` with the loco and two carriages. The root's script
(`game/title/title_scene.gd`) plans the first stretch of the real line for the choices on a
worker thread, draws the ground in rings round the train (fine close by, coarse out to 24 km)
with the game's snow shader, scatters the trees the ride would grow within 1.1 km, lays the
track and stands the train near the buffer stop, then circles the camera slowly round it.
It rebuilds (about 0.35 s, off the main thread) a moment after the seed or type of mountains
changes, and eases the sun and sky to a new time of day. The menu cards are in `game/ui/`
(`title_menu.gd`, `options_menu.gd`, `about_menu.gd`, shared look in `ui.gd`), after SolarPunk Glider's.

## The main scene (`game/main.tscn`)

Every node is its own node in the scene, to adjust in the editor:

| Node | What it is |
| --- | --- |
| `Main` (root) | `game/main.gd`: hands the title screen's choices to the nodes below; moves the time of day on (real time); Esc pause menu with the scoreboard; Tab cycles `HUD/Lower` and `HUD/Top`; feeds the music. |
| `WorldEnvironment` | Sky, fog, tonemap, glow. Its Environment is saved in the scene. The sky colours are on Environment > Sky > Sky Material. The chosen time of day sets the fog colour, ambient energy, exposure and sky colours when the ride starts (`GameSettings.ARR_TIMES`). |
| `Sun` | The DirectionalLight3D. The chosen time of day sets its angle, colour and energy when the ride starts; the rest (shadows) stays as set here. |
| `NoiseTerrain` | The streamed ground and trees (the NoiseTerrain addon). `settings` is `game/mountains.tres`, `terrain_material` uses `shaders/snow_terrain.gdshader`, `tree_mesh` is the snowy conifer, `tree_mix` the young firs and bushes among them (`Undergrowth`), far trees lay long shadows (`tree_cast_strength`), water is off. |
| `NoiseTerrainSky` | Cloud height (4200 m, above the peaks), coverage and cloud shadows. Points at the WorldEnvironment; never creates or changes the Environment. |
| `Railway` | The line (`game/railway.gd`): plans it, has the ground levelled under it, lays the track. Route settings (seed, steepest grade, tightest curve, how far ahead to plan) and the ballast, sleeper and rail materials are on it. |
| `Buildings` | Draws the buildings near the camera (`game/scenery/buildings.gd`), a little each frame; how far away they show is on it. |
| `Train` | The train (`game/train.gd`): driving settings (top speed, weight, pull, power, brakes, where it starts). Its children are the cars, loco first: `Loco` (`game/loco.tscn`) and `Carriage1` to `3` (`game/carriage.tscn`). Add or remove carriages here. The loco's `Smoke` node (`game/engine_smoke.gd`) has the puff size, life, colours, breeze and how it answers the lever. |
| `ChaseCamera` | The Camera3D you start with (`game/chase_camera.gd`): distance, height, how tightly it follows. |
| `FlyCamera` | The free camera (`game/fly_camera.gd`), for looking round; C swaps to it. |
| `Journey` | Calling at stations and the saved journey (`game/journey.gd`): who is aboard, who is waiting where, seats and parcel room. |
| `HUD/Top/Info` | Read-out (fly camera keys; frame rate and view if the option is on) and the snow line keys (`game/hud.gd`). |
| `HUD/Lower` | The lower HUD, hidden with Tab: `JourneyPanel` (the card at the bottom: next stop and its platform, stopping help, who's getting on and off, what's aboard, `game/ui/journey_panel.gd`), `Dials`, `Throttle` and `Reverser` (`game/cab/`). |
| `HUD/Top/RouteMap` | The route map strip (`game/ui/route_map_card.gd`), M shows / hides it. |
| `HUD/Buttons` | The corner buttons (`game/ui/hud_buttons.gd`): pause, HUD, camera. |
| `Music` | The music (`game/music/ride_music.gd`): how loud it, the whistle and the bell are, how much of it plays standing still, the bell's gap. The player itself stays at the tree's root through every scene. |
| `Arrival` | The station arrival scene (`game/arrival/arrival_scene.gd`): walking pace, gap between people, whistle time, longest it may run, how long it waits with Return to engine ticked, how long each view stays. Untick `bolEnabled` (or the option) for quick calls. |
| `PlatformCamera` | The Camera3D the arrival scene uses; its fov and range are yours to set. |
| `HUD/Popups` | `CabPopupRack` (`game/cab/cab_popup_rack.gd`): cab controls that only show when needed slide in above the reverser, stacked up the right edge. `Points` (`PointsControl`) is the first; a new one (refuelling, say) extends `CabPopup`, overrides `is_needed()` and goes under it. |
| `Loading` | The loading screen: `LuvDGodot.png` on black with what is being built under it, until the train is on the line and the ground round it is drawn; then it fades out (`game/ui/loading_screen.gd`). Untick `bolShow` to skip it. The same picture is the boot splash (Project Settings > Application > Boot Splash, black, at least 1.5 s). |

The NoiseTerrain's `target` is left empty, so the ground follows whichever camera is in use.

## The world (`game/mountains.tres`, a `SnowMountainSettings`)

NoiseTerrain scaled up into long winding valleys between big mountains. Height = valley
floor + mountains, where the mountain part is zero along the valley lines and grows up the
sides. Settings (all in the inspector):

- **Valley floors**: average height (1150 m), how far they rise and fall (380 m), bumps.
- **Valleys**: spacing (9 km), floor width, how gently the sides rise, how much they wind.
- **Mountains**: height above the floor (1400 m), peak size, ridged or rounded.
- **Frozen ponds**: flat hollows on the valley floors, drawn as ice.
- **Snow and trees**: powder / packed snow regions, tree clump size and cover.
- **Climate** (from NoiseTerrainSettings): `snow_line` (1000 m) and `tree_line` (1350 m,
  where trees stop). The Biome, Detail and Lakes groups are not used by this world.

With these values about 80% of the valley floors are above the snow line and about 4% are
more than 150 m below it (`tools/height_check.gd`).

## The snow look (`shaders/snow_terrain.gdshader`)

Ported from DownhillTerrain's snowy terrain: fresh powder and bluer wind-packed snow, shaded
snow under the trees, rock on steep faces with snow caught on the ledges, glassy ice with
frost streaks, a little glitter close up. Below the snow line: patchy dry and green grass
with stones, snow lying in patches that thin out further down, darker floor under trees.
The line itself is ragged (drifts reach down, grass pokes up). All colours and the line's
softness are shader parameters on the NoiseTerrain's `terrain_material`.

## The railway

**The line** (`game/rail_route.gd`, a `RailRoute`) is planned 9 km ahead of the train, 50 m
at a time, from the ground height alone, so the same seed always gives the same line. Each
step looks 900 m ahead along 125 chains of gentle curves and picks the one needing the least
cutting and embankment within the steepest grade (3.5%), keeping off steep hillsides, close to
valley floors, above the snow line where it can, away from track it has already laid, and
roughly along a slowly wandering heading so it goes somewhere. Curves ease in and out and are
never tighter than 280 m. The track height follows the smoothed ground with gentle changes of
grade. It starts at a buffer stop on the flattest spot near `vc2Start`.

![The first 30 km of line (tools/route_map.gd): red where the cutting or embankment is over 12 m](docs/route_map.jpg)

**The ground** under the track is levelled as it is built: `SnowMountainSettings.height()`
asks the route, which makes a flat bed about 14 m wide, 0.3 m below the track bed so the
ballast stands proud (wide enough that the terrain's triangles, a vertex every 2.7 m close
up and 5.3 m further out, can't rise over the sleepers). Cuttings and embankments then have
faces of a fixed slope (`fltSlopeSteepness`, 0.65 rise per metre across, like FloatingIslands'
`edge_steepness`) reaching out to meet the hillside, with the foot and the top rounded off,
so the grid never draws a knife edge. Only earthworks too deep to fit within 120 m of the
line get steeper faces. A trodden band of grey snow (dirt below the snow line) runs about
9 m either side; the ground colour gets it from a low moisture value there. These settings
are on the Railway, under "Ground beside the track". No trees grow within 10 m and frozen
ponds are dry under the track. The first 9 km is planned before any ground is built;
after that the line stays further ahead than the ground is drawn in detail.

**The track** (`game/track_mesh.gd`) is ballast (snowy grey) with a gravel shoulder out to
about 4 m each side, wooden sleepers every 0.65 m
and two flat-bottom rails at standard gauge, swept along the line in 200 m chunks from 1.5 km
behind the train to 3 km ahead. Chunks follow the terrain's floating origin.

**Stations** (`game/station/`) are picked by the route as it plans, without changing where
the line goes: the first stands by the buffer stop, then the planner waits 1.5 to 3.5 km
(seeded) and takes the first 120 m stretch that is straight or nearly (radius 1 km or more),
over fairly even ground near the line's height, gentle across, and not near another part of
the line. If none turns up within 1.5 km it takes a fair one (400 m radius, rougher ground),
then a poor one, then anywhere (`RailRoute._look_for_station()`). The track bed eases to
level over 100 m before the platform and stays level along it, and the station's ground is
levelled the same way as the track bed, through the height function (so NoiseTerrain's
cells, whichever it builds first, always agree): `RailRoute.flat_half_width()` widens the
flat ground on the platform side to 24 m (`fltYardWidth`) along the platform, tapering back
over 40 m past each end, and the cutting or embankment face starts from there. The yard
is trodden snow, with no trees or ice. Planned over 12 seeds, the line's big earthworks are
the same as without stations (about 20% of it over 25 m deep or high, as before).

The **Station** node (`game/station/station.gd`) sweeps the platform along the line (it
follows a gentle curve, with ramps at the ends) and places the rest through the
**ModelOverride** addon (`addons/model_override`, from JyveAFK/ModelOverride), so your own
models replace them: ids `station/building`, `station/name_board`, `station/stop_board`,
`station/lamp`, `station/bench`, `station/passenger` (and `station/passenger_1` to `_8`) and `station/parcel`, registered in
`model_placeholders.cfg`. The placeholders are simple shapes made by
`tools/build_station.gd`; its header gives the origin and facing your models should keep
(origin at platform-top height, -Z towards the track). The Railway draws stations within
4 km of the train.

**Where the line crosses itself** (`game/rail_crossing.gd`, `game/crossing/`): on its
endless wander the line sometimes comes back across an earlier stretch. The planner now
counts running along or close beside old track, or through an old station yard, as very
costly (300 a look-ahead sample, about as bad as 70 m of earthwork), and crossing it at
more than 40 degrees as only a little (20), so it crosses rather than runs alongside. Each
crossing found is planned as the bed is laid (`RailRoute._plan_crossing()`): a **level
crossing** (the newer bed brought onto the older track's plane, so both lie flat together;
only at 40 degrees or more) when that is within 3.5 m of where the line would go anyway,
otherwise a **bridge** with at least 7 m bed to bed (the newer track over or under,
whichever is nearer). The way in is planned node by node within the 3.5% grade limit.
Where two stretches share ground, `shape_ground()` levels for both: the lower one's cutting
is kept clear, the upper one's bed is held up by a steep wall (2 rise per metre, steeper
when the tracks are side by side with little room), and where the lower one passes under,
the ground falls away and that's the bridge: its deck runs along the upper track from where
the ground leaves the bed to where it comes back (plus 2 m on each end).

The **Crossing** node draws them near the train through ModelOverride: ids `bridge/deck`
(10 m lengths laid along the span, tilted with the grade), `bridge/pier` (stretched down to
the ground, never over the lower track), `bridge/abutment` (each end) and
`crossing/diamond` (boards over a level crossing, along each track). Placeholders by
`tools/build_crossing.gd`, whose header gives the origin and facing for your own models.
Both tracks are drawn through every crossing that is, 300 m each way, however far along the line the other one is.

![A placeholder bridge carrying the line over itself (deep gorges, seed 3, 12.3 km)](docs/bridge_over_line.jpg)

**Junctions** (`game/rail_branch.gd`, a `RailBranch`): a branch is laid beside the main
line on the same bed, 5 m to one side, easing out over 80 m (`FLT_TURNOUT`) from the
points. Its distance is measured along the main line (from where it leaves), so the planner
never plans branches separately. Siding stations (`fltSidingShare`, about a third of the
stations after the first) get a siding with the platform on the far side. `fltStationLoopShare`
(0.7) of them are station loops (`RailBranch.is_station_loop()`): a LOOP from before the
platform to past it that rejoins the main line, so the train drives through. The rest are
dead ends from 100 m before the platform to 25 m past it, with a buffer stop 2 m short of
its end. Passing loops
(`fltLoopShare`, about half the gaps) are 420 m long, where the main line bends no tighter
than 500 m, 500 m clear of the last station and 250 m clear of the next one's points. The
ground is levelled wider under them. `RailRoute.cross()` says where the train goes from one
piece of track to the next, given how the points are set; the train follows a `TrainPath`
(`game/train_path.gd`), a chain of pieces laid 40 m ahead of the leading end and kept 80 m
behind, so backing up goes back the way it came. The Railway draws each branch with
`TrackMesh` (with the buffer stop) and puts a signal by each set of points through
ModelOverride (id `junction/signal`, children `Straight`, `BranchLeft`, `BranchRight` lit by
the setting; placeholder by `tools/build_junction.gd`).

**Tunnels** (`game/tunnel/`): as each bed is laid, `RailRoute._follow_tunnel()` looks for a
run of 100 m or more where the natural ground is at least 12 m (`FLT_TUNNEL_COVER`) above the
bed on the centre line and nearly that 7 m either side; it becomes a `RailTunnel` if it is
150 m clear of stations, branches, crossings and old track. The ground is left natural over
it, with a cutting face rising from each portal. A `Tunnel` node draws the lining (a
horseshoe, dark stone) and a `TunnelPortal` at each end (ModelOverride id `tunnel/portal`,
placeholder by `tools/build_tunnel.gd`; origin at rail-top height in the middle of the
opening, -Z into the hill). The terrain shader cuts the ground out of the opening with
`shaders/tunnel_cutout.gdshaderinc`, from JyveAFK/TerrainTunnel, fed by
`TunnelPortal.push_cutouts()`. The ambient light dims (`fltTunnelDark` on the Railway) while
the camera is in a tunnel.

**The train** (`game/train.gd`, sums in `game/train_drive.gd`) is placed by distance along
the line: each car sits on its two bogie points, so it turns and tilts with the track, and the
wheels turn. The loco and carriage are simple shapes made by `tools/build_train.gd`, inside a
ModelSlot ("Model") so your own models replace them from the Models dock: ids `train/engine`
and `train/carriage` (or just drop `user_models/scenes/train/engine.glb` in). Your model's
origin is the middle of the car at rail-top height, front towards -Z. Nodes named `Wheel...`
(origin on the axle) spin as the train moves, or give it an AnimationPlayer with a `roll`
animation (one turn of the driving wheels, rods and all), played forwards and back with the
train. Optional markers (empties) it can carry: `SmokeMarker` (the smoke moves there),
`HeadLamp` (engine) and `TailLamp` (whatever is last) for the lamps at night (below),
`CouplingFront` / `CouplingBack` (set the car length, so a longer coach is spaced right),
`BogieFront` / `BogieBack` (the pivots over the rails) and `CabView` (for a cab camera later);
the placeholder's are used for any it leaves out. With no model of yours, the placeholders
show as before.

**Lamps at night** (`game/train_lights.gd`): from dusk the headlamp's beam lights the track (and turns a little with it in
curves), a red lamp burns on the back of the last vehicle, and embers glow in the funnel, brighter the harder the engine
works. Going backwards the lamps swap ends. A model of yours without a `HeadLamp` or `TailLamp` marker gets a small lamp in the
middle of its front or back; the embers are at `SmokeMarker`. Brightness and colours are at the top of the script.

## Exporting (web)

Nothing to set for the game's own models: with the ModelOverride plugin enabled (it is),
`model_placeholders.cfg` goes into every export. Without that file an exported game has no
station buildings, people, cab levers, signals, bridges or tunnel mouths. In the same way the
CreditsExport plugin (enabled too) puts in `credits.txt` for the About screen.

## Tools

Run from the project folder (`godot --headless --path . -s tools/<name>.gd`):

- `check_scripts.gd`: loads every script and shader, prints any that fail, exits 1 if any did.
- `route_check.gd`: plans 30 km of line and checks grade and curve limits, stations (platforms
  level and straight or gently curved, yards levelled with no trees, spacing), that the ground is
  levelled under it and free of trees, that the ground as the terrain cells draw it stays
  clear of the sleepers (prints how steep and how sharply bent the earthwork sides get), that it goes somewhere,
  that tunnels leave the mountain whole above them with cover over the crown, that each crossing of itself is level or a bridge with full clearance (ground clear under the
  decks, never running close beside earlier line), and drives a train along it
  (top speed, climbing, braking). Prints cutting and embankment sizes. `-- --km=30 --seed=1
  --verbose --every=500` for a profile along the line.
- `season_check.gd`: the seasons in order, kept with the journey; day lengths; how often it rains; the
  same land all year; seasonal parcels and decorations; the season reaching the ground and the models (`-- --seed=3`).
- `scenery_check.gd`: farmland and buildings for several seeds: same seed, same sites; trees keep
  off fields and buildings; nothing on the track; big stations have their clock tower; every
  building id has a model (`-- --km=12 --seeds=1,2,3 --mountains=1`).
- `build_decor.gd`: rebuilds the decoration and seasonal parcel placeholders in
  `game/season/placeholders/`.
- `build_buildings.gd`: rebuilds the building placeholders in `game/scenery/placeholders/`.
- `scene_check.gd`: runs the main scene headless with full power for a minute: line planned
  before the ground, train placed and moving, track laid, planning keeps ahead, loco on the rails,
  the train moving on every frame at 144 a second.
- `crossing_check.gd`: every bridge and level crossing drawn has its track, also when the other line through it is
  kilometres away along the route (`-- --seed=3 --mountains=3 --km=26`). Run it with `--fixed-fps 60`.
- `camera_check.gd`: C cycles chase -> front -> rear -> fly -> chase; the chase view swung right
  round the train keeps its distance, looks at the train and keeps every car in view.
- `junction_check.gd`: counts sidings and passing loops on the route and checks the train's
  path through each; then, in the main scene, drives into a siding, calls at its station,
  backs out, drives on, and through a passing loop (`-- --seed=3 --km=40 --route-only`).
- `frame_time_check.gd`: how long the line planning and building take per frame: the route
  part times the planner's look-ahead and commit and each track chunk; the scene part drives
  at 8x speed and fails if `Railway._process` or `Buildings._process` goes over the budget (`-- --seed=3 --km=60
  --budget-ms=8 --seconds=90 --speed-up=8 --route-only`).
- `arrival_check.gd`: the arrival scene in the main scene, with its own save file: plays at
  the first call (platform camera, HUD hidden, levers held, people walk, all aboard, saved,
  camera back), a second one shows every view and is skipped, and a third has a crowd (`--off= --on=
  --parcels=`). Fails when anyone walks through anyone or anything. Run it with `--fixed-fps 30`.
  `-- --shots=DIR --quick` saves a shot of each view and needs a display.
- `little_scenes_check.gd`: every little scene once, to its end and with nobody walking through anyone, people waving as
  the train pulls out, and different ones at every stop (`-- --seed=7 --season=0 --scene=late --shots=DIR`; season 0 is
  winter). Run it with `--fixed-fps 30`; `--shots` needs a display.
- `regulars_check.gd`: the regulars' stories from the first chapter to the last and what comes after, each to its end and
  in the save (`-- --seed=7 --season=0 --hour=12 --seats=0 --story=dog --shots=DIR`; `--seats=0` is the train without
  seats, `--hour=23` night). That is the first four stories; `--story=romance` plays one of the slow ones, whatever the
  season, and `--from=3` starts at its fourth chapter. Run it with `--fixed-fps 30`; `--shots` needs a display.
- `build_arrival_props.gd`: rebuilds the window seat, open door and suitcase placeholders.
- `build_people.gd`: rebuilds the porter and guard placeholders in `game/arrival/placeholders/` (`placeholder_moves.gd`
  gives them and the passenger their arms, legs and animations).
- `build_regulars.gd`: rebuilds the regulars' placeholders, their letter and the tea trolley.
- `build_stories.gd`: rebuilds the slow stories' people and things in `game/arrival/placeholders/stories/`.
- `build_junction.gd` / `build_tunnel.gd`: rebuild the signal and tunnel portal placeholders.
- `route_map.gd`: draws the planned line over a shaded map (`-- --km=30 --out=/tmp/map.png`);
  red where the cutting or embankment is over 12 m.
- `journey_check.gd`: stations and saving in the main scene, with its own save file: a new
  journey calls at the first station, stopping past a platform gives a hint, calling at the
  next one lets its passengers off and saves, Continue starts there with the same load, and a
  journey saved 6 stations along (facing backwards) carries on from there (`-- --seed=7 --far=6`). A crash while
  saving loses nothing, and every load on a short line can be delivered.
- `continue_check.gd`: plans a line, saves its choices and lays it again from them: the same
  line, much faster; other settings or damaged choices are noticed (`-- --km=40 --seed=1`).
- `fork_check.gd`: valley forks and the other kinds of line, in five parts that can run side by
  side (`-- --part=plan`, `fork`, `lost`, `shuttle` or `lake`): the line alone, saved and laid again;
  taking either side of a fork, the spur and its parcels; carrying on from a spur the line no
  longer has; to the end of a valley line and back;
  round a lake line past where its distances start again.
- `station_stats.gd`: plans the line for 12 seeds and prints how much is in big earthworks,
  the gaps between stations and the cutting at each platform (`-- --km=20 --seeds=1-12 --mountains=1`).
- `build_station.gd`: rebuilds the station placeholders in `game/station/placeholders/`.
- `build_crossing.gd`: rebuilds the bridge and level crossing placeholders in `game/crossing/placeholders/`.
- `title_ride_check.gd`: the title over a saved ride (nothing moves behind the menu, Continue goes on in the same
  scene), the two saves, the New journey card and back (`-- --part=saves|ride|ways`; pictures with `--shots=DIR`).
- `title_check.gd`: builds the title view for each type of mountains (train on the rails,
  trees), eases to a new time of day, and checks the main scene hands the seed and type of
  mountains to the world and the route planner. Leaves the saved settings alone.
- `route_check.gd` also takes `--mountains=N` (a type of mountains, with its valley
  preference) and `--world-seed=N` (the terrain seed; the title screen uses one number for both).
- `title_shots.gd` (needs a display): title screen shots for several choices to
  `user://shots`, `-- --options` for the options card too, `--about` for the About card.
- `build_train.gd`: rebuilds `game/loco.tscn` and `game/carriage.tscn` (overwrites edits;
  keeps the loco's Smoke node). Its header lists what your own train models should have.
- `train_model_check.gd`: the loco and carriage with their placeholders, then with a stand-in
  own engine made in a temporary folder: placeholder removed, wheels and the roll animation
  turn, smoke on SmokeMarker, length from the coupling markers. Puts your models settings back.
- `height_check.gd`: how the valley floors sit against the snow line, steepness, tree and
  ice cover, and spots to start the camera (`-- --size=20000 --step=100`).
- `build_tree.gd`: rebuilds `game/snowy_tree.tres` from `game/snowy_tree.gd`.
- `screenshot.gd` (needs a display, not headless): test shots to `user://shots`;
  `-- --view=name:x:y:z:pitch:yaw` for your own (negative y = metres above the ground),
  `--quick` for less detail, `--train` for the train shots above, `--shot=name:metres:view`
  for your own (view: chase, side, front, above, rails, station, platform, town,
  crossing), `--seed=N --mountains=N --time=N` for the world, `--no-hud`.
- The checks that load the main scene never write your saved journey.

## Credits

The game shows its credits and licences under About on the title screen. They come from
`credits.txt`: add a few lines there for any model, sound, font or picture made by someone else
(the top of the file says how). Godot's licence and those of the libraries in it follow by
themselves, from the engine.

`addons/noise_terrain` is JyveAFK/NoisyTerrain's addon, with one later fix added (see HANDOFF.md; it already builds
the cells in front of the camera first; nothing here depends on the order).
`addons/model_override` is JyveAFK/ModelOverride's addon, copied unchanged; keep it enabled in
Project Settings > Plugins for the Models dock and for exports (see Exporting). The title and
options cards follow JyveAFK/SolarPunkGlider's.
