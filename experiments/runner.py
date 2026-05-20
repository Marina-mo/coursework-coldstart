"""Experiment runner.

Запускает серию invocations против OpenWhisk action, собирает метрики из
activation records (cold/warm, latency components), пишет CSV.

Usage:
    python runner.py --action heavy-init --requests 100 --concurrency 5 \
        --output results/baseline_heavy_init.csv
"""

from __future__ import annotations

import argparse
import asyncio
import csv
import json
import os
import subprocess
import time
from dataclasses import dataclass, asdict
from pathlib import Path

WSK_BIN = os.environ.get("WSK_BIN", os.path.expanduser("~/bin/wsk"))


@dataclass
class InvocationResult:
    request_id: int
    action: str
    start_ts: float
    client_latency_ms: float
    activation_id: str
    is_cold: bool
    init_time_ms: float
    wait_time_ms: float
    duration_ms: float
    status_code: int
    error: str


def wsk_invoke(action: str, params: dict | None = None) -> tuple[str, float]:
    cmd = [WSK_BIN, "-i", "action", "invoke", action]
    if params:
        cmd += ["--param-file", "-"]
    start = time.perf_counter()
    res = subprocess.run(
        cmd,
        input=json.dumps(params) if params else None,
        capture_output=True,
        text=True,
        check=False,
    )
    elapsed = (time.perf_counter() - start) * 1000
    if res.returncode != 0:
        raise RuntimeError(f"wsk invoke failed: {res.stderr}")
    # Output format: "ok: invoked /_/<action> with id <activation_id>"
    activation_id = res.stdout.strip().split()[-1]
    return activation_id, elapsed


def wsk_activation_get(activation_id: str, retries: int = 10) -> dict:
    for _ in range(retries):
        res = subprocess.run(
            [WSK_BIN, "-i", "activation", "get", activation_id],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode == 0:
            # Skip first "ok:" line
            lines = res.stdout.split("\n", 1)
            return json.loads(lines[1]) if len(lines) > 1 else {}
        time.sleep(0.2)
    raise RuntimeError(f"activation {activation_id} not found")


def parse_activation(act: dict) -> dict:
    annotations = {a["key"]: a["value"] for a in act.get("annotations", [])}
    return {
        "is_cold": "initTime" in annotations,
        "init_time_ms": annotations.get("initTime", 0),
        "wait_time_ms": annotations.get("waitTime", 0),
        "duration_ms": act.get("duration", 0),
        "status_code": act.get("statusCode", -1),
    }


async def run_one(req_id: int, action: str, params: dict | None) -> InvocationResult:
    start_ts = time.time()
    try:
        loop = asyncio.get_event_loop()
        activation_id, client_lat = await loop.run_in_executor(
            None, wsk_invoke, action, params
        )
        act = await loop.run_in_executor(None, wsk_activation_get, activation_id)
        parsed = parse_activation(act)
        return InvocationResult(
            request_id=req_id,
            action=action,
            start_ts=start_ts,
            client_latency_ms=client_lat,
            activation_id=activation_id,
            error="",
            **parsed,
        )
    except Exception as e:
        return InvocationResult(
            request_id=req_id,
            action=action,
            start_ts=start_ts,
            client_latency_ms=0,
            activation_id="",
            is_cold=False,
            init_time_ms=0,
            wait_time_ms=0,
            duration_ms=0,
            status_code=-1,
            error=str(e),
        )


async def run(
    action: str,
    n_requests: int,
    concurrency: int,
    interval_s: float,
    params: dict | None,
) -> list[InvocationResult]:
    sem = asyncio.Semaphore(concurrency)
    results: list[InvocationResult] = []

    async def bounded(i: int):
        async with sem:
            r = await run_one(i, action, params)
            results.append(r)
            print(
                f"[{i:04d}] cold={r.is_cold} client={r.client_latency_ms:.0f}ms "
                f"init={r.init_time_ms}ms dur={r.duration_ms}ms"
            )

    tasks = []
    for i in range(n_requests):
        tasks.append(asyncio.create_task(bounded(i)))
        if interval_s > 0:
            await asyncio.sleep(interval_s)
    await asyncio.gather(*tasks)
    return sorted(results, key=lambda r: r.request_id)


def write_csv(results: list[InvocationResult], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=asdict(results[0]).keys())
        w.writeheader()
        for r in results:
            w.writerow(asdict(r))


def summarize(results: list[InvocationResult]) -> None:
    successful = [r for r in results if r.status_code == 0]
    cold = [r for r in successful if r.is_cold]
    warm = [r for r in successful if not r.is_cold]
    print()
    print("=== Summary ===")
    print(f"Total:   {len(results)}")
    print(f"Success: {len(successful)}")
    print(f"Cold:    {len(cold)} ({len(cold) / max(len(successful), 1) * 100:.1f}%)")
    print(f"Warm:    {len(warm)}")
    if successful:
        lats = sorted(r.client_latency_ms for r in successful)
        n = len(lats)
        print(f"Latency p50: {lats[n // 2]:.0f}ms  "
              f"p95: {lats[int(n * 0.95)]:.0f}ms  "
              f"p99: {lats[min(int(n * 0.99), n - 1)]:.0f}ms")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--action", required=True)
    p.add_argument("--requests", type=int, default=50)
    p.add_argument("--concurrency", type=int, default=1)
    p.add_argument("--interval", type=float, default=0.0,
                   help="Seconds between request launches (open-loop)")
    p.add_argument("--params", type=str, default="",
                   help="JSON string with action params")
    p.add_argument("--output", required=True)
    args = p.parse_args()

    params = json.loads(args.params) if args.params else None
    results = asyncio.run(
        run(args.action, args.requests, args.concurrency, args.interval, params)
    )
    write_csv(results, Path(args.output))
    summarize(results)
    print(f"\nWrote {args.output}")


if __name__ == "__main__":
    main()
