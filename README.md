# Ironbound Arena

A turn-based gladiator RPG for native **GNU Prolog 1.5.0**. You create a
fighter, spend attribute points, buy equipment, and work through a fixed
four-opponent tournament that ends with Emperor Varro. A full run takes about
15-20 minutes.

This repository holds the proof of concept: a playable slice of the game
described in the specification document, covering the six mandatory Prolog
concepts.

- **Al Farabi**
- **NIM: 13524086**
- Task #1, Artificial Intelligence Laboratory Selection

The specification document is in [docs/](docs/).

## Game Overview

The island-city of Vharos settles its disputes in the Ironbound Tournament.
Emperor Varro has never let a champion leave the arena with both the Iron
Laurel and their freedom. You play an unknown fighter with one bargain on the
table: beat the four names on the imperial ladder and walk free, or fall once
and let the arena keep your name.

Combat is one-versus-one, turn-based, and entirely text. Each turn you pick one
action. The interesting choices come from trading accuracy against damage,
energy against tempo, and distance against reach.

The four opponents, in order:

1. **Tiber the Unscarred** - a nervous newcomer (rookie profile).
2. **Brakka the Bull** - an aggressive veteran who spends energy freely.
3. **Cassia the Viper** - the tactical arena champion.
4. **Emperor Varro** - a balanced champion who turns enraged at or below 35% HP.

## What the PoC Covers

```
character creation -> shop -> battle -> reward and level up
    -> save/load between fights -> victory or defeat
```

- character name and six-attribute allocation (total 14, each value 1-5);
- the full four-opponent tournament in order;
- quick, normal, and power attacks;
- charge, taunt, rest, and one healing potion;
- distance from 1 (melee) to 5 (far), with every fight starting at 4;
- HP, energy, distance, armor, gold, experience, levels, and pending points;
- enemy AI driven by priority rules plus per-personality weights;
- Emperor Varro's enraged phase;
- Sudden Death from round 10 (damage x5/4, potions disabled);
- a small shop: three weapons, three armors, one potion, charisma discounts,
  and automatic equipping;
- full HP and energy restore between fights;
- three fixed save slots with a schema-validated save file;
- victory and defeat summaries;
- phase-aware help and command guards.

## Not in the PoC

These belong to the complete game design and were left out on purpose:
retreat, a crowd-favor meter, selling and manual equipment switching, item
requirements, `arena_spear` and `champion_blade` as player purchases, item
comparison in the shop, extra potion types, critical hits,
magic, ranged weapons, and any graphical interface.

## Requirements

**GNU Prolog 1.5.0** (64-bit) from <http://www.gprolog.org/>, with `gprolog` on
your `PATH`. Check it with:

```bash
gprolog --version
```

## How to Run

From the repository root:

```bash
gprolog --consult-file src/main.pl
```

Then start a new game at the GNU Prolog top level:

```prolog
| ?- start.
```

Use `quit.` to leave the game, then `halt.` to exit GNU Prolog. To pick up a
saved game instead:

```prolog
| ?- load_game(slot1).
```

## Character Creation

`start.` prints the prologue, then asks for a name and six attributes. Every
answer is a Prolog term ending in a period. Each attribute is 1-5 and the six
must total 14.

```text
Name: marcus.

Strength: 3.
Accuracy: 3.
Defense: 2.
Vitality: 3.
Stamina: 2.
Charisma: 1.
```

That allocation gives:

- Maximum HP = 60 + Vitality * 10 = 90
- Maximum energy = 20 + Stamina * 5 = 30

If the total is off or a value is out of range, the game says which rule was
broken and asks for all six again. No state is created until the allocation is
valid.

## Commands by Phase

Commands are Prolog terms ending in a period. Which ones work depends on the
current phase, and `help.` always lists the ones available right now.

**Tournament menu**

| Command | Purpose |
|---|---|
| `status.` | show attributes, resources, level, XP, and gold |
| `inventory.` | show equipped gear and potions |
| `opponent.` | show the next opponent's public information |
| `train(Attribute).` | spend one unspent stat point |
| `shop.` | enter the arena market |
| `fight.` | begin the next battle |
| `save_game(Slot).` | save to `slot1`, `slot2`, or `slot3` |
| `load_game(Slot).` | load a saved slot |
| `help.` / `quit.` | show help / leave the game |

**Shop**

| Command | Purpose |
|---|---|
| `catalog.` | list items, prices, and owned/equipped status |
| `buy(Item).` | purchase an item and equip it |
| `leave_shop.` | return to the tournament hall |
| `status.` / `inventory.` / `save_game(Slot).` / `load_game(Slot).` | as above |

**Battle**

| Command | Purpose |
|---|---|
| `battle_status.` | show HP, energy, distance, round, and Sudden Death state |
| `quick_attack.` | 3 EN, accurate, lower damage (x3/4) |
| `normal_attack.` | 5 EN, balanced (x1) |
| `power_attack.` | 9 EN, inaccurate, highest damage (x3/2) |
| `charge.` | 6 EN, close 2 meters; deals impact damage on reaching melee |
| `taunt.` | 2 EN, force the opponent's next move |
| `rest.` | 0 EN, recover 8 + Stamina * 2 energy |
| `use(healing_potion).` | heal 25 HP, once per fight, not during Sudden Death |

## Combat Rules

- **Hit chance** = clamp(ActionBase + Accuracy * 4 - Defense * 3, 15, 95). A
  roll of 1-100 at or below that number hits.
- **Damage** = weapon roll + Strength * 2, times the action fraction, times the
  Sudden Death multiplier, minus flat armor, floored at 1.
