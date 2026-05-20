import time

_init_start = time.time()

import numpy as np

_matrix = np.random.rand(500, 500)
_init_duration = time.time() - _init_start


def main(params):
    size = int(params.get("size", 200))
    a = np.random.rand(size, size)
    b = np.random.rand(size, size)
    start = time.time()
    c = a @ b @ _matrix[:size, :size]
    exec_duration = time.time() - start
    return {
        "function": "mixed",
        "init_duration_s": _init_duration,
        "exec_duration_s": exec_duration,
        "result_trace": float(np.trace(c)),
    }
