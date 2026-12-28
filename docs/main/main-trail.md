# Main — trail

What a light is, and the general logic of the path.

Values marked *(prototype)* are defaults to build with. Revisit after using the prototype.

## The path

Horizontal. A character walks along it and lights a light for every finished thing. The woods are dark silhouettes. A light colours the world within its radius. Between lights, it stays dark.

## The character

- Idle: stands just past the last light and its board, at the end of the path.
- Placing: walks from where it stands to the new spot and lights it.
- Not controlled by the player. Tapping it does nothing. *(prototype)*
- Who it is: a small wanderer, black as the night: a big round hood with its peak tipping forward, a long cape to the knees, thin legs in heeled boots, and two big glowing eyes (the near one larger, three quarters to the front) that blink now and then and sometimes glance back. A small lantern hangs at its side. The fire it carries is the fire it leaves: every light on the trail is lit from it. Its lantern gives a faint warm light that walks along. No name, no story, no customization. *(drawn in code)*
- How it moves: the gait follows the speed, from a walk to a light run. Over the usual gap between lights (~3 screens in at most 7 s) it runs lightly; that is the honest pace for its size. Feet stay put on the ground while they carry it, the body leans and bobs with the steps, the cape streams back the faster it goes and moves a beat behind, the lantern swings. Turning, it swings round through a front view (both eyes, the lantern before it) rather than flipping. Standing, it breathes, the cape stirs, and every quarter of a minute or so it turns to look back at the last light for a couple of seconds. *(prototype)*

## A light

One receipt, drawn on the trail. Every receipt has exactly one light; no receipt, no light.

## Which kind of light

Picked at random when the light is placed, then stored with the receipt. It never changes after that, also when the receipt is edited.

The pilgrim's marks: every light is something the wanderer made or left on the way. One family of materials (wood, iron, stone, glass, canvas) and one light, warm fire. Drawn as dark silhouettes; only the fire glows. Sized against the character: a lantern post nearly twice as tall, a tent a little taller. Rarer marks took more work. *(prototype)*

| Light               | What it is                                                          | Rarity           | Weight *(prototype)* |
| ------------------- | ------------------------------------------------------------------- | ---------------- | -------------------- |
| Lantern on a stake  | A split stake with a lashed crossarm, a hurricane lantern on a hook. | Extremely common | 32                   |
| Candle in a jar     | A jar with a burning candle, set on a cut stump.                    | Uncommon         | 8                    |
| Lantern on a branch | A dead tree reaching over the path, a lantern on a rope from its arm. | Extremely common | 29                   |
| Lantern on a cairn  | A cairn of flat stones, the kind that marks a trail; a lantern stood on top, its light on the tops of the stones. | Common | 12 |
| Campfire            | Burned down a while: split logs fallen in, a low bank of stones, flames rising from behind them, embers drifting up. A log to sit on. | Uncommon | 8 |
| Tent                | A ridge tent lit from inside through the canvas, door tied open.    | Rare             | 5                    |
| Ice lanterns        | Two lanterns of ice on a bank of packed snow, the way they make them up north: thick walls of cold ice round a hollow that glows, the light spilling over the broken rim. | Rare | 4 |
| Jar of fireflies    | A jar set down on a mossy stone, the lid off in the grass: fireflies drifting and blinking inside, a few rising out into the dark. The one light that is not fire: a rare surprise. | Extremely rare | 2 |