- **Distance** runs 1-5. Melee attacks need distance 1; charge closes 2.
- **Sudden Death** starts on round 10: damage x5/4 and potions are disabled.
- The player returns to full HP and energy between fights.

## Enemy Decision Logic

Each turn `choose_enemy_action/1` walks a list of priority rules in order: obey
a forced taunt, rest when out of energy, close the distance, take a lethal
power attack. If none of them apply, it picks a weighted random action from the
opponent's personality profile. Emperor Varro swaps his `champion` profile for
a power-heavy `enraged` one at or below 35% HP, tested with integer arithmetic
(`CurrentHP * 100 =< MaximumHP * 35`) to avoid floating point.

## Save and Load

- Three fixed slots map to `saves/slot1.sav`, `slot2.sav`, and `slot3.sav`. No
  other path is accepted.
- A save is one quoted Prolog term with schema version `v1`, written through an
  explicit stream.
- Saving works in the tournament menu and the shop. A shop save comes back in
  the tournament menu on load.
- Saving or loading during a battle is refused.
- Loading validates the whole term first (schema version, value ranges, item
  IDs, derived resources, inventory) and only then replaces live state. A
  missing, malformed, or incompatible save leaves the current game untouched.
- Save files are runtime data and are ignored by Git. The `saves/` directory
  stays in the repository through `saves/.gitkeep`.

## Mandatory GNU Prolog Concepts

Every concept is carried by a real gameplay feature rather than a demo
predicate:

| Concept | Predicate | File |
|---|---|---|
| Recursion | `apply_level_thresholds/0` (cross every earned XP threshold) | [src/progression.pl](src/progression.pl) |
| Recursion | `pick_weighted_action/3`, `sum_action_weights/2`, `filter_valid_weights/2` | [src/enemy_ai.pl](src/enemy_ai.pl) |
| Recursion | `remove_one_item/3` (remove one potion from the inventory) | [src/combat.pl](src/combat.pl) |
| List | `opponent_order/2`, `profile_weights/2` (opponent ladder, AI weight lists) | [src/data.pl](src/data.pl) |
| List | `print_battle_events/1` (walk one turn's event list) | [src/ui.pl](src/ui.pl) |
| Cut | `choose_enemy_action/1` (commit after each priority rule) | [src/enemy_ai.pl](src/enemy_ai.pl) |
| Cut | `active_enemy_profile/1` (commit to `enraged` before the base profile) | [src/enemy_ai.pl](src/enemy_ai.pl) |
| Fail | `report_player_action_error/1` (explain, then `fail`, no mutation) | [src/combat.pl](src/combat.pl) |
| Fail | `report_purchase_error/1`, `report_training_error/1` | [src/shop.pl](src/shop.pl), [src/progression.pl](src/progression.pl) |
| Loop | `game_loop/0` (`repeat/0` read-dispatch loop) | [src/ui.pl](src/ui.pl) |
| File processing | `save_game/1`, `load_game_state/1` (`open/4`, `read_term/3`, `write_term/3`, `close/1`) | [src/persistence.pl](src/persistence.pl) |

## Repository Structure

```text
.
|-- src/
|   |-- main.pl         load sources, expose start/0 and load_game/1
|   |-- data.pl         static facts (items, opponents, actions, weights)
|   |-- state.pl        dynamic state, setters, snapshots, invariants
|   |-- random.pl       integer rolls
|   |-- combat.pl       combat formulas, actions, turn flow
|   |-- enemy_ai.pl     priority rules and weighted decisions
|   |-- progression.pl  rewards, recursive leveling, training, end states
|   |-- shop.pl         discounts, catalog, purchases
|   |-- persistence.pl  fixed-slot, schema-validated save/load
|   `-- ui.pl           terminal output, input loop, phase dispatch
|-- saves/              save slots (.gitkeep tracked)
|-- docs/               specification document
|-- README.md
`-- .gitignore
```

GNU Prolog has no module system, so every public predicate name is unique
across the program and `src/main.pl` loads the rest with `consult/1`.

## Example Session

```text
| ?- start.
==================================================
                 IRONBOUND ARENA
==================================================

Enter your gladiator name as a Prolog atom.
Example: marcus.

Name: marcus.
Strength: 3.
Accuracy: 3.
Defense: 2.
Vitality: 3.
Stamina: 2.
Charisma: 1.

Gladiator created: marcus
HP: 90/90
Energy: 30/30

Command > status.

marcus - Level 1
XP              : 0/40
Gold            : 40
...

Command > fight.

Tiber the Unscarred enters with a borrowed sword.

=== ROUND 1 ===
marcus : 90/90 HP | 30/30 EN
Tiber the Unscarred : 70/70 HP | 30/30 EN
Distance   : 4 meter(s) - FAR
State      : NORMAL

Command > charge.
marcus charges from 4 meters to 2 meters.
No impact: the opponent remains out of melee range.
...
```

Damage and hit values in the example are illustrative. Real values depend on
the rolls during play.

## Originality and References

Ironbound Arena is an original game. Its title, setting (Vharos), opponents,
storyline, item names, rules, numbers, and terminal text are all written for
this project and copy no existing game's title, characters, dialogue, assets,
or balance values.

The compact gladiator combat loop takes general mechanical inspiration from the
early *Swords and Sandals* games
(<https://swordsandsandals.com/swords-and-sandals-classic-collection/>). No
code, text, art, or data from those games is used here.

Technical reference: the
[GNU Prolog manual](https://www.gprolog.org/manual/gprolog.html) for
`consult/1`, `random/3`, `dynamic/1`, `repeat/0`, `open/4`, `read_term/3`, and
`write_term/3`.
