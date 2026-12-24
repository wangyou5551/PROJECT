#!/usr/bin/env python3
r"""M0 遥测派生指标：把 user://m0_log.jsonl 汇总成 6.3 用的表。

用法：
  python tools/telemetry_metrics.py <m0_log.jsonl> [--json out.json] [--csv out.csv]

只用 Python 标准库；不上传、不改日志。Windows 的 user:// 默认在：
  %APPDATA%\Godot\app_userdata\穿越尸潮 M0 白盒\m0_log.jsonl
"""
from __future__ import annotations

import argparse
import csv
import json
import statistics
import sys
from pathlib import Path
from typing import Any

if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:
        pass


def load_sessions(path: Path) -> tuple[dict[str, list[dict[str, Any]]], list[str], list[str]]:
    sessions: dict[str, list[dict[str, Any]]] = {}
    order: list[str] = []
    bad: list[str] = []
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        try:
            rec = json.loads(line)
        except Exception as exc:  # noqa: BLE001
            bad.append(f"line {lineno}: {exc}")
            continue
        sid = str(rec.get("session_id", "?"))
        if sid not in sessions:
            sessions[sid] = []
            order.append(sid)
        sessions[sid].append(rec)
    return sessions, order, bad


def by_event(rows: list[dict[str, Any]], name: str) -> list[dict[str, Any]]:
    return [r for r in rows if r.get("event") == name]


def median_or_none(values: list[float]) -> float | None:
    return round(statistics.median(values), 1) if values else None


def preview_to_landing_ms(rows: list[dict[str, Any]]) -> list[float]:
    # move_start.ms_since_preview + 随后 move_end.duration_ms（成功落位）
    out: list[float] = []
    pending: float | None = None
    for r in rows:
        ev = r.get("event")
        if ev == "move_start":
            msp = r.get("ms_since_preview")
            pending = float(msp) if isinstance(msp, (int, float)) else None
        elif ev == "move_end" and pending is not None:
            if not r.get("cancelled", False):
                out.append(pending + float(r.get("duration_ms", 600)))
            pending = None
    return out


