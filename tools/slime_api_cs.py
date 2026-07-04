#!/usr/bin/env python3
"""Command line API for playtesting the Godot C# slime prototype."""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


PROJECT_DIR = Path(__file__).resolve().parents[1]
GODOT_PROJECT = PROJECT_DIR / "godot_csharp"
DEFAULT_SESSION = Path("/tmp/slime_csharp_api_session.json")
MARKER = "SLIME_API_JSON "


def fmt(value: Any) -> str:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return str(value)
    if number.is_integer():
        return str(int(number))
    return f"{number:.1f}"


def run_godot(
    args: argparse.Namespace,
    *,
    actions: list[dict[str, Any]] | None = None,
    actions_path: Path | None = None,
    load_session: bool = True,
    save_session: bool = True,
) -> dict[str, Any]:
    session = Path(args.session)
    temp_path: Path | None = None
    if actions is not None:
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as handle:
            json.dump({"actions": actions}, handle, ensure_ascii=False)
            temp_path = Path(handle.name)
        actions_path = temp_path

    cmd = [
        args.godot,
        "--headless",
        "--path",
        str(GODOT_PROJECT),
        "--",
        "--agent-api",
    ]
    if args.seed is not None:
        cmd.append(f"--seed={args.seed}")
    if args.battle is not None:
        cmd.append(f"--battle={args.battle}")
    if load_session and session.exists():
        cmd.append(f"--api-load={session}")
    if actions_path is not None:
        cmd.append(f"--api-actions={actions_path}")
    if save_session:
        session.parent.mkdir(parents=True, exist_ok=True)
        cmd.append(f"--api-save={session}")

    env = os.environ.copy()
    home = Path(env.get("HOME", ""))
    if not str(home) or not os.access(home, os.W_OK):
        env["HOME"] = "/tmp/slime_godot_home"
        Path(env["HOME"]).mkdir(parents=True, exist_ok=True)

    completed = subprocess.run(
        cmd,
        cwd=PROJECT_DIR,
        env=env,
        text=True,
        capture_output=True,
        check=False,
    )
    if temp_path is not None:
        temp_path.unlink(missing_ok=True)

    payload = parse_payload(completed.stdout)
    if payload is None:
        sys.stderr.write(completed.stdout)
        sys.stderr.write(completed.stderr)
        raise SystemExit(f"Godot API did not return a {MARKER.strip()} payload")
    if completed.returncode != 0 and payload.get("ok", False):
        payload["ok"] = False
        payload.setdefault("errors", []).append(f"Godot exited with code {completed.returncode}")
    return payload


def parse_payload(stdout: str) -> dict[str, Any] | None:
    payload: dict[str, Any] | None = None
    for line in stdout.splitlines():
        if line.startswith(MARKER):
            payload = json.loads(line[len(MARKER) :])
    return payload


def status_text(statuses: dict[str, Any]) -> str:
    if not statuses:
        return "无状态"
    return " · ".join(f"{name}{statuses[name]}" for name in sorted(statuses))


def print_summary(payload: dict[str, Any]) -> None:
    state = payload.get("state", {})
    errors = payload.get("errors") or []
    if errors:
        print("错误:")
        for error in errors:
            print(f"  - {error}")

    print(
        "关卡 {} | 回合 {}/{} | 总体积 {}/{} | 个体 {} | 金币 {} | 已选 #{} | 牌堆 {} 抽 / {} 弃".format(
            state.get("battle"),
            state.get("current_round"),
            state.get("max_rounds"),
            fmt(state.get("total_size")),
            fmt(state.get("target_size")),
            state.get("slime_count"),
            state.get("gold", 0),
            state.get("selected_slime_id"),
            state.get("deck_count"),
            state.get("discard_count"),
        )
    )
    print(f"快照: {str(state.get('state_hash', ''))[:16]} | 评分: {fmt(payload.get('score', state.get('score', 0)))}")

    if state.get("game_over"):
        print(f"结束: {state.get('result') or '游戏结束'}")
    if state.get("awaiting_reward"):
        print(f"等待奖励选择: {state.get('reward_stage')}")
        for reward in state.get("reward_choices", []):
            card_name = reward.get("card_name") or ""
            suffix = f" / {card_name}" if card_name else ""
            price = reward.get("price") or 0
            price_text = f" / {price}金币" if price else ""
            print(f"  [{reward.get('index')}] {reward.get('name')} [{reward.get('kind')}]{suffix}{price_text}")

    negative = state.get("upcoming_negative") or {}
    if negative:
        print(f"本回合负面卡: {negative.get('name')} - {negative.get('description')}")

    print("史莱姆:")
    for slime in state.get("slimes", []):
        print(f"  #{slime.get('id')} size {fmt(slime.get('size'))} {status_text(slime.get('statuses') or {})}")

    print("手牌:")
    hand = state.get("hand", [])
    if not hand:
        print("  (空)")
    for card in hand:
        disabled = "不可用" if card.get("disabled") else "可用"
        print(f"  [{card.get('index')}] {card.get('name')} [{disabled}] {card.get('target_mode')} - {card.get('description')}")

    legal_actions = payload.get("legal_actions") or []
    if legal_actions:
        print("可执行动作:")
        for action in legal_actions[:12]:
            print(f"  - {action.get('label')} ({action.get('type')})")
        if len(legal_actions) > 12:
            print(f"  ... 另有 {len(legal_actions) - 12} 个动作")

    actions = payload.get("actions") or []
    if actions:
        print("动作结果:")
        for action in actions:
            status = "OK" if action.get("ok") else "FAIL"
            print(f"  {status} {action.get('type')}: {action.get('message')}")

    recent_log = state.get("recent_log") or []
    if recent_log:
        print("最近日志:")
        for line in recent_log[-8:]:
            print(f"  - {line}")


