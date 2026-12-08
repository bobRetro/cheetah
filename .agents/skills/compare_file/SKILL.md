---
name: compare_file
description: >-
  Compares two files (binary or text) by file size, SHA-256 hash, and exact
  differences. Use whenever the user asks to compare two files, diff two binary
  or WAV/ROM outputs, or check whether two files match.
---

# Compare Two Files

Compares two files and reports whether they are identical or where they differ.

## Steps

1. Run the comparison helper script [compare_files.py](./scripts/compare_files.py) using Python, passing the paths to both files:

   ```powershell
   python ".agents/skills/compare_file/scripts/compare_files.py" "<file1>" "<file2>"
   ```

   - Optional flags:
     - `--mode binary` — force byte-by-byte offset comparison even on text files.
     - `--mode text` — force unified text diff.
     - `--max-diffs N` — change how many differing byte offsets are printed (default `20`).

2. Interpret the exit code and output:
   - Exit code `0`: Files are byte-for-byte identical (`Result: EXACT MATCH`).
   - Exit code `1`: Files differ; report the file sizes, SHA-256 hashes, size difference (if any), and the differing byte offsets or text diff summary.
   - Exit code `2`: Error (for example, a missing file path).

3. Summarize the comparison clearly for the user with clickable links to both files.
