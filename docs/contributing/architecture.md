# Architecture

See [Contributing](../../CONTRIBUTING.md) for setup and [Testing](testing.md) for checks.

## Where things live

| Location | Responsibility |
| --- | --- |
| [content/arenas/](../../content/arenas/) | Arena definitions, level caps, rivals, tournaments, backdrops, town layouts, and local music |
| [content/journeys/](../../content/journeys/) | Campaign text, travel paintings, and passage scores |
| [content/gear/](../../content/gear/) and [content/spells/](../../content/spells/) | Gear definitions, sprites, spell effects, and cast sounds |
| [content/balance.json](../../content/balance.json) | Shared rule values, action costs, movement distances, and non-gear items |
| [game/catalog/](../../game/catalog/) | Discover content, assemble and validate balance profiles, and build fighters and loadouts |
| [game/campaign/](../../game/campaign/) | Save slots, shopping, scouting, experience, rewards, and tournament progression |
| [game/combat/](../../game/combat/) | Duel rules, fight scene, HUD, arena rendering, and rig and armor placement |
| [game/screens/](../../game/screens/) and [game/audio/](../../game/audio/) | Screen navigation, menus, shops, display settings, and shared music and sound |
| [game/simulation/](../../game/simulation/) and [tools/](../../tools/) | Headless simulation, content checks, and desktop packaging |
| [tests/playtest.gd](../../tests/playtest.gd) | Save, progression, battle, and UI regressions |
| [tests/campaign_journeys.gd](../../tests/campaign_journeys.gd) | Story timing, save recovery, and town arrivals |

## Screens, themes, and input

The [screen controller](../../game/screens/cinder_league.gd) routes navigation and rebuilds the shared screen shell in `_page()`. Its `_status_bar()` keeps character level, gold, XP or tournament status, and the arena name in the same place across town, shops, the character sheet, and the arena lobby and face-off. Creation and level-up use the same shell with fewer actions. Change the shared header there.

[ShopView](../../game/screens/shops/shop_view.gd) defines the arena palettes and shared styles for cards, buttons, and keycaps. The [character view](../../game/screens/character/character_view.gd) renders the character sheet, and the [arena view](../../game/screens/arena/arena_view.gd) renders lobby choices and the face-off comparison. The [fight scene](../../game/combat/fight_screen.tscn) has its own [battle HUD](../../game/combat/battle_hud.gd). After settlement, the screen controller adds the result announcement and reward bar to that scene.

The screen controller owns shortcut defaults and saves custom bindings in `user://settings.cfg`. The first three shop tab bindings are shared by the Armory and Magic shop. Combat has its own binding context. The [fight controller](../../game/combat/fight_screen.gd) maps keys to the HUD buttons so keyboard and mouse follow the same action checks. Spell keys follow the order of prepared spells in the combat dock and stay assigned after a spell is spent.

Pause and Settings share a popup that dims the scene, pauses the scene tree, and blocks fight input. The popup stays responsive while the game is paused. Closing it restores the previous pause state and releases the fight input block. [Stage](../../game/combat/stage.gd) drives the animation clocks for gear previews, town, and the arena. The [town](../../game/screens/town/town_ambience.gd) and [arena](../../game/screens/arena/arena_ambience.gd) ambience draw from those clocks, so the ambient motion freezes and resumes with the stage.

In the Magic shop, the screen controller manages slot selection and confirmation in the Prepared loadout panel. The [campaign](../../game/campaign/campaign.gd) owns the purchase and save. Selecting a destination leaves the loadout and gold alone until confirmation. If saving a prepared spell fails, the campaign restores the previous slots and gold.

The campaign saves a chapter ID and passage number alongside the victory. [JourneyView](../../game/screens/journey_view.gd) handles the reading clock, travel animation and music. On arrival the controller checks for an earned level before opening town. Saves without a pending journey continue normally.

## Follow a turn

```mermaid
flowchart LR
    Content["Arena and gear files"] --> Catalog["Content catalog"]
    Catalog --> Data["Validated balance profile"]
    Data --> Campaign["Campaign"]
    Campaign --> Fight["Fight controller"]
    Fight --> Duel["Duel rules"]
    Sim["Simulator"] --> Duel
    Fight --> Stage["Stage, HUD, and audio"]
    Fight --> Save["Campaign save"]
```

The [campaign](../../game/campaign/campaign.gd) creates a snapshot when the player enters a bout. It freezes the fighters, combat rules, equipment, seed, and rewards. The [duel engine](../../game/combat/duel.gd) validates and resolves each move. The [fight controller](../../game/combat/fight_screen.gd) records the resolved turn before starting animation. When the [stage](../../game/combat/stage.gd) signals contact, the controller updates the HUD and plays the impact sound. The simulator calls the same duel engine directly.

## Saves and deterministic results

Continuing an unfinished bout rebuilds its starting state and replays the accepted actions against the saved seed and rule snapshot. AI choices have their own random stream so replaying just the actions reproduces the combat rolls. Rival appearance also uses a separate stream.

Keep existing item IDs, categories, and armor slots stable. Append new arenas in order because saves store the arena index and tournament seeds depend on it. The balance loader also handles legacy fields, such as older lunge rules, when reconstructing a saved fight or loading an old override. If you change a shared rule, verify a fresh bout and an unfinished save made before the change.

Arena and gear additions start with their content folders. The [content catalog](../../game/catalog/content_catalog.gd) discovers them and builds one profile for the game and simulator. Follow [Add an arena](add-an-arena.md) for the file naming and progression rules.
