#!/usr/bin/env python3
"""Command line API for playtesting the Godot slime prototype."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


PROJECT_DIR = Path(__file__).resolve().parents[1]
GODOT_PROJECT = PROJECT_DIR / "godot_game"
DEFAULT_SESSION = Path("/tmp/slime_api_session.json")
MARKER = "SLIME_API_JSON "


def fmt(value: Any) -> str:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return str(value)
    if number.is_integer():
        return str(int(number))
    return f"{number:.1f}"


def reward_tag_text(reward: dict[str, Any]) -> str:
    tag = reward.get("tag")
    return f" tag:{tag}" if tag else ""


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
    log_handle = tempfile.NamedTemporaryFile("w", suffix=".log", delete=False, encoding="utf-8")
    log_path = Path(log_handle.name)
    log_handle.close()

    cmd = [
        args.godot,
        "--headless",
        "--log-file",
        str(log_path),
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

    completed = subprocess.run(
        cmd,
        cwd=PROJECT_DIR,
        text=True,
        capture_output=True,
        check=False,
    )
    if temp_path is not None:
        temp_path.unlink(missing_ok=True)
    log_text = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
    log_path.unlink(missing_ok=True)

    payload = parse_payload(completed.stdout)
    if payload is None:
        sys.stderr.write(completed.stdout)
        sys.stderr.write(completed.stderr)
        sys.stderr.write(log_text)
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

    result = state.get("result") or ""
    print(
        "回合 {}/{} | 总体积 {}/{} | 个体 {} | 金币 {} | 已选 #{} | 牌堆 {} 抽 / {} 弃".format(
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
    if state.get("game_over"):
        print(f"结束: {result or '游戏结束'}")
    if state.get("awaiting_reward"):
        print(f"等待奖励选择: {state.get('reward_stage')}")
        for reward in state.get("reward_choices", []):
            kind = reward.get("kind", "")
            if kind == "upgrade":
                card = reward.get("card") or {}
                print(
                    "  [{}] 升级 {} [{}] - {}".format(
                        reward.get("index"),
                        f"{reward.get('card_name')}{reward_tag_text(reward)}",
                        card.get("rarity", ""),
                        card.get("description", ""),
                    )
                )
                for number in reward.get("numbers", []):
                    print(
                        "      数字{} = {}，选择时可传 --number-index {} --delta 1/-1".format(
                            number.get("index"),
                            number.get("text"),
                            number.get("index"),
                        )
                    )
            elif kind == "remove":
                card = reward.get("card") or {}
                print(
                    "  [{}] 删除 {} x{} [{}] - {}".format(
                        reward.get("index"),
                        reward.get("card_name"),
                        reward.get("count"),
                        card.get("rarity", ""),
                        card.get("description", ""),
                    )
                )
            elif kind == "shop_card":
                sold = "已售出" if reward.get("sold") else ("可购买" if reward.get("affordable") else "金币不足")
                print(
                    "  [{}] 购买 {} [{}] {}金币 {} - {}".format(
                        reward.get("index"),
                        f"{reward.get('card_name')}{reward_tag_text(reward)}",
                        reward.get("rarity", ""),
                        reward.get("price"),
                        sold,
                        reward.get("description", ""),
                    )
                )
            elif kind == "shop_remove_card":
                card = reward.get("card") or {}
                afford = "可购买" if reward.get("affordable") else "金币不足"
                print(
                    "  [{}] 付费删除 {} x{} {}金币 {} - {}".format(
                        reward.get("index"),
                        reward.get("card_name"),
                        reward.get("count"),
                        reward.get("price"),
                        afford,
                        card.get("description", ""),
                    )
                )
            elif kind in {"shop_remove_service", "shop_refresh", "shop_leave"}:
                afford = "可用" if reward.get("affordable") else "金币不足"
                print(
                    "  [{}] {} {}金币 {} - {}".format(
                        reward.get("index"),
                        reward.get("name"),
                        reward.get("price"),
                        afford,
                        reward.get("description"),
                    )
                )
            else:
                print(
                    "  [{}] {} [{}] - {}".format(
                        reward.get("index"),
                        f"{reward.get('name')}{reward_tag_text(reward)}",
                        reward.get("rarity", reward.get("kind", "")),
                        reward.get("description"),
                    )
                )
    negative = state.get("upcoming_negative") or {}
    if negative:
        print(f"本回合负面卡: {negative.get('name')} - {negative.get('description')}")
    round_preview = state.get("round_end_preview")
    if round_preview:
        print("回合末预览:")
        for line in str(round_preview).splitlines():
            print(f"  {line}")

    print("史莱姆:")
    for slime in state.get("slimes", []):
        print(
            "  #{} size {} {}".format(
                slime.get("id"),
                fmt(slime.get("size")),
                status_text(slime.get("statuses") or {}),
            )
        )

    print("手牌:")
    hand = state.get("hand", [])
    if not hand:
        print("  (空)")
    for card in hand:
        disabled = "不可用" if card.get("disabled") else "可用"
        print(
            "  [{}] {} [{}] {} - {}".format(
                card.get("index"),
                card.get("name"),
                disabled,
                card.get("target_mode"),
                card.get("description"),
            )
        )
        preview = card.get("preview")
        if preview:
            print(f"      预览: {preview}")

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
    action = {"type": "select", "slime_id": args.slime_id}
    output(run_godot(args, actions=[action]), args.raw)


def cmd_play(args: argparse.Namespace) -> None:
    action: dict[str, Any] = {"type": "play", "card": args.card}
    if args.index is not None:
        action.pop("card")
        action["index"] = args.index
    if args.target is not None:
        action["target"] = args.target
    if args.target_b is not None:
        action["target_b"] = args.target_b
    if args.status is not None:
        action["status"] = args.status
    if args.count is not None:
        action["count"] = args.count
    if args.discard_count is not None:
        action["discard_count"] = args.discard_count
    output(run_godot(args, actions=[action]), args.raw)


def cmd_end(args: argparse.Namespace) -> None:
    output(run_godot(args, actions=[{"type": "end_round"}]), args.raw)


def cmd_reward(args: argparse.Namespace) -> None:
    if args.skip:
        action: dict[str, Any] = {"type": "skip_reward"}
    elif args.index is not None:
        action = {"type": "choose_reward"}
        action["index"] = args.index
    elif args.reward_type is not None:
        action = {"type": "choose_reward"}
        action["reward_type"] = args.reward_type
    elif args.card is not None and args.card.isdigit():
        action = {"type": "choose_reward"}
        action["index"] = int(args.card)
    else:
        action = {"type": "choose_reward"}
        action["card"] = args.card
    if args.number_index is not None:
        action["number_index"] = args.number_index
    if args.delta is not None:
        action["delta"] = args.delta
    output(run_godot(args, actions=[action]), args.raw)


def cmd_run(args: argparse.Namespace) -> None:
    output(run_godot(args, actions_path=Path(args.actions_file)), args.raw)


def build_parser() -> argparse.ArgumentParser:
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--session", default=str(DEFAULT_SESSION), help="state file to load/save")
    common.add_argument("--seed", type=int, help="deterministic seed for a new session")
    common.add_argument("--battle", type=int, help="battle number from map.md")
    common.add_argument("--godot", default="godot", help="Godot executable")
    common.add_argument("--raw", action="store_true", help="print raw JSON")

    parser = argparse.ArgumentParser(
        description="Playtest API for 瓶中的史莱姆. Examples: new, play 甘露, play 分裂 --target 1, end.",
    )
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
    play_parser.add_argument("--count", type=int, help="x value for cards such as 复仇")
    play_parser.add_argument("--discard-count", type=int, help="x value for 诀别礼")
    play_parser.set_defaults(func=cmd_play)

    end_parser = subparsers.add_parser("end", parents=[common], help="discard remaining hand and end round")
    end_parser.set_defaults(func=cmd_end)

    reward_parser = subparsers.add_parser("reward", parents=[common], help="choose or skip a non-combat event/reward")
    reward_parser.add_argument("card", nargs="?", help="event, reward card name, or displayed index to choose")
    reward_parser.add_argument("--index", type=int, help="reward index to choose")
    reward_parser.add_argument("--type", dest="reward_type", help="event type: gain, upgrade, remove, shop, gold, slime_upgrade")
    reward_parser.add_argument("--number-index", type=int, help="which displayed card-face number to adjust for upgrade rewards")
    reward_parser.add_argument("--delta", type=int, choices=(-1, 1), help="adjust selected upgrade number by -1 or +1")
    reward_parser.add_argument("--skip", action="store_true", help="skip the current event and continue the timeline")
    reward_parser.set_defaults(func=cmd_reward)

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
        and args.card is None
        and args.index is None
        and args.reward_type is None
        and not args.skip
    ):
        parser.error("reward needs a card name, --index, --type, or --skip")
    args.func(args)


if __name__ == "__main__":
    main()
