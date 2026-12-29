#!/usr/bin/env python3
"""Stage gates for a game project. A stage passes only with evidence, in order.

State is kept in game-workflow.json in the game repository. The tool checks that
evidence is present and complete. It cannot judge it or prove who approved it.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

STATE = "game-workflow.json"
DEFINITION = Path(__file__).resolve().parent.parent / "templates" / "GAME_WORKFLOW.json"


def stages():
    return json.loads(DEFINITION.read_text())["stages"]


def load(root):
    path = root / STATE
    if not path.exists():
        sys.exit(f"no {STATE} in {root}; run init first")
    return json.loads(path.read_text())


def save(root, state):
    (root / STATE).write_text(json.dumps(state, indent=2) + "\n")


def evidence_error(root, value):
    path = (root / value).resolve()
    if not path.is_relative_to(root.resolve()):
        return "is outside the game repository"
    if not path.is_file() or path.stat().st_size == 0:
        return "is missing or empty"
    return None


def problems(root, stage, record):
    """Return every reason why this stage cannot pass."""
    found = []
    evidence = record.get("evidence", {})
    for key, what in stage["evidence"].items():
        if not evidence.get(key):
            found.append(f"evidence '{key}' not recorded: {what}")
            continue
        error = evidence_error(root, evidence[key])
        if error:
            found.append(f"evidence '{key}' {error}: {evidence[key]}")
    scores = record.get("scores", {})
    for key, minimum in stage.get("scores", {}).items():
        if key not in scores:
            found.append(f"score '{key}' not recorded (minimum {minimum})")
        elif not minimum <= scores[key] <= 100:
            found.append(f"score '{key}' is {scores[key]}, needs {minimum} to 100")
    if stage.get("owner_approval") and not record.get("owner_approval", "").strip():
        found.append("owner has not approved: record their own words with 'approve'")
    return found


def current(state):
    for stage in stages():
        if not state["stages"].get(stage["id"], {}).get("passed_commit"):
            return stage
    return None


def head(root):
    result = subprocess.run(["git", "-C", str(root), "rev-parse", "HEAD"],
                            capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else "uncommitted"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", type=Path, default=Path("."))
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("init")
    commands.add_parser("status")
    commands.add_parser("check")
    commands.add_parser("pass")
    add = commands.add_parser("evidence")
    add.add_argument("key")
    add.add_argument("path")
    score = commands.add_parser("score")
    score.add_argument("key")
    score.add_argument("value", type=int)
    approve = commands.add_parser("approve")
    approve.add_argument("words")
    reopen = commands.add_parser("reopen")
    reopen.add_argument("stage", choices=[s["id"] for s in stages()])
    require = commands.add_parser("require")
    require.add_argument("stage", choices=[s["id"] for s in stages()])
    args = parser.parse_args(argv)
    root = args.root

    if args.command == "init":
        if (root / STATE).exists():
            sys.exit(f"{STATE} already exists; not overwriting")
        save(root, {"version": 1, "stages": {}})
        print(f"created {STATE}")
        return 0

    state = load(root)
    order = [s["id"] for s in stages()]

    if args.command == "status":
        now = current(state)
        for stage in stages():
            done = state["stages"].get(stage["id"], {}).get("passed_commit")
            mark = "passed" if done else ("CURRENT" if now and stage["id"] == now["id"] else "locked")
            print(f"{mark:8} {stage['id']}: {stage['goal']}")
        return 0

    if args.command == "require":
        missing = [i for i in order[: order.index(args.stage) + 1]
                   if not state["stages"].get(i, {}).get("passed_commit")]
        if missing:
            print("not passed: " + ", ".join(missing))
            return 1
        print(f"passed through {args.stage}")
        return 0

    if args.command == "reopen":
        for stage_id in order[order.index(args.stage):]:
            state["stages"].pop(stage_id, None)
        save(root, state)
        print(f"reopened {args.stage} and every later stage")
        return 0

    stage = current(state)
    if stage is None:
        print("all stages passed")
        return 0
    record = state["stages"].setdefault(stage["id"], {})

    if args.command == "evidence":
        if args.key not in stage["evidence"]:
            sys.exit(f"stage '{stage['id']}' expects: {', '.join(stage['evidence'])}")
        error = evidence_error(root, args.path)
        if error:
            sys.exit(f"{args.path} {error}")
        record.setdefault("evidence", {})[args.key] = args.path
    elif args.command == "score":
        if args.key not in stage.get("scores", {}):
            sys.exit(f"stage '{stage['id']}' has no score '{args.key}'")
        record.setdefault("scores", {})[args.key] = args.value
    elif args.command == "approve":
        if not stage.get("owner_approval"):
            sys.exit(f"stage '{stage['id']}' needs no approval")
        record["owner_approval"] = args.words
    else:
        found = problems(root, stage, record)
        if found:
            print(f"{stage['id']} is blocked:")
            print("\n".join("  - " + p for p in found))
            return 1
        if args.command == "check":
            print(f"{stage['id']} is ready to pass")
            return 0
        record["passed_commit"] = head(root)
        print(f"passed {stage['id']}")
    save(root, state)
    return 0


if __name__ == "__main__":
    sys.exit(main())
