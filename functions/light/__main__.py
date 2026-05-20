import time


def main(params):
    return {
        "function": "light",
        "received": params,
        "timestamp": time.time(),
    }
