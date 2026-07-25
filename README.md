# Swords and Sandals

A turn-based gladiator role-playing game written for native **GNU Prolog
1.5.0**. You create a fighter, spend attribute points, buy equipment, and
fight through a fixed four-opponent tournament that ends in a duel with
Emperor Varro. A complete run takes about 15-20 minutes.

This repository is a proof of concept (PoC): a complete, playable vertical
slice of the full game design, built to demonstrate that the design
translates into Prolog facts, rules, mutable state, a command loop, and file
processing.

## Author

- **Al Farabi**
- **NIM: 13524086**

## Assignment

Task #1, Artificial Intelligence Laboratory Selection. The task asks for a
complete Tugas Besar specification for a GNU Prolog game plus a proof of
concept that implements part of the design and demonstrates six mandatory
Prolog concepts: recursion, list, cut, fail, loop, and file processing. Each
concept is mapped to exact predicates in the [Mandatory GNU Prolog
Concepts](#mandatory-gnu-prolog-concepts) section below.

The submission repository name must be `Task1_AI_13524086`.

## Game Overview

The island-city of Vharos settles disputes in the Swords and Sandals Tournament.
Emperor Varro has never let a champion leave the arena with both the Iron
Laurel and their freedom. You are an unknown fighter offered one bargain:
defeat the four names on the imperial ladder and walk free, or fall once and
let the arena keep your name.

Combat is one-versus-one and turn-based, played entirely in text. Each turn
you choose one action. Depth comes from the trade-offs between accuracy,
damage, energy, distance, and charisma rather than from graphics or large
item lists.

The four opponents are:

1. **Tiber the Unscarred** - a nervous newcomer (rookie profile).
2. **Brakka the Bull** - an aggressive veteran who spends energy freely.
3. **Cassia the Viper** - the tactical arena champion.
4. **Emperor Varro** - a balanced champion who becomes enraged at or below
   35% HP.

## Implemented PoC Scope

The PoC implements a coherent slice:

```
character creation -> shop -> battle -> reward and level up
    -> save/load between fights -> final victory or defeat
```

Implemented features:

- character name and six-attribute allocation (total 14, each value 1-5);
- the full four-opponent tournament in order;
- quick, normal, and power attacks;
- charge (close distance), taunt, rest, and one healing potion;
- one-dimensional distance from 1 (melee) to 5 (far), every fight starts at 4;
- HP, energy, distance, armor, gold, experience, levels, and pending points;
- data-driven enemy AI with generic priority rules and personality weights;
- Emperor Varro's enraged phase using an exact integer comparison;
- Sudden Death from round 10 (damage x5/4, potions disabled);
- a reduced shop: three weapons, three armors, one potion, charisma discounts,
  and automatic equipping of purchased gear;
- full HP and energy restoration between fights;
- three fixed save slots with a schema-validated save file;
- deterministic test rolls for reproducible automated tests;
- complete victory and defeat summaries;
- phase-aware help and command guards.

## Complete-Game Features Deferred from the PoC

These belong to the full game design and are intentionally **not** in the
PoC. They are absent, not half-built:

- retreat (increasing distance);
- a crowd-favor meter (the PoC keeps charisma-based gold only);
- selling items and manual equipment switching;
- item level and attribute requirements;
- the `arena_spear`, `champion_blade`, and `legion_plate` items as player
  purchases (enemy weapons remain as static combat data);
- item comparison in the shop;
- multiple potions of different kinds, critical hits, magic, and ranged
  weapons;
- a graphical interface or required ASCII art.

## Requirements

- **GNU Prolog 1.5.0** (64-bit). Install it from
  <http://www.gprolog.org/> and make sure `gprolog` is on your `PATH`.

Verify the runtime:

```bash
gprolog --version
```

The output must report `GNU Prolog 1.5.0`.

## How to Run

Run every command from the repository root.

Launch the game:

```bash
gprolog --consult-file src/main.pl
```

Then, at the GNU Prolog top level, start a new game:

```prolog
| ?- start.
```

To leave the game and return to the top level, use `quit.` inside the game,
then `halt.` to exit GNU Prolog.

To continue a saved game directly:

```prolog
| ?- load_game(slot1).
```

## Character Creation

`start.` prints the prologue, then asks for a name and six attributes. Enter
each value as a Prolog term followed by a period. Each attribute must be 1-5
and the six values must total 14.

```text
Name: marcus.

Strength: 3.
Accuracy: 3.
Defense: 2.
Vitality: 3.
Stamina: 2.
Charisma: 1.
```

Derived resources for this allocation:

- Maximum HP = 60 + Vitality * 10 = 90
- Maximum energy = 20 + Stamina * 5 = 30

If the total is not 14, or any value is outside 1-5, the game explains the
error and re-prompts for the entire allocation without creating any state.

## Commands by Phase

Commands are Prolog terms ending in a period. Available commands depend on the
current phase; `help.` always lists the commands for the current phase.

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
| `buy(Item).` | purchase and automatically equip an item |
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
  roll of 1-100 that is at or below the final chance hits.
- **Damage** = a weapon roll plus Strength * 2, times the action fraction,
  then the Sudden Death multiplier, then minus flat armor, with a floor of 1.
- **Distance** runs 1-5. Melee attacks need distance 1; charge closes 2.
- **Sudden Death** begins on round 10: all damage is multiplied by 5/4 and
  potions are disabled.
- The player is fully restored to maximum HP and energy between fights.

## Enemy Decision Logic

Enemies are not scripted. Each turn `choose_enemy_action/1` applies generic
priority rules in order (obey a forced taunt, rest when exhausted, close the
distance, take a lethal power attack), and otherwise selects a weighted random
action from the opponent's personality profile. Emperor Varro switches from
his `champion` profile to a power-heavy `enraged` profile at or below 35% HP,
using the exact integer test `CurrentHP * 100 =< MaximumHP * 35`.

## Save and Load

- Three fixed slots map to `saves/slot1.sav`, `saves/slot2.sav`, and
  `saves/slot3.sav`. No other path is accepted.
- A save is a single quoted Prolog term with schema version `v1`, written with
  explicit streams.
- Saving is allowed only in the tournament menu or shop; a shop save is
  normalized back to the tournament menu on load.
- Saving or loading during a battle is refused.
- A load fully validates the term (schema version, value ranges, item IDs,
  derived-resource consistency, inventory) before it replaces any live state.
  A missing, malformed, or incompatible save leaves the current game unchanged.
- Save files are runtime data and are ignored by Git (see `.gitignore`); the
  `saves/` directory is kept via `saves/.gitkeep`.

## How to Run Tests

The suite uses a small custom runner (GNU Prolog has no `plunit`). Run it from
the repository root:

```bash
gprolog --consult-file tests/test_runner.pl --query-goal "run_all_tests_and_halt"
```

It consults the whole program and every test group, runs all groups with
deterministic roll sequences, prints a per-assertion `[PASS]`/`[FAIL]` log and
a final count, and halts with exit code 0 only when every assertion passes.

> **Note for non-interactive shells.** GNU Prolog's line editor can delay
> `halt/1` when standard input is not an interactive console (for example when
> input is piped or redirected). If a scripted run appears to hang after the
> summary, set the environment variable `LINEDIT=no` for that command, for
> example `LINEDIT=no gprolog --consult-file tests/test_runner.pl
> --query-goal "run_all_tests_and_halt"`. Interactive use does not need this.

The latest recorded run is in
[`docs/verification/automated_test_results.txt`](docs/verification/automated_test_results.txt).

## Mandatory GNU Prolog Concepts

Each concept is demonstrated by real gameplay features at these predicates:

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
| File processing | `save_game/1`, `load_game_state/1` (explicit `open/4`, `read_term/3`, `write_term/3`, `close/1`) | [src/persistence.pl](src/persistence.pl) |

## Repository Structure

```text
Task1_AI_13524086/
|-- src/
|   |-- main.pl         load sources and expose start/0 and load_game/1
|   |-- data.pl         immutable facts (items, opponents, actions, weights)
|   |-- state.pl        dynamic state, setters, snapshots, invariants
|   |-- random.pl       normal and deterministic integer rolls
|   |-- combat.pl       combat formulas, actions, and turn flow
|   |-- enemy_ai.pl     priority rules and weighted decisions
|   |-- progression.pl  rewards, recursive leveling, training, end states
|   |-- shop.pl         discounts, catalog, purchases
|   |-- persistence.pl  fixed-slot, schema-validated save/load
|   `-- ui.pl           terminal output, input loop, phase dispatch
|-- tests/
|   |-- test_runner.pl       harness and full-suite entry point
|   |-- test_state.pl        data, state, invariant, dispatch tests
|   |-- test_combat.pl       random, formula, action, turn tests
|   |-- test_enemy_ai.pl     priority, profile, weighting tests
|   |-- test_progression.pl  reward, threshold, training, shop tests
|   |-- test_persistence.pl  slot, schema, round-trip, malformed tests
|   `-- test_acceptance.pl   deterministic end-to-end scenarios
|-- saves/              save-slot directory (.gitkeep tracked)
|-- docs/               design, specification, and verification evidence
|-- tools/              reproducible specification PDF builder
|-- dist/               submission specification PDF
|-- README.md
`-- .gitignore
```

## Example Session

```text
| ?- start.
==================================================
                 Swords and Sandals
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

Random damage and hit values in any example are illustrative; actual values
depend on the dice rolls during play.
