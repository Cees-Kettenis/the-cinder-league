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

Run one match server inside the host’s game. The host’s UI submits requests locally, and the guest submits them over the network. Both paths use the same match rules and validation.

Use the same lobby browser, **Host** and **Join** buttons, setup screen, fight screen, and rematch controls in either mode. Standalone and editor launches discover and host lobbies on the local network. A Steam launch with Steamworks initialized for the game’s App ID can discover lobbies worldwide and use Steam Datagram Relay. Build and test encrypted LAN first so multiplayer works without Steam or an external service.

#### Match flow

1. The host creates a two-player lobby. Once both players are connected and game versions match, the host starts setup.
2. Both players get two minutes to allocate 240 points and equip a level-24 gladiator. Start each player with a valid preset. **Ready** locks a build. Start when both lock or when time expires, using each player’s last valid build.
3. Play one duel under tournament rules using separate versus gladiators. Randomize who goes first in the first duel and alternate on rematches. An exact tie at the turn limit is a draw.
4. Two rematch votes return to the lobby for another setup round. A decline, disconnect, or vote timeout closes the session and returns the players to the lobby browser.

#### Connection and command validation

- Require verified TLS for every LAN match connection. The host keeps the private key. Share its certificate fingerprint and a one-time seat token through a private invite. Verify the fingerprint before sending the token. LAN discovery advertises only lobby details and connection information. Require an authenticated Steam identity and encrypted relay connection on the Steam path.
- Accept only the match requests the game needs, such as joining, submitting a build, marking ready, taking a turn, voting for a rematch, and leaving. Define the permitted fields and value limits for each request. Decode them as data and route each accepted message to a fixed handler.
- Get the sender’s seat from the authenticated connection. Check that each request belongs to the current duel and phase. Validate builds against the shared stat budget and local equipment catalog. The host calculates damage, costs, and outcomes from its own combat state.
- Issue a fresh, single-use turn token to the active seat. Accept a move only from that seat with the current token and only if the existing duel rules allow it. Validate the move, apply it, and advance the turn as one server operation. A rejected request leaves the token, turn, health, armor, stamina, and random state intact.
- Rate-limit requests, cap message sizes, and reject unknown, malformed, duplicate, and out-of-order requests before they can alter match state.

Test a fight and rematch on two LAN machines with Steam closed. Verify that a certificate mismatch or reused invite cannot join, and that unknown actions, invalid builds, wrong-seat requests, and duplicate turns leave the duel intact. Check disconnects during setup, combat, and rematch. For Steam, repeat the flow across separate networks and verify that both players see the same turns and result across the supported desktop platforms.

Submit two attacks for the same turn and verify that at most one resolves. Send the duplicate again after that fighter’s next turn begins and after a rematch starts. Only a legal action with the current duel and turn token can advance the fight.

## Ideas for later

- Champion-specific moves with a clear tell and a way to respond, such as a once-per-bout armor break.
- A separate hardcore campaign mode, if it offers something beyond the tournament stakes already in the game.
- A separate headless server for matches that need a neutral host.
