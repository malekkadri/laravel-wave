"""Plot the raw PHP-FPM endurance measurements and summarize the steady window."""

import argparse
from collections import defaultdict
import csv
import json
from pathlib import Path
import statistics

import matplotlib.pyplot as plt


def tsv(path):
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle, delimiter="\t"))


def slope_per_hour(samples):
    origin = samples[0][0]
    x = [(epoch - origin) / 3600 for epoch, _ in samples]
    return statistics.linear_regression(x, [value for _, value in samples]).slope


def stats(samples):
    start = samples[0][0]
    stop = samples[-1][0]
    early = statistics.median(value for epoch, value in samples if epoch < start + 600)
    late = statistics.median(value for epoch, value in samples if epoch > stop - 600)
    return {
        "first_10_min_median_mib": round(early, 3),
        "last_10_min_median_mib": round(late, 3),
        "median_delta_mib": round(late - early, 3),
        "slope_mib_per_hour": round(slope_per_hour(samples), 3),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("artifacts", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    phases = tsv(args.artifacts / "endurance-phases.tsv")
    samples = tsv(args.artifacts / "endurance-samples.tsv")
    processes = tsv(args.artifacts / "fpm-processes.tsv")
    if len(samples) < 2 or not processes:
        raise ValueError("Incomplete endurance samples")

    origin = int(phases[0]["start_unix"])
    by_time = defaultdict(list)
    for row in processes:
        by_time[int(row["epoch"])].append(row)
    by_pid = defaultdict(list)
    points = []
    state_by_epoch = {int(row["epoch"]): row for row in samples}
    for epoch, rows in sorted(by_time.items()):
        if epoch not in state_by_epoch:
            continue
        sample = state_by_epoch[epoch]
        for row in rows:
            if row["pss_kib"].isdigit():
                by_pid[row["pid"], row["start_ticks"]].append((epoch, int(row["pss_kib"]) / 1024))
        pss = [int(row["pss_kib"]) for row in rows if row["pss_kib"].isdigit()]
        points.append({
            "epoch": epoch,
            "phase": sample["phase"],
            "active": int(sample["active"]),
            "redis": int(sample["redis_subscribers"]),
            "rss": sum(int(row["rss_kib"]) for row in rows) / 1024,
            "pss": sum(pss) / 1024 if len(pss) == len(rows) else None,
            "cgroup": int(sample["container_memory_bytes"]) / (1024 ** 2),
            "cpu": int(sample["container_cpu_usec"]),
        })

    def relative(epoch):
        return (epoch - origin) / 60

    figure, axes = plt.subplots(3, 1, figsize=(13, 10), sharex=True, layout="constrained")
    for subplot in axes:
        for phase in phases:
            if phase["phase"] != "sustained":
                subplot.axvspan(relative(int(phase["start_unix"])), relative(int(phase["end_unix"])),
                                color="#dce6ec", zorder=0)
        subplot.grid(alpha=0.2)

    minutes = [relative(row["epoch"]) for row in points]
    for key, label in [("pss", "Sum of FPM PSS"), ("rss", "Sum of FPM RSS"),
                       ("cgroup", "PHP container memory")]:
        axes[0].plot(minutes, [row[key] for row in points], label=label)
    axes[0].set_ylabel("Memory (MiB)")
    axes[0].legend(loc="upper left")

    for observations in by_pid.values():
        axes[1].plot([relative(epoch) for epoch, _ in observations],
                     [value for _, value in observations], color="#215a77", alpha=0.18, linewidth=0.8)
    axes[1].set_ylabel("Per-process PSS (MiB)")
    if not by_pid:
        axes[1].text(0.5, 0.5, "PSS unavailable", transform=axes[1].transAxes, ha="center")

    axes[2].plot(minutes, [row["active"] for row in points], label="Active FPM workers")
    axes[2].plot(minutes, [row["redis"] for row in points], label="Redis subscribers", linestyle="--")
    axes[2].set_ylabel("Count")
    axes[2].set_xlabel("Minutes from start")
    cpu = axes[2].twinx()
    cpu.plot(minutes[1:], [(end["cpu"] - start["cpu"]) / (end["epoch"] - start["epoch"]) / 10000
                           for start, end in zip(points, points[1:])], color="#8d4027", label="FPM CPU")
    cpu.set_ylabel("CPU (% of one core)", color="#8d4027")
    axes[2].legend(loc="upper left")
    figure.suptitle("Laravel Wave PHP-FPM endurance")
    figure.savefig(args.output / "fpm-endurance.png", dpi=150)

    sustained = [row for row in points if row["phase"] == "sustained"]
    if len(sustained) < 2:
        raise ValueError("The run did not capture a sustained phase")
    active_mode = statistics.mode(row["active"] for row in sustained)
    steady = [row for row in sustained if row["active"] == active_mode and row["redis"] == active_mode]
    if len(steady) < 2 or steady[-1]["epoch"] - steady[0]["epoch"] < 3600:
        raise ValueError("Less than one hour of comparable sustained samples")
    start, stop = steady[0]["epoch"], steady[-1]["epoch"]
    time_set = {row["epoch"] for row in steady}
    persistent = [series for series in by_pid.values()
                  if series[0][0] <= start and series[-1][0] >= stop]
    persistent_deltas = []
    for series in persistent:
        values = [(epoch, value) for epoch, value in series if epoch in time_set]
        if len(values) > 1:
            persistent_deltas.append(stats(values)["median_delta_mib"])
    pss_samples = [(row["epoch"], row["pss"]) for row in steady if row["pss"] is not None]
    summary = {
        "comparable_samples": len(steady),
        "comparable_seconds": stop - start,
        "active_workers_and_redis_subscribers": active_mode,
        "persistent_processes": len(persistent),
        "median_process_pss_delta_mib": statistics.median(persistent_deltas) if persistent_deltas else None,
        "maximum_process_pss_delta_mib": max(persistent_deltas, default=None),
        "pss": stats(pss_samples) if len(pss_samples) >= 2 else None,
        **{key: stats([(row["epoch"], row[key]) for row in steady]) for key in ("rss", "cgroup")},
    }
    (args.output / "fpm-endurance-summary.json").write_text(json.dumps(summary, indent=2) + "\n",
                                                         encoding="utf-8")


if __name__ == "__main__":
    main()