Earlier sets are no longer picked; lights already placed with them still draw. The rest of the first set (lamp, torch, shrine, stone), and "the forest wakes up" (fireflies, mushrooms, moss, bellflowers, will-o'-the-wisp, hollow tree). The forest lights may come back later as very rare surprises among the pilgrim's marks.

Weights add up to 100, so they read as percent.

**Rules for rare and extremely rare:**

- After a rare or extremely rare light, the next **5–10** lights (random, picked when it is placed) are common or uncommon only.
- The next rare or extremely rare after that cannot be the same kind as the last one (when there is more than one rare kind to choose from).
- The rules apply when a light is placed. Deleting a receipt can bring two rares closer; that is fine.

## Order and position

- Lights are ordered by finished time, oldest first. Newest is at the end of the path.
- Position comes from the order and the gaps, not stored.
- A small offset (± 10 % of spacing, along the path) comes from the receipt id, so a light always lands in the same spot. *(prototype)*
- Deleting a receipt removes its light. The lights after it move back. Editing changes nothing.

## Spacing and gaps

- Spacing between lights on the same day: tied to the furthest zoom out, so that even zoomed all the way out only one light is in view (about 3 screen widths at zoom 1, 0.8 of the view at the furthest zoom). Each new light is a short journey, not a step; the walk takes at most 7 s (about the natural pace for one spacing). *(prototype)*
- Days without a light make the gap longer: + 0.5 × spacing per empty day. *(prototype)*
- **The gap is capped at 3 × spacing**, however long you were away. A month off is a longer stretch of dark path, not a walk to the horizon. *(prototype)*
- Radius: under half the spacing, so dark gaps stay between lights. Each kind has its own radius within that. *(prototype)*
- Only lights near the screen are drawn.

## Placing a new light

After the note step (saved or skipped):

1. The tag filter clears.
2. Camera eases down to the character at the end of the trail (~1 s). If the trail view was left somewhere else, the camera is simply back at the character while the woods are still below the screen. *(prototype)*
3. The character sets off gently and walks to the new spot. The camera eases onto the character and keeps it just left of the middle, so the way ahead shows. Near the end the camera brakes evenly and stops when the character stops, already framing the new light with the character by it: no running past and back. The character walks at an unhurried pace; over a long gap it speeds up, so the walk never takes more than ~7 s. *(prototype)*
4. The character turns to the spot and holds its lantern up towards it; a small flame leaves the lantern and flies over in an arc, trailing sparks. Where it lands the light catches, with a burst of sparks, and colour spreads to its radius (~1 s). The character lowers the lantern, looks at the light a moment, and turns back to the way ahead. *(prototype)*
5. Main, idle, trail view. The new light takes one slow breath (its glow swells and settles, ~2 s), so it shows it is there to tap. *(prototype)*

## Camera on the trail

- Vertical: two stops, timer view and trail view, about 4 screens apart: the way down is a journey through empty sky, past clouds, with the layers arriving one by one. Pull or flick and it glides to the stop you pulled towards (a soft glide, no bounce: ~1.2 s down to the woods, ~0.45 s back up to the clock). *(prototype)*
- Horizontal: trail view only. The middle of the screen can go from the first light to a little past the character. At rest the last light and the character by it share the middle (when that is wider than the screen, as with the tent zoomed in, the character stays on it). Zoom is about the middle, so zooming keeps that framing. *(prototype)*
- Edges: past the end of the trail the view stretches a little, ever less, and springs back on release; a hard flick goes no further out. A finger trembling against any edge (also pulling up at the woods, below which there is nothing) does not shake the view: it moves only once the finger comes back. A flick carries on at the finger's speed at any zoom. *(prototype)*
- Panning down from the timer: the trail view is where you last left it. First time: the end of the trail.
- Locked while a session runs.

## Tag filter

- Shared with List. **All** by default.
- Matching lights look as usual. Others dim: no colour, no glow, just a faint shape.
- Dimmed lights can still be tapped, read and opened.

## The board

- Every light has a small wooden board past it (on the right; the character, idle at the last light, stands just past that board). It only marks that something got finished here: no text (labels can be long; a tap on the light shows them over it). *(prototype)*
- Dark wood. Its own light warms it a little, towards the light; in the dark it is a silhouette like the rest.
- Appears with its light, when the light is lit. Dims with the light under the tag filter.
- Tapping the board works like tapping its light.

## Tapping a light

- Reads it: what got finished there is written in the air over the light, as the clock writes what a session is for. On top, in small caps, the day and the tag (TODAY · WORK); under it the line itself, up to three lines. A small flat diamond in the light's own colour sits under the words, over the light. A little night gathers behind them, so they read over trees and mountains. They rise a few dp as they fade in, and the light burns a little brighter while it is read. *(prototype)*
- Tapping the light again, or its words, opens Detail for that receipt. A tap anywhere else, going up to the timer, or a session starting puts the words away. *(prototype)*
- Idle only.
- The tap area is at least 48 dp around the light, even when the light is smaller.

## Empty trail

First launch: dark woods, the character at the start of the path, no lights. It stands half a spacing before the spot of the first light, so the first light is a short journey too. *(prototype)*

## Rendering *(prototype)*

Dark silhouette layers. One language throughout: straight edges and flat facets. High on the right hangs the moon: a pale flat disc with a few soft grey facets for its seas and a wide cold glow. On the way down from the sky it rises from below the timer view to its place over the far mountains. Far back, big mountains: each its own shape, its right flank lit by the moon, the tall ones with snow above a ragged line. In front of them lower mountains, now and then with something built on top: a castle, a ruin, a chapel or a homestead, on a hilltop levelled for it (as wide as the building, the slopes running on from its ends, so it stands on the hill itself and not on a hill of its own), in the mountain's own dark tone, its faces to the moon lit, one or two windows warm. The first hill past the start always has a castle; after that they come by chance, about a dozen lights apart, never two side by side. A hill with one is always high enough to show over the forest. Then a band of small spruces at their foot and the forest by the trail: tall stylized spruces (a sharp tip, tiers cut as a drooping sawtooth) whose trunks stand in dense fog, and in front of it a few big spruces closer to the trail, far apart, their bare trunks rising out of the fog. Then the path the wanderer walks on, with now and then a big spruce (about one every two to three screens, never by a light) and stones and stumps between. Light falls on what is near it and fades with depth: the path and what stands on it take most of it, the near spruces and the forest by the trail less, the rest none. The fog lies between the forest and the path: the trunks sink into it, and a light glows in it. Inside a light's reach, the edges of silhouettes that face it catch a thin line of light (rim light): the character, the light object, its board, the trees and stones on the path and the top of the path. That is what ties the wanderer, the light and the scene together.

**Nights.** Always night, but not always the same one. Five nights, one picked at random each time the app opens (never the one it was left on; coming back after half an hour away counts as opening it): **Indigo** (dark indigo under a dusky violet horizon), **Fjord** (deep sea-blue, a cold petrol horizon, a small moon high up), **Heather** (plum under a heather-rose horizon, a big moon low over the hills), **Frost** (clear steel blue, the horizon pale with cold) and **Ember** (navy above, the last of the dusk glowing copper along the hills). A night is its sky, its moonlight, and where its moon hangs and how big (always on the right, where the mountains' lit flanks face); the woods, the fog and the clouds are mixed from the sky's horizon, so they follow. The lights, the wanderer and the text stay the same in every night. Tapping the moon goes on to the next night, the sky, the woods and the moon going over together in about a second and a half. A new night after a while away comes over the same way.

Big trees grow right by the path, about one every two screens, never next to a light or its board, so the wanderer walks among trees, not in front of a backdrop. Small stones and stumps lie along the path. The path rolls gently, but under each light, its board and the spot where the wanderer stands it eases into a level stretch, so nothing hangs off a slope. Big trees and stones stand on the lowest ground under them; the path hides what sinks in.

One level of detail for everything: silhouettes with few, firm lines; no hairline detail.
