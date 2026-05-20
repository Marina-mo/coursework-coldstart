import time
import hashlib


def main(params):
    iterations = int(params.get("iterations", 100000))
    start = time.time()
    h = b"seed"
    for _ in range(iterations):
        h = hashlib.sha256(h).digest()
    duration = time.time() - start
    return {
        "function": "cpu-burn",
        "iterations": iterations,
        "exec_duration_s": duration,
        "digest_prefix": h.hex()[:16],
    }
