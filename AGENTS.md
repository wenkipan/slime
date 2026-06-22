# Repository Guidelines

## Project Structure & Module Organization

This repository is a Godot 4.6 prototype for a deterministic card puzzle game. The Godot project lives in `godot_game/`, with `project.godot` and `main.tscn` at the project root. Core scripts are under `godot_game/scripts/`: `main.gd` owns the main UI/game loop, `game_data.gd` holds card and deck data, `agent_api.gd` exposes the headless API, and `slime_theme.gd` centralizes UI styling. Root-level design/data files include `core.md`, `card.csv`, `debuff.csv`, `map.md`, `droprate.md`, `timeline.md`, and `field.md`. Use `feed/` for playtest reports and agent run notes.

## Build, Test, and Development Commands

- `godot --path godot_game` launches the playable GUI prototype.
- `godot --headless --path godot_game -- --self-test` runs the built-in smoke test; expect `SLIME_ROUND_DEMO_SMOKE_OK`.
- `python3 tools/slime_api.py new --seed=42` starts a deterministic headless session.
- `python3 tools/slime_api.py state`, `play <card>`, `end`, and `run actions.json` inspect or drive the game through the API.

There is no package install step or compiled build artifact in the current repo.

## Coding Style & Naming Conventions

Use idiomatic GDScript with tab indentation, `snake_case` functions and variables, and uppercase constants. Keep gameplay text, card names, status names, and logs in Chinese; keep code identifiers and the API protocol in English. Preserve deterministic behavior by using seeded game state instead of untracked randomness. Python tooling in `tools/` uses 4-space indentation, type hints, `argparse`, and `pathlib`.

When changing card rules, update the relevant script data and the matching root documentation or CSV files.

## Testing Guidelines

Run the Godot self-test before handing off gameplay or rules changes. For API changes, verify at least one deterministic CLI flow with `tools/slime_api.py` and a fixed `--seed`. Record exploratory balance/playtest notes in `feed/`, using patterns such as `playtest_seed42.md` or `agent-a-seed-101.md`.

## Commit & Pull Request Guidelines

The current Git history is too small to define a project-specific convention. Use concise imperative commit messages, for example `Add reward selection smoke test`. Pull requests should include a short summary, gameplay or rule impact, validation commands and results, and screenshots or short clips for visible UI changes. Link related issues or design notes when applicable.

## Agent-Specific Instructions

Read `CLAUDE.md` before larger changes; it documents the current architecture, commands, and game flow. Do not hand-edit Godot `.uid` metadata unless the editor generated the change. Avoid committing temporary API session files from `/tmp`; pass `--session` when preserving local experiments.