def summarize(sid: str, rows: list[dict[str, Any]]) -> dict[str, Any]:
    starts = by_event(rows, "session_start")
    start = starts[0] if starts else {}
    runs = by_event(rows, "run_end")
    run = runs[-1] if runs else {}
    moves = by_event(rows, "move_start")
    cancels = by_event(rows, "selection_cancelled")
    total_ms = float(run.get("total_ms", rows[-1].get("t_ms", 0) if rows else 0))
    total_s = total_ms / 1000.0
    p2l = preview_to_landing_ms(rows)
    first_move = moves[0] if moves else None
    choice = "no_move"
    if first_move is not None:
        to_slot = str(first_move.get("to", ""))
        lane = to_slot.split("_")[0] if "_" in to_slot else to_slot
        choice = {"top": "save_top", "bottom": "save_bottom"}.get(lane, "other")
    return {
        "session_id": sid,
        "run_type": start.get("run_type", run.get("run_type", "")),
        "variant": start.get("variant", rows[0].get("variant", "") if rows else ""),
        "tester_id": str(start.get("tester_id", "")),
        "device_model": str(start.get("device_model", "")),
        "result": run.get("result", ""),
        "reason": run.get("reason", ""),
        "total_ms": int(total_ms),
        "total_s": round(total_s, 2),
        "total_moves": int(run.get("total_moves", len(moves))),
        "moves_per_90s": round(len(moves) / total_s * 90.0, 2) if total_s > 0 else 0.0,
        "leaks": int(run.get("leaks", 0)),
        "car_hp": run.get("car_hp"),
        "cancels": len(cancels),
        "preview_to_landing_ms": median_or_none(p2l),
        "preset_choice": choice if start.get("run_type") == "preset" else "",
    }


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="穿越尸潮 M0 遥测派生指标")
    ap.add_argument("log", help="m0_log.jsonl 路径")
    ap.add_argument("--json", default="", help="把汇总写到这个 JSON 文件")
    ap.add_argument("--csv", default="", help="把每场汇总写到这个 CSV 文件")
    args = ap.parse_args(argv)

    path = Path(args.log)
    if not path.exists():
        print(f"找不到日志: {path}", file=sys.stderr)
        return 2
    sessions, order, bad = load_sessions(path)
    rows = [summarize(sid, sessions[sid]) for sid in order]

    # 6.3：每个 tester 的第一场标准局是否至少主动换位 1 次
    first_standard: dict[str, dict[str, Any]] = {}
    for r in rows:
        if r["run_type"] != "standard":
            continue
        key = r["tester_id"].strip() or r["session_id"]
        first_standard.setdefault(key, r)
    first_std_n = len(first_standard)
    first_std_moved = sum(1 for r in first_standard.values() if r["total_moves"] >= 1)

    preset_rows = [r for r in rows if r["run_type"] == "preset"]
    choice_counts: dict[str, int] = {"save_top": 0, "save_bottom": 0, "no_move": 0, "other": 0}
    for r in preset_rows:
        choice_counts[r["preset_choice"] or "no_move"] += 1

    lines = []
    lines.append(f"文件: {path}")
    lines.append(f"会话数: {len(rows)}   坏行: {len(bad)}")
    lines.append("")
    lines.append("== 每场 ==")
    lines.append("| session | tester | 类型/变体 | 结果 | 秒 | 换位 | /90秒 | 漏怪 | 车 | 预告→落位中位ms | 取消 |")
    lines.append("|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rows:
        lines.append(
            "| %s | %s | %s/%s | %s | %.1f | %d | %.1f | %d | %s | %s | %d |"
            % (
                r["session_id"][:10], r["tester_id"] or "-", r["run_type"], r["variant"],
                r["result"] or "-", r["total_s"], r["total_moves"], r["moves_per_90s"],
                r["leaks"], "" if r["car_hp"] is None else r["car_hp"],
                "" if r["preview_to_landing_ms"] is None else r["preview_to_landing_ms"],
                r["cancels"],
            )
        )
    lines.append("")
    lines.append("== 6.3 相关 ==")
    if first_std_n:
        lines.append(f"首局标准局至少主动换位 1 次: {first_std_moved}/{first_std_n} = {first_std_moved / first_std_n * 100:.0f}% (阈值 ≥80%)")
    else:
        lines.append("首局标准局至少主动换位 1 次: 无标准局数据")
    if rows:
        vals = [r["moves_per_90s"] for r in rows if r["run_type"] == "standard" and r["total_s"] > 0]
        if vals:
            lines.append(f"每 90 秒等效换位（仅标准局，中位数）: {statistics.median(vals):.2f} (阈值 3–6；仅作参考)")
    p2l_all: list[float] = []
    for sid in order:
        p2l_all.extend(preview_to_landing_ms(sessions[sid]))
    lines.append(f"预告→落位中位时间: {median_or_none(p2l_all)} ms (阈值 ≤1500ms；含 0.6 秒移动；n={len(p2l_all)})")
    lines.append(f"1 点题选择: 救上路 {choice_counts['save_top']} / 救下路 {choice_counts['save_bottom']} / 不花点 {choice_counts['no_move']} / 其他 {choice_counts['other']} (n={len(preset_rows)})")
    lines.append("")
    lines.append("注意：以上是日志的算术汇总；6.3 的『能否说出理由』等要由观察员记录原话，不能由日志替代。")
    print("\n".join(lines))

    if args.json:
        Path(args.json).write_text(json.dumps({"sessions": rows, "summary": {
            "sessions": len(rows), "first_standard_n": first_std_n,
            "first_standard_moved": first_std_moved, "preset_choices": choice_counts,
            "preview_to_landing_median_ms": median_or_none(p2l_all),
            "bad_lines": bad,
        }}, ensure_ascii=False, indent=2), encoding="utf-8")
    if args.csv:
        keys = list(rows[0].keys()) if rows else ["session_id"]
        with Path(args.csv).open("w", encoding="utf-8-sig", newline="") as f:
            w = csv.DictWriter(f, fieldnames=keys)
            w.writeheader()
            for r in rows:
                w.writerow({k: r.get(k) for k in keys})
    if bad:
        print(f"\n坏行 {len(bad)} 条：", file=sys.stderr)
        for b in bad[:5]:
            print("  " + b, file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
