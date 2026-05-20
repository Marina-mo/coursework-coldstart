import time

_init_start = time.time()

_buffer_mb = 64
_buffer = bytearray(_buffer_mb * 1024 * 1024)
for i in range(0, len(_buffer), 4096):
    _buffer[i] = 1

_init_duration = time.time() - _init_start


def main(params):
    checksum = sum(_buffer[::1024 * 1024])
    return {
        "function": "memory-heavy",
        "buffer_mb": _buffer_mb,
        "init_duration_s": _init_duration,
        "checksum": checksum,
    }
