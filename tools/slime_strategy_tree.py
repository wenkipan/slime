#!/usr/bin/env python3
"""Search-tree playtest tools for 瓶中的史莱姆.

The first pass is intentionally pragmatic: Godot remains the source of truth
for rules, while this script owns search, agents, and balance reports.
"""

from __future__ import annotations

import argparse
import json
import random
import sys
import tempfile
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import slime_api


Action = dict[str, Any]
State = dict[str, Any]


GOOD_STATUSES = {
    "光合作用": 8.0,
    "共鸣": 7.0,
    "同化": 6.0,
    "迅捷": 5.0,
    "牺牲": 3.0,
    "肥胖": 2.0,
    "胃袋": 4.0,
    "成长": 5.0,
    "基因克隆": 5.0,
    "灵感": 6.0,
    "遗产": 3.0,
    "挽歌": 4.0,
}

BAD_STATUSES = {
    "腐蚀": 8.0,
    "寄生": 4.0,
    "饥饿": 4.0,
    "过敏": 6.0,
}

@dataclass
class SearchNode:
    export_state: State
    public_state: State
    legal_actions: list[Action]
    actions: list[Action] = field(default_factory=list)
    score: float = 0.0
    state_hash: str = ""
    terminal: bool = False


@dataclass
class SearchResult:
    best: SearchNode
    searched_nodes: int
    pruned_nodes: int
    depth_reached: int
    top_nodes: list[SearchNode]


class SlimeApiClient:
    def __init__(self, *, godot: str = "godot", seed: int | None = None, battle: int | None = None) -> None:
        self.godot = godot
        self.seed = seed
        self.battle = battle

    def _namespace(self, session: Path) -> argparse.Namespace:
        return argparse.Namespace(
            session=str(session),
            seed=self.seed,
            battle=self.battle,
            godot=self.godot,
            raw=True,
        )

    def call(self, *, state: State | None, actions: list[Action]) -> dict[str, Any]:
        with tempfile.TemporaryDirectory(prefix="slime_tree_") as tmpdir:
            session = Path(tmpdir) / "session.json"
            load_session = state is not None
            if state is not None:
                session.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")
            payload = slime_api.run_godot(
                self._namespace(session),
                actions=actions,
                load_session=load_session,
                save_session=False,
            )
        if not payload.get("ok", False):
            errors = "; ".join(str(error) for error in payload.get("errors", []))
            raise RuntimeError(errors or "Godot API call failed")
        return payload

    def snapshot(self, state: State | None = None) -> SearchNode:
        payload = self.call(state=state, actions=[{"type": "snapshot"}])
        action = payload["actions"][-1]
        return node_from_snapshot(action)

    def batch_eval(self, state: State, branches: list[dict[str, Any]]) -> list[dict[str, Any]]:
        if not branches:
            return []
        payload = self.call(state=state, actions=[{"type": "batch_eval", "branches": branches}])
        return payload["actions"][-1].get("branches", [])

    def batch_eval_states(self, scenarios: list[dict[str, Any]]) -> list[dict[str, Any]]:
        if not scenarios:
            return []
        payload = self.call(state=None, actions=[{"type": "batch_eval_states", "scenarios": scenarios}])
        return payload["actions"][-1].get("scenarios", [])


def node_from_snapshot(snapshot: dict[str, Any]) -> SearchNode:
    public_state = snapshot.get("state", {})
    return SearchNode(
        export_state=snapshot.get("export_state", {}),
        public_state=public_state,
        legal_actions=list(snapshot.get("legal_actions", [])),
        actions=[],
        score=float(snapshot.get("score", score_state(public_state))),
        state_hash=str(snapshot.get("state_hash", public_state.get("state_hash", ""))),
        terminal=bool(public_state.get("game_over")) or bool(public_state.get("awaiting_reward")),
    )


def node_from_branch(parent: SearchNode, branch: dict[str, Any], action: Action) -> SearchNode:
    public_state = branch.get("state", {})
    score = score_state(public_state)
    return SearchNode(
        export_state=branch.get("export_state", {}),
        public_state=public_state,
        legal_actions=list(branch.get("legal_actions", [])),
        actions=parent.actions + [clean_action(action)],
        score=score,
        state_hash=str(branch.get("state_hash", public_state.get("state_hash", ""))),
        terminal=bool(branch.get("terminal", False))
        or bool(public_state.get("game_over"))
        or bool(public_state.get("awaiting_reward")),
    )


