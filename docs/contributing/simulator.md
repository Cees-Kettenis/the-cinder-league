# Simulator and balance profiles

The simulator uses the same duel rules as the playable fight. Open pause on the title screen, then choose **Settings → Simulator** to pick fighter presets, a level, seed, and number of bouts. Run regular bouts, death matches, or a campaign. The results include a turn-by-turn trace for the first bout.

## Run a matchup or campaign

From the repository root:

```bash
godot --headless --path . --script tools/simulate.gd -- --left=hybrid --right=mage --level=4 --bouts=20 --seed=42
godot --headless --path . --script tools/simulate.gd -- --left=weapon --right=guard --level=16 --bouts=100 --seed=42 --death-match
godot --headless --path . --script tools/simulate.gd -- --campaign --left=weapon --bouts=75 --seed=42
```

The terminal outputs JSON after Godot’s startup banner. Matchup batches advance through consecutive seeds. They use regular rules by default, with a possible draw at the turn limit. A campaign reproduces the rival draws, shop choices, and fight rolls for the selected seed and player strategy. Each campaign row records whether it was a tournament match and the career’s arena after settlement.

| Preset | When to use it |
| --- | --- |
| `weapon`, `guard`, `mage`, `skirmish`, `charisma`, `hybrid`, `all_attack`, `brute` | Compare standard builds at the same level. |
| `keepaway_mage` | Exercise a mage who retreats when pressed. |
| `melee_hunter` | Exercise a weapon fighter who closes on casters and budgets stamina for follow-up swings. |
| `adaptive_hybrid` | Exercise a hybrid who switches tactics as the matchup changes. |
| `fast_melee` | Exercise the hunter tactics with more Stamina. At level 4 this trades two Vitality for two Stamina compared with Melee Hunter. |

A matchup with `--death-match` applies tournament combat rules to the chosen builds. Use a campaign or a live test career to face a particular arena champion.

## Compare decision quality

In **Settings → Simulator**, **Player skill** controls the left fighter in a duel or the player in a campaign. The interface defaults to **Competent**. Old command lines default to **Classic** for reproducible scenarios. The opponent always uses its normal tactics. All skills share the build's stat allocation, purchases and gear budget.

- **Classic** keeps the original preset AI.
- **Beginner** uses straightforward attacks, prepared spells in slot order, and simple movement and potion priorities. A Charisma beginner favours Taunt.
- **Competent** follows the build's tactics and takes an available direct damage cast outside melee range. In one in five fights on average, the policy tries one plausible alternative decision. A separate seeded random stream chooses when to try it.
- **Expert** compares legal attacks and spells for expected damage, reliable finishes, ring outs and stamina left for the next attack. It cannot see future rolls. This is a heuristic, so a simpler tactic can outperform it.

Select **Compare skills** for a single campaign. Only the competent result advances the career. Each comparison replays the same starting gear, rival, rules and fight seed with a beginner, an expert, and a pair of competent players who differ at one decision. One side of that pair is the original competent fight. Once actions diverge, the fighters can respond differently and consume different numbers of random rolls.

The mistake test starts looking on the first, second or third player turn. It changes one legal move involving positioning, defence, spending stamina needed for another attack, drinking a potion early or choosing another spell. The player then resumes the same tactics. Bouts without an eligible choice are excluded from the paired figures. An alternative can improve the result. The comparison line shows the planned action and outcome followed by the alternative and its outcome.

Set **Retries per tournament round** above zero to use Revive & retry and measure later arenas. **Bouts** limits total attempts, including retries. Regular losses continue under the campaign rules. Single campaigns default to no retries.

```bash
godot --headless --path . --script tools/simulate.gd -- --left=mage --right=guard --skill=expert --level=12 --bouts=100
godot --headless --path . --script tools/simulate.gd -- --campaign --left=mage --compare --seed=42 --bouts=350 --revivals=20
godot --headless --path . --script tools/simulate.gd -- --benchmark --seed=42 --careers=100
```

**Benchmark** defaults to 10 careers per build, 350 attempts per career and 20 retries per round. Add `--left=guard` to measure one preset. The default pool includes the eight distinct stat patterns other than All Attack. It leaves out aliases that reuse another build's stats. Starting seeds advance by the greater of 1,000 or the attempt limit to avoid overlapping fight seeds.

Use the `first` counts for campaign balance and `retries` for the cost of getting stuck. Divide each skill's wins by `fights`. The groups overlap. Each attempt contributes to `all`, an arena number, a fight type and the corresponding arena/type. The types are `regular`, `round` (before the final) and `champion`. Named tournament opponents and individual mistake categories have their own groups. The arena is recorded before a win can promote the player.

- `clean` counts competent wins with no injected lapse. `lapses` counts actual deviations on the progressing path.
- For the `tested` pairs, the original win rate is `(kept + lost) / tested`. After changing the move it is `(kept + gained) / tested`. Recovery among original wins is `kept / (kept + lost)`. An empty denominator means no observations.
- `completed`, `fallen` and `limited` describe competent careers. A retry cap or bout limit can stop a career. Only the competent policy has a campaign completion rate.

## Reproduce a matchup

Save a scenario as JSON. Give either fighter a stat spread or a loadout, set the opening distance, or script some moves. After the scripted turns, the selected AI presets continue. List each prepared spell once in `spells`. An empty string leaves that slot empty. Script a cast with `cast_slot_0` for the first slot, `cast_slot_1` for the second, and so on. Set `draught` to `potion` or `armor_potion` to fill the potion pouch. Older scenarios with `spell` and `reserve_spell` still accept `cast` and `cast_reserve`.

To test a purchased second cast, list that spell's ID in both `spells` and `upgraded_spells`. Campaign simulations buy second casts for damage spells when a magic or hybrid build has gold left after outfitting.

```json
{
  "distance": 4,
  "left_stats": {
    "Attack": 2,
    "Strength": 2,
    "Defence": 2,
    "Magic": 2,
    "Vitality": 1,
    "Stamina": 1,
    "Charisma": 0
  },
  "left_loadout": {
    "weapon": "sword",
    "armor": {"chest": "leather_chest"},
    "spells": ["fireball", "magic_shield"]
  },
  "actions": ["cast_slot_0"]
}
```

```bash
godot --headless --path . --script tools/simulate.gd -- --level=1 --bouts=1 --seed=42 --scenario=/absolute/path/scenario.json
```

Keep the seed, level, loadout, and ruleset when reporting a matchup. See [Testing](testing.md#test-a-new-arena) for the arena playtest.

## Change the balance profile

In the editor or a debug build, open **Playtest balance** from Settings or the simulator. **Apply and save profile** validates the draft and stores it at `user://balance.override.json`. To restore the bundled values, choose **Load bundled draft into editor**, then apply it.

Release builds ignore the override and hide the balance editor. Careers played with custom balance keep their times on **Careers** but cannot qualify for **Fastest times**, even after switching back to bundled rules.

The bundled profile combines [shared rules](../../content/balance.json) with arena and gear definitions. To test a complete override from the terminal, pass `--balance=/absolute/path/balance.json`. The simulator uses the bundled profile by default. Balance edits apply to new bouts. Existing bouts keep the rules, equipment, seed, and rewards recorded at entry.
