#!/usr/bin/env python3
"""Print one line per benchmark result file (c001.json, c004.json, ...).

Usage:  python3 scripts/summarize.py results/raw
"""
import glob
import json
import os
import sys

folder = sys.argv[1] if len(sys.argv) > 1 else "results/raw"
files = sorted(glob.glob(os.path.join(folder, "c*.json")))
if not files:
    sys.exit(f"No result files found in {folder}")

columns = [
    ("concurrency", lambda d: d["max_concurrency"]),
    ("ok_requests", lambda d: d["completed"]),
    ("out_tok/s", lambda d: round(d["output_throughput"])),
    ("per_request_tok/s", lambda d: round(d["output_throughput"] / d["max_concurrency"])),
    ("ttft_mean_ms", lambda d: round(d["mean_ttft_ms"])),
    ("ttft_p95_ms", lambda d: round(d["p95_ttft_ms"])),
    ("tpot_mean_ms", lambda d: round(d["mean_tpot_ms"], 1)),
    ("itl_p99_ms", lambda d: round(d["p99_itl_ms"], 1)),
    ("e2e_mean_ms", lambda d: round(d["mean_e2el_ms"])),
]

rows = [[str(name) for name, _ in columns]]
for path in files:
    with open(path) as f:
        data = json.load(f)
    rows.append([str(get(data)) for _, get in columns])

widths = [max(len(row[i]) for row in rows) for i in range(len(columns))]
for row in rows:
    print("  ".join(cell.rjust(widths[i]) for i, cell in enumerate(row)))
