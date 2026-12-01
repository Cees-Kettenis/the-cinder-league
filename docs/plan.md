# The Cinder League development plan

The Cinder League is a free, open-source, turn-based gladiator RPG for Linux, Windows, and macOS. Position, stamina, and timing should let different builds win in different ways. It uses Godot 4 and typed GDScript.

## Campaign

The source has a complete level 1–24 campaign. The first five tournaments open the next arena. Beating Sera Fenward at the Hollowroot Vault completes the campaign. The published Alpha 0.2 covers the first four arenas through the Suncrest Bastion.

| Arena | Levels | Champion |
| --- | --- | --- |
| Amber Ring | 1–4 | Idra Vale |
| Iron Court | 5–8 | Oren Voss |
| Glass Crucible | 9–12 | Veyra Ashglass |
| Suncrest Bastion | 13–16 | Garran Stoneward |
| Crimson Reliquary | 17–20 | Maera Venn |
| Hollowroot Vault | 21–24 | Sera Fenward |

The campaign has three independent saves, shop and loadout progression, resumable bouts and tournaments, and a Hall of Fame. The simulator runs the same duel rules as the game. See [How to play](how-to-play.md), the [combat reference](combat-reference.md), and the [simulator guide](contributing/simulator.md).

### Current priority

Polish the six-arena campaign before starting multiplayer. Use playthroughs to catch unclear fight outcomes, shop or progression friction, awkward animations, and save or resume problems. Keep the player guides in step with the game.

Campaign playthroughs and seeded balance checks are the current baseline. Around 70% wins for most common builds with good play is acceptable. A bad tactical choice can still cost the career in a tournament. Check regular bouts and tournament rounds separately if a fix changes combat or progression. See the [design rules](contributing/design-rules.md) and [testing guide](contributing/testing.md).

## Desktop verification and licensing

- Linux and Windows have been checked in play by the maintainer. Hands-on macOS play is pending. Check launch, controls, graphics, and audio through a bout on macOS when a tester is available.
- The [desktop workflow](contributing/desktop-builds.md) packages all three platforms and smoke-tests the exported Linux game. Native packaged smoke tests on Windows and macOS are still open.
- The original game is [MIT licensed](../LICENSE). The [credits](../CREDITS.md) record the engine and SoundFont, and the packaging script includes their notices.

## Multiplayer

### Local versus

Make versus available from the title screen. Give both players the same stat budget and access to the campaign gear pool, with the same gear requirements and supply limits. The current cap is level 24 and the full campaign stat budget is 240 points. Use those as the starting values for testing versus.

Let both players review their builds, take turns on one computer, and rematch with the same builds or return to setup. Decide whether builds are visible during setup and how to pick the first player. Show whose turn it is and the result of the previous action. Reset health, armor, stamina, spells, and potions on rematch. Test draws, identical builds, extreme stat spreads, and invalid allocations.

### Network versus

Add player-hosted LAN matches using Godot’s ENet peer and the same duel rules as local versus. The early prototype demonstrated one host-resolved turn between two local processes. The playable host and join flow still needs to be integrated into the game.

The host validates both builds and every turn. Bind each connection to a fighter and check the acting player, turn number, action, target, and cost before applying the move. An invalid or duplicate message should leave the match state intact. Keep the action and result messages independent of the transport so another Godot `MultiplayerPeer` can reuse them.

Test full matches, rematches, and disconnects. Check that both players see the same turns, health, winner, and corresponding effects. Run native Linux–Windows, Linux–macOS, and Windows–macOS playtests before calling network versus ready.

## Ideas for later

- Champion-specific moves with a clear tell and a way to respond, such as a once-per-bout armor break.
- A separate hardcore campaign mode, if it offers something beyond the tournament stakes already in the game.
- Steam distribution and lobbies, or internet connections for standalone players on separate networks.