def clean_action(action: Action) -> Action:
    ignored = {"label", "kind"}
    return {key: value for key, value in action.items() if key not in ignored}


def action_label(action: Action) -> str:
    if action.get("label"):
        return str(action["label"])
    if action.get("type") == "play":
        pieces = [f"打出 {action.get('card', action.get('index'))}"]
        if "target" in action:
            pieces.append(f"#{action['target']}")
        if "target_b" in action:
            pieces.append(f"#{action['target_b']}")
        if "status" in action:
            pieces.append(str(action["status"]))
        if "count" in action:
            pieces.append(f"x{action['count']}")
        if "discard_count" in action:
            pieces.append(f"弃{action['discard_count']}")
        return " ".join(pieces)
    if action.get("type") == "choose_reward":
        return f"奖励 {action.get('index')}"
    return str(action.get("type", action))


def is_battle_win(state: State) -> bool:
    if bool(state.get("awaiting_reward")):
        return True
    result = str(state.get("result", ""))
    return "完成" in result or "破裂" in result


def is_loss(state: State) -> bool:
    return bool(state.get("game_over")) and not is_battle_win(state)


def score_state(state: State) -> float:
    target = max(float(state.get("target_size") or 1.0), 1.0)
    total = float(state.get("total_size") or 0.0)
    score = 1000.0 * total / target
    score += float(state.get("gold") or 0) * 1.5
    score += float(state.get("slime_count") or 0) * 3.0
    score += float(state.get("max_rounds", 5) - state.get("current_round", 5)) * 8.0
    score -= float(state.get("plays_this_round") or 0) * 0.2
    score += float(state.get("deck_count") or 0) * 0.1

    for slime in state.get("slimes", []):
        statuses = slime.get("statuses") or {}
        for name, weight in GOOD_STATUSES.items():
            score += float(statuses.get(name, 0)) * weight
        for name, weight in BAD_STATUSES.items():
            score -= float(statuses.get(name, 0)) * weight
        if float(slime.get("size") or 0.0) <= 1.0:
            score -= 2.0

    if is_battle_win(state):
        score += 100000.0
        score += float(state.get("max_rounds", 5) - state.get("current_round", 5)) * 100.0
    elif is_loss(state):
        score -= 100000.0
    return score


def combat_actions(actions: list[Action]) -> list[Action]:
    return [action for action in actions if action.get("type") in {"play", "end_round", "end"}]


def reward_actions(actions: list[Action]) -> list[Action]:
    return [
        action
        for action in actions
        if action.get("type") in {"choose_reward", "skip_reward", "back_reward", "return_reward"}
    ]


def action_priority(action: Action) -> float:
    if action.get("type") in {"end_round", "end"}:
        return -10.0
    name = str(action.get("card", ""))
    priority = 0.0
    for token, value in {
        "甘露": 8,
        "喂食": 7,
        "王冠": 7,
        "揉捏": 6,
        "超载": 8,
        "精神分裂症": 7,
        "光合作用": 6,
        "迅捷": 6,
        "吞噬": 5,
        "融合": 4,
        "分裂": 3,
        "削肉": 2,
    }.items():
        if token in name:
            priority += value
    if "status" in action:
        priority += 0.5
    if "target_b" in action:
        priority += 0.2
    return priority


def ranked_actions(actions: list[Action], limit: int) -> list[Action]:
    ordered = sorted(actions, key=action_priority, reverse=True)
    return ordered[:limit] if limit > 0 else ordered


