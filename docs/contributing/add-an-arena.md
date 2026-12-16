# Add an arena

Start with a working arena such as [Suncrest Bastion](../../content/arenas/suncrest-bastion/arena.json). Create a new folder in [content/arenas](../../content/arenas/) with a short, lowercase, hyphenated name.

```text
content/arenas/your-arena/
  arena.json
  backdrop.webp
  backdrop-compact.webp
  fight.ogg
  town/
    backdrop.webp
    backdrop-compact.webp
    ambience.gd
    theme.ogg
```

## Define the league

1. Set `order` to the next zero-based index. Hollowroot Vault is order 5, so the next arena is order 6. Existing saves depend on the earlier indexes.
2. Set the arena’s name, description, level cap, gold, XP, and rival gear unlock level in `balance`. The opening level is one above the preceding cap. Supply one increasing value in `xp_levels` for every level in the new arena. For a level 25–28 league, that means four values, each above the existing level 24 threshold.
3. Add regular `opponents` and ordered `tournament` rounds. Include a regular rival available at the opening level. Each opponent has a `name` and a `style`. Use `point_multiplier` for a deliberate change in difficulty and `tactics` when a build should fight with a different strategy. Mark the champion with `boss: true`. Champions can specify a complete `stats` allocation.
4. Add the two backdrops and the fight track with the filenames above. Use the same composition and crop for both backdrops. The compact version is up to 1280 pixels wide and is used when the window’s longest edge is 1366 pixels or less. Larger windows use the full-size artwork, scaled to fit.

The content catalog discovers the folder by convention. The arena file holds its own enemies and progression values. Build each league with the existing gear, spell effects, and fighter rig. Shared move rules live in [the balance file](../../content/balance.json).

For background movement, add an optional `ambience.gd` beside the backdrops. The [Glass Crucible layout](../../content/arenas/glass-crucible/ambience.gd) shows how to place cloth, flames, lamp glows, and spectator routes using coordinates measured on the painting at 1,000 pixels wide. Set walkway endpoints along the top of a railing. Check the anchors in the arena lobby and with the fight camera panned to each side.

For hanging cloth, add a pair to `BANNERS`, such as `[Rect2(397, 67, 36, 89), 23]`. The rectangle runs from the hanging rod to the lowest point of the hem. The second number sets the depth of the V cut in pixels. Use a negative depth for a pennant with a point in the middle, or zero for a straight edge. Leave space around the outline for the moving hem.

For curved fabric, trace the top and bottom of each drape using the `DRAPES` columns in the [Suncrest Bastion layout](../../content/arenas/suncrest-bastion/ambience.gd).

The [Crimson Reliquary](../../content/arenas/crimson-reliquary/) also uses `SMOKE` anchors. Its `fight_camera_y` value of `1.0` aligns the bottom of the camera crop with the bottom of the painting so the fighters stand on the floor.

The [Hollowroot Vault layout](../../content/arenas/hollowroot-vault/ambience.gd) uses `DRIPS` pairs to place falling water and pool ripples. The `flooded_pits` setting gives the existing ring-out pits a water surface.

The arena’s `fight.ogg` plays continuously from the lobby through the regular face-off and bout. All leagues use the same victory and defeat themes from `game/audio/music/`.

## Connect the journey and town

Add a folder in [content/journeys](../../content/journeys/) with the same ID as the arena. Use the [Iron Court story](../../content/journeys/iron-court/story.json) as a guide. Give the victory, journey and arrival 20 seconds each. Set the travel path in fractions of the painting width and height. Check that the fighter stays on the road. Each passage needs a separate music cue at least as long as the text stays on screen. Update the opening goal and ending when adding another championship.

Measure the four storefronts and the local worker's route on the 1536 by 1024 town painting. See the [Iron Court layout](../../content/arenas/iron-court/town/ambience.gd) and [local animation code](../../game/screens/town/venue_town_ambience.gd). Set Loop on the town theme in Godot. The [score renderer](../../tools/compose_journeys.py) uses FluidR3 to create the travel cues and the five later town themes. Rendered audio is included in the game.

Use the arena's `GATE` in `ambience.gd` to frame the combat painting inside the town entrance. Trace `opening` around the visible space in the 1536 by 1024 town image, leaving the doors and people in front. Set `projection` to the rectangle of the entire arena painting and `fade` to the two heights where the floor blends into the threshold. Enable mipmaps on the compact backdrop. The [Glass Crucible](../../content/arenas/glass-crucible/ambience.gd) has a simple example.

