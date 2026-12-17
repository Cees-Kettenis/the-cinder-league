# Combat reference

See [How to play](how-to-play.md#fight-your-first-bout) for your first bout. The screenshots and examples use the development build with its default balance.

## Distance and stamina

New bouts start five spaces apart in a 30-space arena. Every move uses one turn. Each Stamina point increases your stamina pool and sleep recovery.

| Move | Stamina | Distance or effect |
| --- | --- | --- |
| Step in or back | 2 | One space, or two at 5 Stamina |
| Leap in or back | 6 | Three spaces, or four at 10 Stamina |
| Lunge | Weapon cost + 7 + 5 per space covered | Available after either fighter moves from their starting position. Closes up to two spaces outside weapon reach, or three at 5 Stamina |
| Sleep | 0 | Restores stamina and exposes you to the next attack |

Lunge drops normal accuracy by 20 percentage points, with another eight points off when covering the third space. The game takes a sleep turn automatically when exhaustion leaves you with no other legal move. **Taunt** can damage a rival or force an aggressive move.

## Early damage

Your first points in **Strength**, **Magic** and **Charisma** count for extra damage. For example, 3 points count as 4.8 for damage, and 6 count as 8.4. The bonus tapers off as you invest, and from 12 points onward each stat uses its normal damage formula. Adding a point always increases damage before rounding.

The game calculates this separately for each stat on both fighters. Gear requirements, spell slots, resistance, accuracy and movement use the actual points you spent.

## Weapon attacks and armor

**Quick** costs less stamina and trades damage for accuracy. **Normal** uses the weapon’s usual stats. **Power** costs more stamina and hits harder with lower accuracy. An unblocked Power hit pushes a surviving opponent one space, plus one for every 12 Strength. The arena edge stops regular-bout knockback. Crossing either edge in a death match causes an immediate ring-out.

Strength adds 1.23 weapon damage per effective point up to the higher of 12 Strength or one quarter of your assigned points. Each point above that threshold adds 0.2 damage. Hover over **Strength** during point allocation to see the threshold for your build.

You start with 44 base health. Vitality adds 4 max HP per point up to 15% of your assigned points and 1.75 max HP per point above that threshold. Hover over **Vitality** when allocating points to see your projected max health and the passive healing you get after each of your turns.

## Active effects

Look below each fighter’s crests in a career bout or LAN duel. Here Valeria has **Ward 11** and Jory is **Guarding**. Valeria’s shield can absorb up to 11 damage from the next hit. Jory has a better chance to block, but a hit can still get through at full strength.

![Valeria’s blue Ward 11 badge sits below the left crests. Jory’s Guarding badge sits below the right crests.](assets/active-effects.webp)

| Badge | What it means |
| --- | --- |
| **Guarding** | Higher block chance until the fighter’s next turn. A fighter can also block without choosing Guard. |
| **Ward** | The number is the damage the shield can absorb before armor on the next hit. |
| **Etching** | The number counts weapon hits that still get bonus damage. A miss keeps the bonus. |
| **Provoked** | The fighter must use a normal attack if possible, otherwise advance. If neither is possible, the fighter sleeps. |

## Reading a hit

In weapon reach, compare **Quick attack** (Q), **Normal attack** (W) and **Power attack** (E) above your fighter. Each button shows damage and hit chance. Hover over a button or focus it with the keyboard to see the stamina cost, block chance and expected losses on a clean hit.

![Valeria’s normal attack costs 6 stamina. The preview shows a 90% hit chance, a 10% block chance if it hits and 26 armor lost on a clean hit.](assets/attack-options.webp)

The game checks for a block only if the attack lands. In this example, a clean hit would take Jory Fen from 34 armor to 8. The shield below shows what happened instead.

**A shield behind the number means a partial block.** The number shows how much damage got through. Here Jory blocks half of Valeria's 26 damage. Jory loses 13 armor, going from 34 to 21, and keeps all 48 health.

![A shield marked GUARD 13 appears above Jory. The top right crests show 21 armor and 48 health.](assets/guard.webp)

**A red splash means the hit reached health.** In another bout, Valeria lands a critical hit for 36. Wren's armor absorbs 28, so Wren loses 8 health.

![A red splash marked CRITICAL 36 appears above Wren Dale, who has no armor left and 50 of 58 health.](assets/hit-damage.webp)

The number includes the full hit after blocks and Magic Shield. It can exceed the health left on a finishing blow. A gold **Critical** label marks a critical strike.

## Spells and supplies

You start with two slots and gain one for every 10 points in Magic, up to eight slots. Each holds a different spell and refreshes to one cast at the start of every fight, including each tournament round. Select a prepared spell in the Magic shop to buy a second cast for half its original price, rounded up. Both uses cost the usual stamina and refresh between fights. Clearing or replacing a spell also removes its upgrade. LAN matches use one cast per spell.

A cast takes a turn and costs stamina. Regular bouts and tournaments use the same formulas for spell damage, accuracy, and cost. Each effective Magic point adds 0.33 damage before spell-specific multipliers. Each actual Magic point reduces incoming spell damage by 0.35. Damage spells can miss or be partially blocked. Casting in reach of a rival who can attack reduces your accuracy. A miss spends the cast.

A damaging Taunt starts at 4 damage and adds 1.12 per effective Charisma point before armor or wards. Spells and damaging Taunts can finish a fight whenever the hit reaches the usual knockout or yield threshold.

In the Amber Ring, try **Fireball** while your rival is out of melee range. Cast **Magic Shield** to absorb part of the next hit before it reaches your armor.

<details>
<summary>Damage and utility spells in every arena (spoilers)</summary>

| Arena | Damage | Utility |
| --- | --- | --- |
| Amber Ring | Fireball hits at range | Magic Shield absorbs part of the next hit before armor |
| Iron Court | Blue Hellfire hits harder at short range | Push deals half of Blue Hellfire's damage before resistance and shoves the rival back at least five spaces |
| Glass Crucible | Falling Ember strikes at long range | Pull brings the rival directly in front of you, one space away |
| Suncrest Bastion | Pocket Anvil deals a heavy hit at medium range and costs the most stamina | Ember Etching adds damage to the next three landed weapon hits. Its two higher ranks unlock at 26 and 36 Magic |
| Crimson Reliquary | Red Rupture hits hard within three spaces | Holdfast absorbs up to 11 damage using the same rules as Magic Shield |
| Hollowroot Vault | Sporefall drops a glowing seed on a target within six spaces | Murk Wave reaches five spaces, costs 5 stamina, and deals half of Sporefall's damage before resistance. It shoves the rival back and raises your guard until your next turn |

Push and Murk Wave shove a standing rival by five spaces or the starting gap, whichever is greater, up to the arena edge. The shove and Murk Wave's guard still apply when the damage misses.

</details>

Each fight allows one potion in a separate pouch. Drinking takes a turn. A **Health Potion** restores 12 HP plus half your Vitality, rounded down. An **Armor Potion** repairs 30% of the armor you started with, rounded up. Both stop at the missing amount. The pouch refills for the next fight.

## Rewards and progression

A regular bout ends when a fighter yields below 20% health. Defeat costs up to eight gold. At the turn limit, the fighter with the higher percentage of health wins. The defender wins a tie. At your arena’s cap, regular wins give half gold and no experience. Spend all earned points when the level-up screen opens.

The first tournament opens at level 4. At that level, 5 Defence lets you equip a chainmail chest plate and an iron-rimmed shield.

<details>
<summary>Champions and selected gear unlocks by arena (spoilers)</summary>

| Arena | Champion | Selected unlocks |
| --- | --- | --- |
| Amber Ring | Idra Vale | Dagger at creation. A short sword costs 15 gold and deals 10 base damage, up from the dagger’s seven. Fireball and Magic Shield are available from level 1. The first chainmail gear unlocks at level 4. The chainmail chest and iron-rimmed shield require 5 Defence. |
| Iron Court | Oren Voss | Blue Hellfire, Push, and the remaining chainmail pieces arrive at level 5, followed by Court armor and weapons. |
| Glass Crucible | Veyra Ashglass | Falling Ember, Pull, Glass sabre, and initial Glassguard gear arrive at level 9. Heavier Glassguard pieces and Kilnfall follow. |
| Suncrest Bastion | Garran Stoneward | Pocket Anvil, Rampart blade, shield, and boots arrive at level 13. Chest plate and helmet follow at 14, then Gatebreaker, leg armor, and Ember Etching at 15. |
| Crimson Reliquary | Maera Venn | Red Rupture, Holdfast, chest plate, and shield arrive at level 17. Vowblade and boots follow at 18, then Sealbreaker, helmet, and greaves at 19. |
| Hollowroot Vault | Sera Fenward | Fenblade, Murk Wave, and boots arrive at level 21. Sporefall, helmet, and shield follow at 22, then Rootmaul, cuirass, and greaves at 23. |

</details>

If you beat the last available tournament in an older version, continue your save to level up and enter the next arena.