def output(payload: dict[str, Any], raw: bool) -> None:
    if raw:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print_summary(payload)
    if not payload.get("ok", False):
        raise SystemExit(1)


def cmd_new(args: argparse.Namespace) -> None:
    output(run_godot(args, load_session=False, save_session=True), args.raw)


def cmd_state(args: argparse.Namespace) -> None:
    output(run_godot(args, load_session=True, save_session=False), args.raw)


def cmd_select(args: argparse.Namespace) -> None:
    output(run_godot(args, actions=[{"type": "select", "slime_id": args.slime_id}]), args.raw)


def cmd_play(args: argparse.Namespace) -> None:
    action: dict[str, Any] = {"type": "play"}
    if args.index is not None:
        action["index"] = args.index
    else:
        action["card"] = args.card
    if args.target is not None:
        action["target"] = args.target
    if args.target_b is not None:
        action["target_b"] = args.target_b
    if args.status is not None:
        action["status"] = args.status
    if args.count is not None:
        action["count"] = args.count
    output(run_godot(args, actions=[action]), args.raw)


def cmd_end(args: argparse.Namespace) -> None:
    output(run_godot(args, actions=[{"type": "end_round"}]), args.raw)


def cmd_reward(args: argparse.Namespace) -> None:
    if args.skip:
        action: dict[str, Any] = {"type": "skip_reward"}
    else:
        action = {"type": "choose_reward"}
        if args.index is not None:
            action["index"] = args.index
        elif args.choice is not None and args.choice.isdigit():
            action["index"] = int(args.choice)
        elif args.choice is not None:
            action["card"] = args.choice
        if args.kind is not None:
            action["reward_type"] = args.kind
        if args.number_index is not None:
            action["number_index"] = args.number_index
        if args.delta is not None:
            action["delta"] = args.delta
    output(run_godot(args, actions=[action]), args.raw)


def cmd_back(args: argparse.Namespace) -> None:
    output(run_godot(args, actions=[{"type": "back_reward"}]), args.raw)


def cmd_run(args: argparse.Namespace) -> None:
    output(run_godot(args, actions_path=Path(args.actions_file)), args.raw)


def build_parser() -> argparse.ArgumentParser:
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--session", default=str(DEFAULT_SESSION), help="state file to load/save")
    common.add_argument("--seed", type=int, help="deterministic seed for a new session")
    common.add_argument("--battle", type=int, help="battle number from map.md")
    common.add_argument("--godot", default="godot", help="Godot executable")
    common.add_argument("--raw", action="store_true", help="print raw JSON")

    parser = argparse.ArgumentParser(description="Playtest API for the C# 瓶中的史莱姆 prototype.")
    subparsers = parser.add_subparsers(required=True)

    new_parser = subparsers.add_parser("new", parents=[common], help="start and save a fresh game")
    new_parser.set_defaults(func=cmd_new)

    state_parser = subparsers.add_parser("state", parents=[common], help="show current session state")
    state_parser.set_defaults(func=cmd_state)

    select_parser = subparsers.add_parser("select", parents=[common], help="select a slime by id")
    select_parser.add_argument("slime_id", type=int)
    select_parser.set_defaults(func=cmd_select)

    play_parser = subparsers.add_parser("play", parents=[common], help="play a card from hand")
    play_parser.add_argument("card", nargs="?", help="card name to play")
    play_parser.add_argument("--index", type=int, help="hand index to play instead of card name")
    play_parser.add_argument("--target", type=int, help="target slime id")
    play_parser.add_argument("--target-b", type=int, help="secondary slime id for A/B cards")
    play_parser.add_argument("--status", help="status name for cards that choose a status")
    play_parser.add_argument("--count", type=int, help="count value for cards such as 复仇 or 诀别礼")
    play_parser.set_defaults(func=cmd_play)

    end_parser = subparsers.add_parser("end", parents=[common], help="discard remaining hand and end round")
    end_parser.set_defaults(func=cmd_end)

    reward_parser = subparsers.add_parser("reward", parents=[common], help="choose or skip a reward/event")
    reward_parser.add_argument("choice", nargs="?", help="reward index or card name")
    reward_parser.add_argument("--index", type=int, help="reward index to choose")
    reward_parser.add_argument("--kind", help="reward kind filter, such as gain, upgrade, shop, gold")
    reward_parser.add_argument("--number-index", type=int, help="upgrade number index")
    reward_parser.add_argument("--delta", type=int, choices=(-1, 1), help="upgrade delta")
    reward_parser.add_argument("--skip", action="store_true", help="skip current reward")
    reward_parser.set_defaults(func=cmd_reward)

    back_parser = subparsers.add_parser("back", parents=[common], help="return from the current reward sub-screen")
    back_parser.set_defaults(func=cmd_back)

    run_parser = subparsers.add_parser("run", parents=[common], help="run actions from a JSON file")
    run_parser.add_argument("actions_file")
    run_parser.set_defaults(func=cmd_run)
    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    if getattr(args, "func", None) == cmd_play and args.card is None and args.index is None:
        parser.error("play needs a card name or --index")
    if (
        getattr(args, "func", None) == cmd_reward
        and args.choice is None
        and args.index is None
        and args.kind is None
        and not args.skip
    ):
        parser.error("reward needs a choice, --index, --kind, or --skip")
    args.func(args)


if __name__ == "__main__":
    main()
