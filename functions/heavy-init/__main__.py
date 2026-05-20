import time

_init_start = time.time()

import numpy as np
import pandas as pd
from sklearn.linear_model import LinearRegression

_model = LinearRegression()
_X = np.random.rand(1000, 10)
_y = np.random.rand(1000)
_model.fit(_X, _y)

_init_duration = time.time() - _init_start


def main(params):
    n = int(params.get("n", 10))
    x = np.random.rand(n, 10)
    pred = _model.predict(x).tolist()
    return {
        "function": "heavy-init",
        "init_duration_s": _init_duration,
        "predictions_count": len(pred),
    }
