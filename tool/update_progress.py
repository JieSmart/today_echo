#!/usr/bin/env python3
"""更新 progress.json：任务进度、状态、备注、事件流与总进度。

用法：
  python3 tool/update_progress.py <task_id> <progress 0-100> <status> <note> <event>
"""
import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILE = ROOT / "docs/specs/logging-overhaul/progress.json"
CST = timezone(timedelta(hours=8))


def main() -> None:
    if len(sys.argv) < 6:
        raise SystemExit(__doc__)
    task_id, progress, status, note, event = sys.argv[1:6]
    data = json.loads(FILE.read_text())
    now = datetime.now(CST).isoformat(timespec="seconds")
    found = False
    for task in data["tasks"]:
        if task["id"] == task_id:
            task["progress"] = int(progress)
            task["status"] = status
            task["note"] = note
            found = True
            break
    if not found:
        raise SystemExit(f"unknown task: {task_id}")
    total = sum(t["durationDays"] for t in data["tasks"])
    done = sum(t["progress"] / 100 * t["durationDays"] for t in data["tasks"])
    data["overallPercent"] = round(done / total * 100)
    data["currentTask"] = next(
        (f'{t["id"]} {t["name"]}' for t in data["tasks"] if t["status"] == "进行中"),
        "全部完成",
    )
    data["updatedAt"] = now
    data.setdefault("events", []).append({"time": now, "message": event})
    data["events"] = data["events"][-60:]
    FILE.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    print(f'{task_id} -> {progress}% {status}; overall {data["overallPercent"]}%')


if __name__ == "__main__":
    main()
