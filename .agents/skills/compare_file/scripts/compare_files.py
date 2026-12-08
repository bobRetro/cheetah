#!/usr/bin/env python3
"""Compare two files by size, SHA-256 hash, and byte/text differences."""

import argparse
import difflib
import hashlib
import os
import sys


def is_probably_text(data: bytes) -> bool:
    if b"\x00" in data:
        return False
    try:
        data.decode("utf-8")
        return True
    except UnicodeDecodeError:
        return False


def main() -> int:
    parser = argparse.ArgumentParser(description="Compare two files.")
    parser.add_argument("file1", help="Path to first file")
    parser.add_argument("file2", help="Path to second file")
    parser.add_argument(
        "--mode",
        choices=("auto", "binary", "text"),
        default="auto",
        help="Comparison mode (default: auto)",
    )
    parser.add_argument(
        "--max-diffs",
        type=int,
        default=20,
        help="Maximum differing byte offsets to print in binary mode (default: 20)",
    )
    args = parser.parse_args()

    for path in (args.file1, args.file2):
        if not os.path.isfile(path):
            print(f"ERROR: File not found: {path}", file=sys.stderr)
            return 2

    with open(args.file1, "rb") as f1, open(args.file2, "rb") as f2:
        b1 = f1.read()
        b2 = f2.read()

    h1 = hashlib.sha256(b1).hexdigest()
    h2 = hashlib.sha256(b2).hexdigest()
    print(f"File 1: {args.file1} ({len(b1)} bytes, sha256: {h1})")
    print(f"File 2: {args.file2} ({len(b2)} bytes, sha256: {h2})")

    if b1 == b2:
        print("Result: EXACT MATCH")
        return 0

    diff_size = len(b1) - len(b2)
    if diff_size != 0:
        print(f"Size difference: {diff_size:+d} bytes (File 1 - File 2)")

    mode = args.mode
    if mode == "auto":
        mode = "text" if (is_probably_text(b1) and is_probably_text(b2)) else "binary"

    if mode == "text":
        lines1 = b1.decode("utf-8", errors="replace").splitlines(keepends=True)
        lines2 = b2.decode("utf-8", errors="replace").splitlines(keepends=True)
        diff = list(
            difflib.unified_diff(
                lines1,
                lines2,
                fromfile=args.file1,
                tofile=args.file2,
            )
        )
        print(f"Result: DIFFER (text diff, {len(diff)} diff lines)")
        sys.stdout.writelines(diff[:120])
        if len(diff) > 120:
            print(f"\n... ({len(diff) - 120} more diff lines truncated)")
        return 1

    shared = min(len(b1), len(b2))
    diffs = [i for i in range(shared) if b1[i] != b2[i]]
    print(f"Result: DIFFER ({len(diffs)} differing bytes within shared {shared}-byte range)")
    if diffs:
        shown = [
            f"0x{i:x}: 0x{b1[i]:02x} vs 0x{b2[i]:02x}"
            for i in diffs[: args.max_diffs]
        ]
        print(f"First {min(len(diffs), args.max_diffs)} diffs: {', '.join(shown)}")
        last = diffs[-1]
        print(f"Last diff: 0x{last:x}: 0x{b1[last]:02x} vs 0x{b2[last]:02x}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
