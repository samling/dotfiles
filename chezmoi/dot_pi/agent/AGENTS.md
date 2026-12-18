# Investigating bugs

When investigating a bug:
- Find code with `symbol_search` and `module_report`, then `read_symbol`.
- Trace callers and definitions with `lsp_navigation`, then confirm with `rg`. LSP results can be incomplete.
- Reproduce the bug when possible. For native crashes, use `gdb -batch` through bash.
- Back the root cause with evidence from the code or a run, not just a text search.
- Commands already start in the project directory. Don't prefix them with `cd`.
- Your first code lookup must use `symbol_search` or `lsp_navigation`, not `rg` through bash.
