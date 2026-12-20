#!/usr/bin/env python3
# Added by RatSOL-labs (2026-12-20). See README.md (fork notice).
"""Summarise the conformance logs written by `lake test` (tests_1.txt, tests_2.txt, tests_3.txt).

Usage: python3 Conform/summary.py [LOG ...]

Groups the results by test category, the two directories under EthereumTests/BlockchainTests
(for example GeneralStateTests/stCallCodes), and prints a Markdown table with the number of
passed, failed and discarded (unparsable) tests per category, then the failed tests by name.
"""

import collections
import re
import sys

LINE = re.compile(r"^(EthereumTests/BlockchainTests/+[^\[]+)\[(.*)\] - (.*)$")


def category(path):
    parts = [p for p in path.split("/") if p][2:]
    return "/".join(parts[:2]) if len(parts) > 2 else parts[0]


def main():
    logs = sys.argv[1:] or ["tests_1.txt", "tests_2.txt", "tests_3.txt"]
    counts = collections.defaultdict(collections.Counter)
    failures = collections.defaultdict(list)
    for log in logs:
        with open(log) as f:
            for line in f:
                m = LINE.match(line.rstrip("\n"))
                if not m:
                    continue
                path, test, result = m.groups()
                cat = category(path)
                if result == "Success.":
                    counts[cat]["passed"] += 1
                elif result.startswith("Discarded:"):
                    counts[cat]["discarded"] += 1
                else:
                    counts[cat]["failed"] += 1
                    failures[cat].append(f"{test}: {result}")
    total = collections.Counter()
    print("| Category | Passed | Failed | Discarded |")
    print("|---|---:|---:|---:|")
    for cat in sorted(counts):
        c = counts[cat]
        total.update(c)
        print(f"| {cat} | {c['passed']} | {c['failed']} | {c['discarded']} |")
    print(f"| **Total** | **{total['passed']}** | **{total['failed']}** | **{total['discarded']}** |")
    for cat in sorted(failures):
        print(f"\n{cat}:")
        for f in failures[cat]:
            print(f"- {f}")


if __name__ == "__main__":
    main()
