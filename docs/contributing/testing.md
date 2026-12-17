# Testing

Run these commands from the repository root with the Standard [Godot editor](../install.md#run-from-source) on your PATH.

## Run the checks

```bash
godot --headless --path . --import
godot --headless --path . --script tools/check_content.gd
```

The content check validates the assembled balance and checks arena backdrops, music, gear texture references, and weapon grip points. Run it after adding content or changing resource paths.

The playtest suite exercises campaign saves, combat, and UI. It writes test careers and settings to Godot’s user data directory. On Linux, run it with a fresh temporary directory.

```bash
test_data=$(mktemp -d)
XDG_DATA_HOME="$test_data" godot --headless --path . --script tests/playtest.gd
XDG_DATA_HOME="$test_data" godot --headless --path . --script tests/campaign_journeys.gd
```

The journey checks cover passage timing, save recovery, every championship and each town. For a visual check, omit `--headless` from the journey command and append `-- --capture`. The test writes town and travel screenshots to `/tmp/cinder-campaign-captures/`.

For the same isolated checks on GitHub, use the [Desktop release workflow](desktop-builds.md#build-on-github). For manual play on any platform, use a throwaway save slot.

## Playtest LAN multiplayer

Open the same project revision in Godot on both computers and connect them to the same local network or VPN. At the title screen, open **Multiplayer**.

1. On the host, enter a gladiator name and a lobby name. Choose a **Build cap** to set both players' attribute budgets and eligible equipment. Under **Fight arena**, pick any venue or leave it on **Random arena**. Leave the password blank for an open lobby, or enter a password to share with the guest. Select **Host** to advertise one lobby on all eligible LAN and VPN addresses. The waiting screen shows the IPs you can share.
2. On the guest, enter a gladiator name. Each row shows the lobby name, fight arena, build cap with its league name, host, IP address, and a **Join** button. The list searches the LAN and peers known to the local Tailscale client every 10 seconds. Select **Refresh** to search immediately. If the search misses the host, use **Find by IP** with an address from the host screen. For a locked lobby, **Join** opens the password field.
3. Choose a **Build preset** on the host while waiting. Check that attributes and gear update, while manual edits and **Ready** stay locked. The host gets a toast when the guest joins. The chosen preset should carry into the shared two-minute setup. Switch presets on both machines and check that the same league cap applies and higher-tier gear is unavailable. **Ready** shows the opponent a toast. Ready up on both sides to begin early.
4. Check that the title theme continues in the lobby browser and setup starts the chosen arena's champion music without the announcer. Both players should enter the same arena, with the music still playing through the coin toss and fight. The coin toss winner can choose **Go first** (F) or **Go second** (G). If they take no action for 30 seconds, they go first.
5. Play the duel through the victory or defeat animation. Select **Rematch** (R) on both computers to reopen setup under the same league cap. Check that the next fight uses your edited builds and keeps the fixed arena or draws a new random one. Either player can select **Leave** (L) to return to the lobby list.

The host listens on TCP port `37841` for encrypted gameplay and UDP port `37842` for local discovery. On a private network, allow Godot on those ports if the host's firewall asks.

Run the two-client regression with separate test settings and certificate storage.

```bash
test_data=$(mktemp -d)
XDG_DATA_HOME="$test_data" godot --headless --path . --script tests/lan_multiplayer.gd
```

## Inspect a fighter

In the Godot editor or a debug build, choose **Fighter Inspector** below **Hall of Fame** on the main menu. Press **Esc** or click the home icon to return. Release builds hide this button.

You can also run the inspector directly from a source checkout with a graphical display.

```bash
godot --path . --script tools/inspect_fighter.gd
```

Choose the player, a rival, or a champion. **Idle** shows the selected fighter alone in the opening stance. **Opening** shows the five-space start. **Long reach** shows two spaces. **Close range** shows both fighters one space apart with their elbows tucked in. Try **Town walk** to check the cuffs and soles, then **Attack** and **Block** to check the sleeves and grips.

Drag the timeline to pause, use **Previous** and **Next** to step by 1/60 second, scroll to zoom, and drag to pan. In **Idle** and **Town walk**, pause and toggle equipment to compare the same frame. You can mix equipment on the player or rival and hide individual pieces on any fighter.

The inspector plays synthetic events without opening a save. Use a real bout to check timing with sound, turn changes, and the HUD.

## Practice tournament rounds

Tournament practice is automatic when you run the game from the Godot editor or a debug export. After a defeat, **Next Match** scouts the same tournament round. Your gladiator survives and keeps their gold. Only a win advances the bracket. Release exports and campaign simulations use the standard tournament rules.

## Test a new arena

1. **Enter from the previous league.** Win the preceding tournament, or open a test save that finished it. Check the new arena unlocks, the correct point allocation appears, and a regular rival can be scouted at the opening level.
2. **Try the shop and regular bouts.** Check gear requirements, prices, and that purchases equip the expected item. Play a win and a loss. Verify the rewards, the loss fee, and that another rival can be scouted. At the arena cap, check the XP and gold rules before entering the tournament.
3. **Play the tournament.** Confirm the round order, champion, and result. Close and resume once during a bout and once between rounds. Check both the unlock after a win and the fallen-career path after a defeat in separate test saves.
4. **Test several styles.** Use melee, magic, and hybrid builds at the new cap, and include defensive or charisma builds when those tactics are affected. Record the seeds and loadouts. Use the [simulator](simulator.md) for repeatable batches and fight the champion in the campaign to check its specific tactics and gear. A standalone matchup uses preset fighters, so it cannot by itself establish the champion’s difficulty.
5. **Check the presentation.** Play at a compact and a larger window size. Verify the backdrop crop, camera, movement, weapon and armor alignment, audio transitions, and the results screen. Smoke-test a [desktop export](desktop-builds.md) when introducing or moving assets.

## Test shared code changes

| Changed area | Check |
| --- | --- |
| Turn rules or AI | Replay the same recorded actions and verify legal moves, stamina, and outcomes. Compare before and after with fixed seeds to explain balance changes. |
| Save data or catalog | Resume an unfinished bout from the current save version and check its turns, gear, and rewards. If the save version changes, verify that an earlier slot can be replaced. Inspect the new content in a packaged build when changing discovery or resource paths. |
| Fight screen, HUD, art, or audio | Play a full bout with mouse and keyboard. Confirm that actions unlock after the response, meters update on impact, and the result appears once. Check both window modes if layout changed. |
| Shared header or screen layout | Visit town, all three shops, the character sheet, and the arena lobby and face-off. Check that the header stays aligned and that XP gives way to the tournament status at the level cap. Check the level-up screen in a compact window and at 1080p. |
| Shortcut bindings | Rebind a shared shop tab and a combat action in Settings. Check the new keycaps and behavior in the Armory, Magic shop, and a fight. Restart to check persistence, then restore defaults. Try a combat shortcut during the rival's turn to check that it cannot act early. |
| Magic shop checkout | Fill the spell slots and choose another spell. Use the configured shop navigation keys to change the target slot. Cancel and check that gold and spells are unchanged. Repeat and confirm. Check that only the chosen slot changes and that the price is charged once. |
| Pause or background animation | Open Settings over an active town animation, a spell preview, and an arena fight. Check that the backdrop dims, motion freezes, and underlying controls stay blocked. Close the popup and check that motion continues from the same point. If Settings was opened from Pause, return through **Resume**. |
| Pages or screenshots | Capture the running game at 1920×1080 and 115% UI scale to match the player guides. Use the Amber Ring to avoid later encounters. Save WebP images under `docs/assets/` and check labels, numbers and alt text against each capture. Preview the Markdown, expand the examples and follow the links. |

When a check fails, include the relevant save state or [scenario](simulator.md#reproduce-a-matchup), seed, arena, and Godot version in the report.