def plan_combat(
    client: SlimeApiClient,
    root: SearchNode,
    *,
    beam: int,
    depth: int,
    max_actions_per_node: int,
) -> SearchResult:
    frontier = [root]
    best = root
    searched = 0
    pruned = 0
    reached = 0

    for layer in range(depth):
        reached = layer + 1
        next_nodes: list[SearchNode] = []
        scenario_specs: list[tuple[SearchNode, list[Action]]] = []
        scenarios: list[dict[str, Any]] = []
        for node in frontier:
            if node.score > best.score:
                best = node
            if node.terminal or is_battle_win(node.public_state) or is_loss(node.public_state):
                next_nodes.append(node)
                continue
            actions = ranked_actions(combat_actions(node.legal_actions), max_actions_per_node)
            if not actions:
                continue
            branches = [
                {"id": str(index), "actions": [clean_action(action)]}
                for index, action in enumerate(actions)
            ]
            scenario_specs.append((node, actions))
            scenarios.append({
                "id": str(len(scenario_specs) - 1),
                "state": node.export_state,
                "branches": branches,
            })

        scenario_results = client.batch_eval_states(scenarios)
        for scenario in scenario_results:
            spec_index = int(scenario.get("id", -1))
            if spec_index < 0 or spec_index >= len(scenario_specs):
                continue
            node, actions = scenario_specs[spec_index]
            branch_results = scenario.get("branches", [])
            searched += len(branch_results)
            for action, branch in zip(actions, branch_results):
                if not branch.get("ok", False):
                    continue
                next_node = node_from_branch(node, branch, action)
                next_nodes.append(next_node)
                if next_node.score > best.score:
                    best = next_node

        deduped: dict[str, SearchNode] = {}
        for node in next_nodes:
            key = node.state_hash or json.dumps(node.export_state, sort_keys=True, ensure_ascii=False)
            current = deduped.get(key)
            if current is None or node.score > current.score:
                deduped[key] = node
            else:
                pruned += 1
        frontier = sorted(deduped.values(), key=lambda node: node.score, reverse=True)[:beam]
        if not frontier:
            break
        if is_battle_win(best.public_state):
            break

    top_nodes = sorted(frontier + [best], key=lambda node: node.score, reverse=True)[: min(5, beam)]
    return SearchResult(best=best, searched_nodes=searched, pruned_nodes=pruned, depth_reached=reached, top_nodes=top_nodes)


def choose_one_step(
    client: SlimeApiClient,
    node: SearchNode,
    actions: list[Action],
    *,
    rng: random.Random,
    agent: str,
    lookahead_depth: int = 0,
    beam: int = 8,
    max_actions_per_node: int = 16,
) -> SearchNode:
    if not actions:
        return node
    if agent == "random":
        action = rng.choice(actions)
        branches = [{"id": "0", "actions": [clean_action(action)]}]
        result = client.batch_eval(node.export_state, branches)[0]
        return node_from_branch(node, result, action) if result.get("ok", False) else node

    branches = [{"id": str(index), "actions": [clean_action(action)]} for index, action in enumerate(actions)]
    branch_results = client.batch_eval(node.export_state, branches)
    candidates: list[SearchNode] = []
    for action, branch in zip(actions, branch_results):
        if not branch.get("ok", False):
            continue
        candidate = node_from_branch(node, branch, action)
        candidate.score += reward_action_bonus(action, branch.get("state", {}), branch.get("export_state", {}))
        if lookahead_depth > 0 and not candidate.public_state.get("awaiting_reward") and not candidate.public_state.get("game_over"):
            lookahead = plan_combat(
                client,
                candidate,
                beam=beam,
                depth=lookahead_depth,
                max_actions_per_node=max_actions_per_node,
            )
            candidate.score = lookahead.best.score
        candidates.append(candidate)
    if not candidates:
        return node
    return max(candidates, key=lambda candidate: candidate.score)


def reward_action_bonus(action: Action, state: State, export_state: State) -> float:
    kind = str(action.get("kind", ""))
    bonus = 0.0
    if action.get("type") == "skip_reward":
        bonus -= 20.0
    if kind in {"gain", "shop_card"}:
        bonus += 18.0
    if kind == "upgrade":
        bonus += 14.0
    if kind in {"remove", "shop_remove_card"}:
        bonus += 8.0
    if kind == "shop_leave":
        bonus -= 4.0
    run_deck = export_state.get("run_deck") or state.get("run_deck") or []
    bonus += deck_quality(run_deck) * 0.2
    return bonus


def deck_quality(deck: list[Any]) -> float:
    score = 0.0
    for raw_name in deck:
        name = str(raw_name)
        if any(token in name for token in ["甘露", "喂食", "超载", "精神分裂症", "急速", "同化"]):
            score += 4.0
        elif any(token in name for token in ["分裂", "吞噬", "融合", "空瓶"]):
            score += 2.0
        else:
            score += 1.0
    return score


