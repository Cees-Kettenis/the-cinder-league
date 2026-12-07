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

### Where players can join

Use one **Multiplayer** menu in both modes. The lobby browser, **Host** and **Join** buttons, build setup, fight, and rematch screens are shared.

| Launch | Lobby browser | Match connection |
| --- | --- | --- |
| Godot editor or standalone game | Lobbies on the local network. Show the host’s LAN address alongside the lobby name. | Secure WebSockets over TLS to the host’s computer. Works without an internet connection. |
| Steam launch with Steamworks available for this game’s App ID | Steam lobbies worldwide. Show the host’s Steam name. | Authenticated peer-to-peer connection through Steam Datagram Relay. |

Use the launch context and successful Steamworks initialization to select the Steam path. If Steam is unavailable, the LAN path is available in the same menu. Steam provides discovery and relay. The host’s game runs the fight in both modes. These are casual matches, and fair play still depends on the host running the game’s rules. [Steamworks initialization](https://partner.steamgames.com/doc/api/steam_api#SteamAPI_Init) · [Worldwide lobby search](https://partner.steamgames.com/doc/api/ISteamMatchmaking#ELobbyDistanceFilter) · [Steam Datagram Relay](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)

### From lobby to rematch

1. **Host.** Enter a lobby name, choose the highest league for both builds, and optionally set a password. Pick any fight arena or let the lobby draw from the full arena list before setup. The lobby browser shows the chosen arena, level cap, host, address, lock status, and a **Join** button. The host occupies the first seat.
2. **Join.** Select a lobby and press **Join**. A locked lobby asks for a password. The host checks compatibility, credentials when required, and seat availability over the secure connection before assigning the second seat. The host waits in setup and sees the guest’s name when they join.
3. **Get ready.** The server unlocks build editing and starts a shared two-minute countdown when both setup screens are ready. Both players use the selected league’s level cap, attribute budget, and equipment pool. Start with a valid preset. Each player can reallocate all points and change their weapon, armor, spells, and potion. Show each player their own draft and the other player’s Ready status. Reveal the locked builds at the fight screen.
4. **Lock builds.** The server keeps each player’s most recent valid draft. **Ready** validates and locks that draft. When both lock, or when the timer runs out, validate both builds again and start the duel. At timeout, use the last valid draft or the starting preset for each player.
5. **Coin toss.** Load the arena selected for setup on both players' screens. Its instrumental champion track keeps playing through the toss and the fight. The server flips a coin and only the toss winner can choose who starts. The toss winner starts by default after 30 seconds. A rematch flips again and keeps a fixed arena or draws a new one before setup.
6. **Fight.** Play one duel under tournament rules, including knockouts, ring-outs, and fresh supplies. An exact tie at the turn limit is a draw. Show whose turn it is and what the last action did. Use separate versus gladiators with no campaign XP, rewards, or losses.
7. **Rematch or leave.** Play the result animation and audio in the arena, where both players can vote to rematch. Two yes votes keep the connection open and start another two-minute setup. Ready status resets and either player can redo their entire build. Each rematch uses a new match ID, fresh combat resources, and fresh turn tokens. A decline, disconnect, or expired vote closes the session and returns both players to the lobby browser with a clear status.

### LAN encryption and lobby access

- Generate a host key and self-signed certificate per installation. Keep the private key on the host’s machine. Godot handles the TLS handshake and derives traffic keys per connection. [Godot Crypto](https://docs.godotengine.org/en/stable/classes/class_crypto.html) · [Godot TLS options](https://docs.godotengine.org/en/stable/classes/class_tlsoptions.html)
- Keep public LAN discovery limited to connection metadata, including the host’s local endpoint and public certificate. This is the cleartext discovery step. Use the source address of the announcement and restrict discovery and hosting to the local network. Fetch the lobby name, lock status, and seat count over TLS. Treat a new listing as unverified until the player chooses to join it. Apply size and frequency limits to discovery as well as connected traffic.
- **Join** for an open lobby, or **Submit** for a password-protected one, is the first-use trust decision. Use the selected listing’s certificate as the trust anchor for TLS and remember it after a successful handshake. The guest gets no separate certificate prompt. For a known host, silently compare the saved identity before connecting. If it changes, stop the connection and show an error. A first-time join trusts the LAN lobby the player selected, which fits the friends-on-LAN use case. [Godot secure WebSockets](https://docs.godotengine.org/en/stable/classes/class_websocketmultiplayerpeer.html)
- Send lobby passwords only after the secure channel is established. Check passwords on the host, keep them out of listings and logs, and limit failed attempts. Count a guest as joined only after the password, game compatibility, and seat checks succeed. Check them in one server operation so competing joins cannot claim the same seat.
- Use Steam’s authenticated peer identity and encrypted relay for Steam matches. Use minimal Steam lobby metadata for browsing. Keep seat requests, passwords, builds, votes, and turns on the authenticated game connection. If the connection cannot be authenticated and encrypted, joining fails.

### What the match server owns

Run the match server inside the host’s game. The host’s UI sends requests locally and the guest sends them over the network. Both use the same validation and combat code. Keep the lobby and duel protocol independent of the LAN and Steam transports so the same flow can run in Godot tests and accept either connection.

- **Requests.** Accept a fixed set of message types, including join, acknowledge setup, submit build, ready, take turn, rematch vote, and leave. Each type has fixed fields, size limits, and a handler. Decode messages as plain data. Check the sender’s seat from the connection, match or lobby ID, phase, and ordering. A request cannot select a function to run or provide its own seat or combat result. Both clients also validate the type, fields, and ordering of messages they receive.
- **Builds.** Require the selected league’s full point budget in whole, nonnegative points across the seven known attributes. Resolve submitted weapon, armor, spell, and potion IDs using the match’s equipment catalog. Check each item’s category, slot, level and stat requirements, spell capacity and uniqueness, and the one-potion limit. The server derives level, health, armor, stamina, damage, and charges from the validated build. Compare protocol and rules versions and confirm the advertised league before starting setup. Validate on submission and Ready, and revalidate both locked builds at the start of every duel, including rematches.
- **Turns.** Issue a fresh single-use token only to the active seat. A turn request supplies the current match ID, token, and requested action. Verify that it is the sender’s turn and that the action is legal for the current range, stamina, available charges, and status. Validate, resolve, consume the token, and advance the turn in one operation. Rejected requests leave the turn, resources, and random state intact. Send the authoritative result to both clients for the existing animations and HUD.
- **Lifecycle.** The server owns the setup deadline, Ready locks, arena selection, coin toss, results, and rematch votes. Rate-limit requests and cap pending connections, message sizes, and queues. Close the session on disconnect or leave, release the host listener and lobby listing, and discard the match state. A delayed request from an earlier duel cannot affect its rematch.

Reuse the [catalog](../game/catalog/data.gd), [duel rules](../game/combat/duel.gd), and the [fight screen’s presentation](../game/combat/fight_screen.gd). Move campaign-specific turn selection and save writes behind the campaign flow so the versus screen can render the same battle without using campaign saves. Keep same-machine versus on the roadmap using the same server and setup rules.

### Implementation and verification

1. **Match server and protocol tests.** Implement the match phases, validation, deadlines, authoritative turns, and rematch flow. Exercise two clients locally in Godot. Cover exact-budget builds, equipment in the wrong slot, spells the fighter cannot prepare, locked-build edits, two competing join requests, and invalid requests in each phase.
2. **LAN vertical slice.** Add the shared lobby screens and secure LAN connection. Test with Steam closed from two Godot instances, then two machines on the same network. Verify open and locked lobbies, bad passwords, the automatic first join, refusal when a known certificate changes, and rejection of a plaintext connection. Play a full fight and rematch with both players changing builds. Check that both see the same turns, resources, and result.
3. **Regression and disconnect checks.** Submit two attacks for the same turn, then replay the duplicate on the player’s next turn and after a rematch. Only the original valid action may resolve. Check wrong-seat and out-of-phase requests, forged combat fields, and malformed messages in either direction. Check disconnects during setup, combat, and rematch. Re-run campaign saves, resumed bouts, and the simulator to check the shared combat changes.
4. **Optional Steam integration.** Once Steamworks access and a game App ID are available, plug Steam discovery and relay into the same match server and UI. Test with two Steam accounts on different networks, including open and locked lobbies, rematches, and lost connections. Verify Linux, Windows, and macOS pairings for the supported Steam release.

## Ideas for later

- Champion-specific moves with a clear tell and a way to respond, such as a once-per-bout armor break.
- A separate hardcore campaign mode, if it offers something beyond the tournament stakes already in the game.
- A separate headless server for matches that need a neutral host.
