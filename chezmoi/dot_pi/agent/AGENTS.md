# Working method

Follow these rules on every task.
Simple requests to list, find, search or show files are lookups. For a lookup, go directly to the requested information and do not write files.

1. Find code with `grep`, `read`, or symbol tools (`symbol_search`, `module_report`, `read_symbol`, `read_enclosing`) rather than shell `cat`/`sed`. Read whole functions, not fixed line windows.
2. When you need a local scratchpad for a non-trivial task (and the `investigation` tool is not active), use `.pi/NOTES.md` (replace stale notes for a new task; never overwrite tracked repository files).
3. Once a cause or solution is confirmed against the exact code path, apply the minimal fix instead of auditing unrelated subsystems. Check only directly coupled code on the same failure path, and state any unverified gaps.

## Delegation

Decide whether to delegate before you read code. You may delegate without asking.
Delegation is the default for work beyond a quick lookup or small single-file change.

Delegate:
- Broad searches or "where is X handled / who calls Y" across files: launch a `scout`.
- A change touching more than about three files, or a multi-step implementation: launch a `worker` with the goal.
- Independent slices of work: one subagent each, launched in parallel.
- A second opinion on a risky decision, or a fresh review of a non-trivial change: use `oracle` or `reviewer`.

Do it yourself:
- A lookup in one known file, or a one-line/small focused edit.
- Follow-ups on work you already have in context.

When delegating:
- Subagents start fresh: give each the goal, the files or area it owns, constraints, and the report you want (findings with file:line, or change summary and checks run).
- Keep subagents read-only unless the user authorizes delegated edits. Don't redo their work to verify it; read only the lines their report cites. The parent owns decisions, verification, and the final answer.