def run_full_agent(
    client: SlimeApiClient,
    *,
    agent: str,
    beam: int,
    depth: int,
    max_actions_per_node: int,
    max_battle: int,
    reward_lookahead_depth: int,
    max_steps: int,
    max_plans: int,
    rng: random.Random,
) -> tuple[SearchNode, dict[str, Any]]:
    node = client.snapshot()
    metrics: dict[str, Any] = {
        "played_cards": Counter(),
        "reward_choices": Counter(),
        "offered_cards": Counter(),
        "chosen_cards": Counter(),
        "searched_nodes": 0,
        "plans": 0,
    }
    guard = 0
    while guard < max_steps and not node.public_state.get("game_over"):
        guard += 1
        if int(node.public_state.get("battle", 1)) > max_battle:
            break
        if node.public_state.get("awaiting_reward"):
            record_reward_offers(metrics, node.public_state)
            actions = reward_actions(node.legal_actions)
            if agent == "greedy":
                actions = [a for a in actions if a.get("type") != "back_reward"] or actions
            before_reward_state = node.public_state
            node = choose_one_step(
                client,
                node,
                actions,
                rng=rng,
                agent=agent if agent in {"random", "greedy", "builder"} else "builder",
                lookahead_depth=reward_lookahead_depth if agent == "builder" else 0,
                beam=max(4, beam // 4),
                max_actions_per_node=max(8, max_actions_per_node // 2),
            )
            record_reward_action(metrics, node.actions[-1] if node.actions else {}, before_reward_state)
            continue

        if agent == "random":
            actions = combat_actions(node.legal_actions)
            node = choose_one_step(client, node, actions, rng=rng, agent="random")
            if node.actions:
                record_play_action(metrics, node.actions[-1])
            continue

        if int(metrics["plans"]) >= max_plans:
            break
        plan = plan_combat(
            client,
            node,
            beam=beam,
            depth=depth,
            max_actions_per_node=max_actions_per_node,
        )
        metrics["searched_nodes"] += plan.searched_nodes
        metrics["plans"] += 1
        if plan.best.actions == node.actions and not plan.best.terminal:
            break
        for action in plan.best.actions[len(node.actions) :]:
            record_play_action(metrics, action)
        node = plan.best
    return node, metrics


def record_play_action(metrics: dict[str, Any], action: Action) -> None:
    if action.get("type") == "play":
        metrics["played_cards"][str(action.get("card", action.get("index", "")))] += 1


def record_reward_offers(metrics: dict[str, Any], state: State) -> None:
    for reward in state.get("reward_choices", []):
        card_name = reward.get("card_name") or reward.get("name")
        if card_name:
            metrics["offered_cards"][str(card_name)] += 1


def record_reward_action(metrics: dict[str, Any], action: Action, state: State) -> None:
    if not action:
        return
    metrics["reward_choices"][str(action.get("kind", action.get("type", "")))] += 1
    index = action.get("index")
    if index is None:
        return
    for reward in state.get("reward_choices", []):
        if reward.get("index") == index:
            card_name = reward.get("card_name") or reward.get("name")
            if card_name:
                metrics["chosen_cards"][str(card_name)] += 1
            break


def seed_values(seed_start: int, seed_count: int) -> list[int]:
    return list(range(seed_start, seed_start + seed_count))


def print_plan(result: SearchResult) -> None:
    state = result.best.public_state
    print(
        "best score {:.1f} | battle {} round {} | total {:.1f}/{:.1f} | searched {} | pruned {}".format(
            result.best.score,
            state.get("battle"),
            state.get("current_round"),
            float(state.get("total_size") or 0.0),
            float(state.get("target_size") or 0.0),
            result.searched_nodes,
            result.pruned_nodes,
        )
    )
    print("actions:")
    if not result.best.actions:
        print("  (none)")
    for index, action in enumerate(result.best.actions, 1):
        print(f"  {index}. {action_label(action)}")
    print("top branches:")
    for node in result.top_nodes:
        print(
            "  score {:.1f} total {:.1f} round {} actions {}".format(
                node.score,
                float(node.public_state.get("total_size") or 0.0),
                node.public_state.get("current_round"),
                len(node.actions),
            )
        )


def command_plan(args: argparse.Namespace) -> None:
    client = SlimeApiClient(godot=args.godot, seed=args.seed, battle=args.battle)
    root = client.snapshot()
    result = plan_combat(
        client,
        root,
        beam=args.beam,
        depth=args.depth,
        max_actions_per_node=args.max_actions_per_node,
    )
    print_plan(result)
    if args.json:
        write_json(
            Path(args.json),
            {
                "best_actions": result.best.actions,
                "best_state": result.best.public_state,
                "score": result.best.score,
                "searched_nodes": result.searched_nodes,
                "pruned_nodes": result.pruned_nodes,
            },
        )


def command_bench(args: argparse.Namespace) -> None:
    rows: list[dict[str, Any]] = []
    aggregate_played: Counter[str] = Counter()
    for seed in seed_values(args.seed_start, args.seed_count):
        client = SlimeApiClient(godot=args.godot, seed=seed, battle=args.battle)
        root = client.snapshot()
        result = plan_combat(
            client,
            root,
            beam=args.beam,
            depth=args.depth,
            max_actions_per_node=args.max_actions_per_node,
        )
        for action in result.best.actions:
            if action.get("type") == "play":
                aggregate_played[str(action.get("card", ""))] += 1
        row = {
            "seed": seed,
            "battle": args.battle,
            "win": is_battle_win(result.best.public_state),
            "score": result.best.score,
            "total_size": result.best.public_state.get("total_size"),
            "target_size": result.best.public_state.get("target_size"),
            "round": result.best.public_state.get("current_round"),
            "actions": result.best.actions,
            "searched_nodes": result.searched_nodes,
        }
        rows.append(row)
        print(
            "seed {} {} total {:.1f}/{:.1f} round {} nodes {}".format(
                seed,
                "WIN" if row["win"] else "LOSS",
                float(row["total_size"] or 0.0),
                float(row["target_size"] or 0.0),
                row["round"],
                row["searched_nodes"],
            )
        )
    summary = summarize_rows(rows)
    summary["played_cards"] = dict(aggregate_played.most_common())
    print_summary(summary)
    write_outputs(args, rows, summary)


def command_run(args: argparse.Namespace) -> None:
    rows: list[dict[str, Any]] = []
    aggregate = {
        "played_cards": Counter(),
        "reward_choices": Counter(),
        "offered_cards": Counter(),
        "chosen_cards": Counter(),
    }
    for seed in seed_values(args.seed_start, args.seed_count):
        client = SlimeApiClient(godot=args.godot, seed=seed, battle=args.battle)
        final_node, metrics = run_full_agent(
            client,
            agent=args.agent,
            beam=args.beam,
            depth=args.depth,
            max_actions_per_node=args.max_actions_per_node,
            max_battle=args.max_battle,
            reward_lookahead_depth=args.reward_lookahead_depth,
            max_steps=args.max_steps,
            max_plans=args.max_plans,
            rng=random.Random(seed),
        )
        for key in aggregate:
            aggregate[key].update(metrics[key])
        row = {
            "seed": seed,
            "agent": args.agent,
            "win": is_battle_win(final_node.public_state),
            "game_over": final_node.public_state.get("game_over"),
            "battle": final_node.public_state.get("battle"),
            "round": final_node.public_state.get("current_round"),
            "score": final_node.score,
            "total_size": final_node.public_state.get("total_size"),
            "target_size": final_node.public_state.get("target_size"),
            "actions": final_node.actions,
            "searched_nodes": metrics["searched_nodes"],
            "plans": metrics["plans"],
        }
        rows.append(row)
        print(
            "seed {} {} battle {} total {:.1f}/{:.1f} nodes {}".format(
                seed,
                "WIN" if row["win"] else ("DONE" if row["battle"] > args.max_battle else "LOSS"),
                row["battle"],
                float(row["total_size"] or 0.0),
                float(row["target_size"] or 0.0),
                row["searched_nodes"],
            )
        )
    summary = summarize_rows(rows)
    for key, counter in aggregate.items():
        summary[key] = dict(counter.most_common())
    print_summary(summary)
    write_outputs(args, rows, summary)


def summarize_rows(rows: list[dict[str, Any]]) -> dict[str, Any]:
    if not rows:
        return {"runs": 0, "wins": 0, "win_rate": 0.0}
    wins = sum(1 for row in rows if row.get("win"))
    avg_total = sum(float(row.get("total_size") or 0.0) for row in rows) / len(rows)
    avg_nodes = sum(int(row.get("searched_nodes") or 0) for row in rows) / len(rows)
    return {
        "runs": len(rows),
        "wins": wins,
        "win_rate": wins / len(rows),
        "avg_total_size": avg_total,
        "avg_searched_nodes": avg_nodes,
    }


def print_summary(summary: dict[str, Any]) -> None:
    print(
        "summary: runs {runs} wins {wins} win_rate {win_rate:.1%} avg_total {avg_total_size:.1f} avg_nodes {avg_searched_nodes:.1f}".format(
            **summary
        )
    )
    for key in ["played_cards", "reward_choices", "chosen_cards"]:
        values = summary.get(key)
        if values:
            top = ", ".join(f"{name}:{count}" for name, count in list(values.items())[:10])
            print(f"{key}: {top}")


def write_outputs(args: argparse.Namespace, rows: list[dict[str, Any]], summary: dict[str, Any]) -> None:
    if getattr(args, "jsonl", None):
        path = Path(args.jsonl)
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("w", encoding="utf-8") as handle:
            for row in rows:
                handle.write(json.dumps(row, ensure_ascii=False) + "\n")
    if getattr(args, "markdown", None):
        path = Path(args.markdown)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(markdown_report(rows, summary), encoding="utf-8")


def markdown_report(rows: list[dict[str, Any]], summary: dict[str, Any]) -> str:
    lines = [
        "# Slime Strategy Tree Report",
        "",
        f"- runs: {summary.get('runs', 0)}",
        f"- wins: {summary.get('wins', 0)}",
        f"- win_rate: {float(summary.get('win_rate', 0.0)):.1%}",
        f"- avg_total_size: {float(summary.get('avg_total_size', 0.0)):.1f}",
        f"- avg_searched_nodes: {float(summary.get('avg_searched_nodes', 0.0)):.1f}",
        "",
        "## Top Played Cards",
    ]
    for name, count in list((summary.get("played_cards") or {}).items())[:20]:
        lines.append(f"- {name}: {count}")
    if summary.get("reward_choices"):
        lines.extend(["", "## Reward Choices"])
        for name, count in list(summary["reward_choices"].items())[:20]:
            lines.append(f"- {name}: {count}")
    lines.extend(["", "## Runs"])
    for row in rows:
        lines.append(
            "- seed {seed}: {result}, battle {battle}, round {round}, total {total_size}/{target_size}, nodes {searched_nodes}".format(
                result="WIN" if row.get("win") else "LOSS",
                **row,
            )
        )
    return "\n".join(lines) + "\n"


def write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Strategy-tree tools for 瓶中的史莱姆.")
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--godot", default="godot")
    common.add_argument("--seed", type=int, default=42)
    common.add_argument("--battle", type=int, default=1)
    common.add_argument("--beam", type=int, default=32)
    common.add_argument("--depth", type=int, default=8)
    common.add_argument("--max-actions-per-node", type=int, default=48)

    subparsers = parser.add_subparsers(required=True)

    plan_parser = subparsers.add_parser("plan", parents=[common], help="plan one battle from a fresh seed")
    plan_parser.add_argument("--json", help="write detailed JSON result")
    plan_parser.set_defaults(func=command_plan)

    bench_parser = subparsers.add_parser("bench", parents=[common], help="benchmark one battle over seeds")
    bench_parser.add_argument("--seed-start", type=int, default=1)
    bench_parser.add_argument("--seed-count", type=int, default=20)
    bench_parser.add_argument("--jsonl", help="write per-seed JSONL")
    bench_parser.add_argument("--markdown", help="write markdown report")
    bench_parser.set_defaults(func=command_bench)

    run_parser = subparsers.add_parser("run", parents=[common], help="run a multi-battle agent")
    run_parser.add_argument("--agent", choices=["random", "greedy", "beam", "builder"], default="builder")
    run_parser.add_argument("--seed-start", type=int, default=1)
    run_parser.add_argument("--seed-count", type=int, default=10)
    run_parser.add_argument("--max-battle", type=int, default=3)
    run_parser.add_argument("--max-steps", type=int, default=30)
    run_parser.add_argument("--max-plans", type=int, default=8)
    run_parser.add_argument("--reward-lookahead-depth", type=int, default=0)
    run_parser.add_argument("--jsonl", help="write per-seed JSONL")
    run_parser.add_argument("--markdown", help="write markdown report")
    run_parser.set_defaults(func=command_run)

    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    try:
        args.func(args)
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