## Give the champion a presentation

Use [Suncrest Bastion’s champion](../../content/arenas/suncrest-bastion/champion/champion.gd) as a template. Put the champion’s presentation in the arena’s `champion/` folder. Match the name in the tournament roster and keep the epithet separate. Write a short paragraph of lore for the face-off and a scouting tip for the expanded stats.

The standard loadout selector equips champions from their roster style, level, and stats. Set those values so the champion qualifies for the weapon and armor that match their artwork. In `champion.gd`, select a complete armor family from [the gear catalog](../../content/gear/armor/) and set the signature weapon’s grip and striking point. A dedicated family such as [Quarry Watch](../../content/gear/armor/quarry-watch/armor.gd) uses the same joints and meshes as other armor. Check the full set in the face-off and during movement, strikes, and guards.

The champion’s `fight.ogg` starts at the face-off and carries through the fight. Set its loop offset after the opening phrase. Add an optional `announcement` audio path in `champion.gd` to play a spoken introduction once over the theme, as [Idra Vale](../../content/arenas/amber-ring/champion/champion.gd) does.

## Add gear

- In [content/gear/armor](../../content/gear/armor/), put each set’s textures beside its `armor.gd`. For player gear, start the item ID with the set folder name and an underscore. The [Court set](../../content/gear/armor/court/armor.gd) shows both shop stats and fitted armor layers. For a rival look, set `RIVAL_LEVEL` and `RIVAL_ORDER`. Keep the order of existing sets stable for seeded looks.
  - Trace the front of each opening so the body shows inside the gear. For trousers, `waist` gives equally spaced texture Y values across the first mesh row, with the middle sample at the seam. With a chest piece equipped, the top rows tuck under its hem. For boots, each `openings` entry gives the texture X range in `span` and equally spaced Y values in `lip`. Keep the samples above the second mesh row.
  - Fit a closed helmet's `visor` with the slit center X and Y in base fighter pixels, then its slope and height. Omit it if the artwork includes the face. For a bare off hand, `wrist` gives the mirrored bracer's rim center X and Y in the rest pose, then its slope and width multiplier. If the mirrored plate curves toward the torso, set `forearm_bow` to the sideways correction in base fighter pixels at mid-forearm.
  - A complete plated sleeve replaces the painted arm. Set `bracer_lip` to the two endpoint coordinates and the inward curve depth in texture pixels. For a narrow or off-center bracer, set `profile` on the elbow section to the width multiplier and the offset across the forearm in rig units. Set `glove_cuff` to the center of the gauntlet opening. For a different fist pose, set `palm` on the wrist section to the grip X and Y in texture pixels and the rotation in radians for a blade. The fingers rotate around this point for a blunt grip. Compare the fingers to the bare fist with the same loadout. If the glove shows the inside of the cuff, give `glove_lip` its top and bottom Y values followed by evenly spaced X samples along its near edge. Check both ends of the cuff when the wrist turns and inspect the upper sleeve without a shield. See [Suncrest](../../content/gear/armor/bastion/armor.gd).
  - If a shin plate shows a second rim inside a boot, set `tucked_shins` to the last visible source row on each leg. The renderer uses the full trouser mesh when the boots come off.
  - Use the [Fighter Inspector](testing.md#inspect-a-fighter) with and without the shield. Mix trousers and boots, turn the chest plate off to see the belt, and step through a lunge to check the thigh plates.
- In [content/gear/weapons](../../content/gear/weapons/), use a hyphenated folder and the corresponding underscore item ID. Include `weapon.gd`, `player.webp`, and `rival.webp`. Specify the grip and striking point in source-sprite pixels. Blades use the Glass sabre pose with a 10° forward lean. Maces and hammers use a lower, slanted grip. If the striking point is off the shaft’s centerline, add a `handle_top` point on that line. See [Kilnfall](../../content/gear/weapons/kilnfall/weapon.gd).
- Assign new shop items a level and stat requirement that match the intended league. Check that a fighter can buy and equip useful upgrades on reaching the cap. See the [design rules](design-rules.md) for art, combat, and audio decisions.

Run the [content checks and arena playtest](testing.md#test-a-new-arena) before submitting the change. Add any guide screenshots under `docs/assets/`.
