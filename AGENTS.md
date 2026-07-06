
Spend time on thinking; you do not need to use the commentary channel to report progress to me.
DO NOT send optional commentary

# Repository Guidelines

## Project Structure & Module Organization

This repository contains Godot 4.6 card puzzle prototypes. The main GDScript project is in `godot_game/`, with scripts under `godot_game/scripts/` and tests under `godot_game/scripts/tests/`. Core gameplay lives in `scripts/core/`; `agent_api.gd` exposes the headless API and `slime_theme.gd` centralizes UI styling.

The C# Godot project lives in `godot_csharp/`, with scenes in `godot_csharp/scenes/` and code grouped under `godot_csharp/scripts/` such as `Flow/`, `Actions/`, `Runtime/`, `UI/`, and `Tests/`. Root files including `card.csv`, `debuff.csv`, `core.md`, `map.md`, `droprate.md`, and `timeline.md` are design and data references. Use `tools/` for CLI automation.

## Build, Test, and Development Commands

- `godot --path godot_game` launches the GDScript prototype.
- `godot --headless --path godot_game -- --self-test` runs the GDScript smoke test; expect `SLIME_ROUND_DEMO_SMOKE_OK`.
- `python3 tools/slime_api.py new --seed=42` starts a deterministic API session.
- `python3 tools/slime_api.py state`, `play <card>`, `end`, and `run actions.json` inspect or drive that session.
- `godot --path godot_csharp` launches the C# prototype.
- `godot --headless --path godot_csharp -- --self-test` runs C# tests; expect `SLIME_CSHARP_SELF_TEST_OK`.

There is no package install step or generated build artifact.

## Coding Style & Naming Conventions

Use idiomatic GDScript with tab indentation, `snake_case` functions and variables, and uppercase constants. C# uses nullable-enabled .NET style, `PascalCase` types and members, and namespaces under `SlimeBottle`.

Keep gameplay text, card names, statuses, and logs in Chinese. Keep identifiers, file names, and the API protocol in English. Preserve determinism with seeded game state instead of untracked randomness.

For UI architecture, keep `.tscn` files responsible for presentation, structure, and configuration; keep scripts responsible for logic, state, and algorithms. Do not hand-edit Godot `.uid` metadata.

## Testing Guidelines

Run the relevant Godot self-test before handing off gameplay, rules, serialization, or API changes. For API work, also verify one fixed-seed CLI flow, for example `python3 tools/slime_api.py new --seed=42`.

When changing card rules or data, update both the script/database source and matching root documentation or CSV files. Record meaningful exploratory balance notes in `feed/` if adding playtest reports.

## Commit & Pull Request Guidelines

Git history is minimal, so use concise imperative commit messages such as `Add reward selection smoke test`. Pull requests should include a summary, gameplay or rule impact, validation commands and results, and screenshots or clips for visible UI changes. Link related issues or design notes when applicable.

## Agent-Specific Instructions

Avoid committing temporary API session files from `/tmp`; pass `--session` when preserving local experiments. Keep changes scoped and avoid unrelated refactors.

## MVC（模型-视图-控制器） 或 数据驱动 的理念：.tscn 负责“表现、结构与配置”，而 .cs 负责“逻辑、状态与算法”

## 有自己的判断和想法
先讨论清楚效果，搞清楚自己的目标和步骤，什么是干扰信息。