#!/usr/bin/env python3
"""Benchmark harness comparing Chai against host CPython 3."""

import argparse
import os
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def run_once(cmd, measure_bin=None):
    """Execute cmd once, returning (exit_code, stdout_bytes, stderr_bytes, elapsed_ms, maxrss_kib)."""
    if measure_bin and Path(measure_bin).exists():
        proc = subprocess.run([measure_bin, *cmd], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        lines = proc.stderr.splitlines()
        for i in range(len(lines) - 1, -1, -1):
            if lines[i].startswith(b"__MEASURE__ "):
                parts = lines[i].decode("ascii").split()
                dt_ms = int(parts[1]) / 1e6
                rss_kib = float(int(parts[2]))
                code = int(parts[3])
                clean_err = b"\n".join(lines[:i] + lines[i + 1:])
                return code, proc.stdout, clean_err, dt_ms, rss_kib
    with tempfile.TemporaryFile() as out_f, tempfile.TemporaryFile() as err_f:
        t0 = time.perf_counter()
        proc = subprocess.Popen(cmd, stdout=out_f, stderr=err_f)
        _, status, rusage = os.wait4(proc.pid, 0)
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        exit_code = os.waitstatus_to_exitcode(status)
        proc.returncode = exit_code

        out_f.seek(0)
        err_f.seek(0)
        stdout = out_f.read()
        stderr = err_f.read()

    rss_kib = rusage.ru_maxrss / 1024.0 if sys.platform == "darwin" else float(rusage.ru_maxrss)
    return exit_code, stdout, stderr, elapsed_ms, rss_kib


def benchmark_workload(cmd, runs, measure_bin=None):
    """Run cmd `runs` times and return (median_ms, median_rss_kib)."""
    times = []
    rss_vals = []
    for _ in range(runs):
        code, _, stderr, elapsed_ms, rss_kib = run_once(cmd, measure_bin)
        if code != 0:
            raise RuntimeError(
                f"Command {' '.join(cmd)} failed with exit code {code}:\n"
                f"{stderr.decode('utf-8', errors='replace')}"
            )
        times.append(elapsed_ms)
        rss_vals.append(rss_kib)
    return statistics.median(times), statistics.median(rss_vals)


def get_version(cmd):
    code, stdout, stderr, _, _ = run_once(cmd)
    text = (stdout or stderr).decode("utf-8", errors="replace").strip().splitlines()
    return text[0] if code == 0 and text else "unknown"


def fmt_ratio(a, b):
    if b == 0:
        return "n/a"
    return f"{a / b:.2f}x"


def main():
    parser = argparse.ArgumentParser(
        description="Benchmark Chai against host CPython 3 with byte-for-byte stdout verification."
    )
    parser.add_argument(
        "--bin",
        dest="chai_bin",
        default="./build/chai_a64",
        help="Path to Chai binary (default: ./build/chai_a64)",
    )
    parser.add_argument(
        "--runs",
        type=int,
        default=5,
        help="Timed runs per standard workload (default: 5)",
    )
    parser.add_argument(
        "--startup-runs",
        type=int,
        default=15,
        help="Timed runs for startup workload (default: 15)",
    )
    parser.add_argument(
        "--filter",
        default="",
        help="Only run workloads whose filename contains this substring",
    )
    parser.add_argument(
        "--measure",
        default="",
        help="Path to freestanding bench_measure helper for true peak RSS",
    )
    args = parser.parse_args()

    if args.runs < 1 or args.startup_runs < 1:
        sys.exit("Error: --runs and --startup-runs must be >= 1")

    chai_path = Path(args.chai_bin)
    if not chai_path.is_file():
        sys.exit(f"Error: Chai binary not found: {chai_path}")

    workloads_dir = Path(__file__).resolve().parent / "workloads"
    workloads = sorted(workloads_dir.glob("*.py"))
    if args.filter:
        workloads = [w for w in workloads if args.filter in w.name]
    if not workloads:
        sys.exit(f"Error: No workloads found in {workloads_dir} matching filter {args.filter!r}")

    python_bin = sys.executable
    chai_size_bytes = chai_path.stat().st_size
    chai_ver = get_version([str(chai_path), "--version"])
    py_ver = get_version([python_bin, "--version"])

    print(f"Chai:    {chai_path} ({chai_ver}, {chai_size_bytes:,} bytes / {chai_size_bytes / 1024.0:.1f} KiB)")
    print(f"CPython: {python_bin} ({py_ver})")
    print(f"Runs:    {args.runs} (startup: {args.startup_runs}), median of timed runs after 1 verification warmup")
    print()

    rows = []
    for wl in workloads:
        chai_cmd = [str(chai_path), str(wl)]
        py_cmd = [python_bin, str(wl)]

        # Verification + warmup run
        c_code, c_out, c_err, _, _ = run_once(chai_cmd)
        p_code, p_out, p_err, _, _ = run_once(py_cmd)

        if p_code != 0:
            sys.exit(
                f"FAIL [{wl.name}]: CPython exited with {p_code}\n"
                f"{p_err.decode('utf-8', errors='replace')}"
            )
        if c_code != 0:
            sys.exit(
                f"FAIL [{wl.name}]: Chai exited with {c_code}\n"
                f"{c_err.decode('utf-8', errors='replace')}"
            )
        if c_out != p_out:
            sys.exit(
                f"MISMATCH [{wl.name}]: Chai stdout != CPython stdout\n"
                f"  CPython ({len(p_out)} B): {p_out!r}\n"
                f"  Chai    ({len(c_out)} B): {c_out!r}"
            )

        runs = args.startup_runs if "startup" in wl.stem else args.runs
        chai_ms, chai_rss = benchmark_workload(chai_cmd, runs, args.measure or None)
        py_ms, py_rss = benchmark_workload(py_cmd, runs, args.measure or None)

        rows.append((wl.stem, chai_ms, py_ms, chai_rss, py_rss))

    headers = [
        "Workload",
        "Chai (ms)",
        "CPython (ms)",
        "Chai / CPy",
        "Chai RSS (KiB)",
        "CPy RSS (KiB)",
        "RSS Ratio",
    ]
    formatted = [
        [
            name,
            f"{c_ms:.2f}",
            f"{p_ms:.2f}",
            fmt_ratio(c_ms, p_ms),
            f"{c_rss:.0f}",
            f"{p_rss:.0f}",
            fmt_ratio(c_rss, p_rss),
        ]
        for name, c_ms, p_ms, c_rss, p_rss in rows
    ]

    widths = [
        max(len(headers[i]), max(len(r[i]) for r in formatted))
        for i in range(len(headers))
    ]

    def fmt_row(cells, align_right_from=1):
        out = []
        for i, cell in enumerate(cells):
            if i >= align_right_from:
                out.append(cell.rjust(widths[i]))
            else:
                out.append(cell.ljust(widths[i]))
        return "| " + " | ".join(out) + " |"

    sep = "| " + " | ".join(
        ("-" * (w - 1) + ":") if i >= 1 else ("-" * w)
        for i, w in enumerate(widths)
    ) + " |"

    print(fmt_row(headers, align_right_from=len(headers)))
    print(sep)
    for r in formatted:
        print(fmt_row(r))


if __name__ == "__main__":
    main()
