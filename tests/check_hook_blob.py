#!/usr/bin/env python3
from pathlib import Path
import struct
import sys


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit("usage: check_hook_blob.py <hook.bin>")
    blob = Path(sys.argv[1]).read_bytes()
    assert len(blob) == 0x2000
    assert blob[0x400:0x408] == b"W7AE0001"
    assert blob.count(struct.pack("<I", 0x43524541)) == 1
    assert blob.count(struct.pack("<I", 0x5345544A)) == 1
    print("hook blob structure: OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
