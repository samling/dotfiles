# Working method

Follow these rules on every debugging, investigation or code-change task. They are not optional.

1. Before reading any code, create NOTES.md in the repo root and add `NOTES.md` to `.git/info/exclude`.
   Write two lines first: expected behavior and actual behavior.
2. If the repo has an AGENTS.md or ARCHITECTURE.md, read it before other code.
3. Find code with symbol tools (`symbol_search`, `module_report`, `read_symbol`, `read_enclosing`) or `rg -n`.
   Read whole functions, not fixed line windows. Don't re-read code that NOTES.md already summarizes.
4. Keep NOTES.md current, and update it at least every 10 tool calls:
   - Facts (with file:line)
   - Current hypothesis, and what would confirm or kill it
   - Ruled out (and why)
5. Before your final answer, check every gap or related case against the code.
   If it is a real bug on the same path, fix it. Only list gaps you verified, or ones you can't check without running code.
