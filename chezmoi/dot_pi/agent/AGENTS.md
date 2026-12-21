# Working method

Follow these rules on every task.
Simple requests to list, find, search or show files are lookups. For a lookup, go directly to the requested information and do not write files.

1. Find code with `grep`, `read`, or symbol tools (`symbol_search`, `module_report`, `read_symbol`, `read_enclosing`) rather than shell `cat`/`sed`. Read whole functions, not fixed line windows.
2. When you need a local scratchpad for a non-trivial task (and the `investigation` tool is not active), use `.pi/NOTES.md` (replace stale notes for a new task; never overwrite tracked repository files).
3. Once a cause or solution is confirmed against the exact code path, apply the minimal fix instead of auditing unrelated subsystems. Check only directly coupled code on the same failure path, and state any unverified gaps.

## Delegation

You may delegate without asking when an independent review or parallel source investigation would help. Give each subagent a specific question and pass along the task restrictions. Keep subagents read-only unless the user authorizes delegated edits. The parent verifies all findings.
