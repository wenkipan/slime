# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**瓶中的史莱姆** (Slime in a Bottle) — a card-based puzzle game built in Godot 4.6 (GDScript). The player grows slimes by playing cards over 5 rounds, trying to reach a total size of 100 to burst the bottle.

## Architecture

The playable scene is still `godot_game/scripts/main.gd`, but core gameplay has been split out:
- `main.gd` owns game state, UI construction, battle/reward flow, previews, and test entry points.
- `scripts/core/message_bus.gd` provides deterministic topic-based listener dispatch.
- `scripts/core/effect_primitives.gd` wraps common state mutations such as growth, status injection, slime creation, card draw, and destruction.
- `scripts/core/status_hooks.gd` registers passive status listeners such as 迅捷, 同化, and 共鸣.
- `scripts/core/card_effects.gd` maps card names to effect primitives and existing compound game helpers.
- `game_data.gd` owns card/deck/status data, while `agent_api.gd` owns the headless API surface.

The game engine is fully deterministic when seeded (`--seed=N`).

`tools/slime_api.py` is a CLI wrapper that launches Godot in `--headless` mode with `--agent-api` to play the game programmatically. It manages session state via JSON files.

Design docs:
- `core.md` — game rules, status effects, element hierarchy
- `card.csv` — all player cards (implemented + pending below `#### 待定/非实现`)
- `debuff.csv` — negative (hazard) cards
- `鬼点子.md` — design brainstorming notes

## Commands

### Run the game (GUI)
```
godot --path godot_game
```

### Run self-tests
```
godot --headless --path godot_game -- --self-test
```
Expect output ending with `SLIME_ROUND_DEMO_SMOKE_OK`.

### Headless playtest API (via Python CLI)
```
python3 tools/slime_api.py new                          # start new game
python3 tools/slime_api.py state                        # show current state
python3 tools/slime_api.py select <slime_id>            # select target slime
python3 tools/slime_api.py play 甘露                     # play card by name
python3 tools/slime_api.py play 吞噬 --target 1 --target-b 2  # play A/B target cards
python3 tools/slime_api.py end                           # end round (discard hand)
python3 tools/slime_api.py reward --type shop            # enter the gold shop
python3 tools/slime_api.py reward --skip                 # skip a battle reward
python3 tools/slime_api.py run actions.json              # batch actions from file
```
Add `--raw` for JSON output. Add `--seed=42` for deterministic runs. Session persists at `/tmp/slime_api_session.json` by default (`--session=path` to override).

## Game flow

1. Game starts with 1 slime (size 8). Player deck + negative deck are shuffled.
2. Each round: draw 5 cards (round 1 guarantees 分裂/甘露/吞噬), a negative card is revealed (visible to player).
3. Player plays cards (targeting selected slime). Cards can grow, split, merge, destroy slimes or inject statuses.
4. When hand is empty (or player ends early), negative card triggers, then status effects resolve.
5. Win: total size >= target. Battle wins grant 10 gold, then offer reward types: gain card, upgrade card, remove card, or shop. Lose: all slimes die, or 5 rounds pass without reaching target.

## Key constants (in main.gd)
- `TARGET_SIZE = 25`, `MAX_ROUNDS = 5`, `CARDS_PER_ROUND = 5`, `MAX_SLIMES = 32`
- `OPENING_HAND = ["分裂", "甘露", "吞噬"]`
- Gold/shop economy: battle win `+10` gold; shop cards cost 普通9 / 稀有15 / 罕见24; shop removal starts at 22 and increases by 10; shop refresh starts at 4 and increases by 4 within the same shop.

## Card target modes
- `none` — affects all slimes or environment
- `single` — requires a selected target slime
- `pair` — requires two explicit slime targets: A via `--target`, B via `--target-b`
- `state` — copies a status from selected slime

## Status effects
Statuses stack when marked with x. Key interactions: 共鸣 triggers when other slimes gain new statuses, 肥胖 spawns a size-x body when consumed, 胃袋 adds 肥胖 after consuming, 牺牲 triggers on death, 饥饿 auto-consumes smallest each round, 硬化 blocks new statuses and prevents being consumed.

## Language
All game text, card names, status names, and logs are in Chinese. Code identifiers and API protocol are in English.
